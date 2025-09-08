# LangConnect Client - 시스템 통합 포인트

## 개요

LangConnect Client의 FastAPI 백엔드와 Next.js 프론트엔드 간의 모든 통합 지점을 상세히 문서화합니다. 인증, API 통신, 데이터 플로우, 그리고 오류 처리 메커니즘을 다룹니다.

## 아키텍처 통합 개요

```mermaid
graph TB
    A[Next.js Frontend] --> B[NextAuth.js]
    B --> C[Supabase Auth]
    A --> D[FastAPI Backend]
    D --> E[PostgreSQL + pgvector]
    F[MCP Server] --> D
    G[AI Assistants] --> F
```

## 1. 인증 통합

### 1.1 NextAuth.js ↔ Supabase 통합

**파일 위치**: `next-connect-ui/src/lib/auth.ts`

```typescript
// NextAuth.js Provider 설정
CredentialsProvider({
  id: "credentials",
  name: "credentials",
  async authorize(credentials) {
    // FastAPI 백엔드와 통신
    const response = await serverFetchAPI(
      credentials.type === 'signup' ? '/auth/signup' : '/auth/signin',
      {
        method: "POST",
        body: JSON.stringify({
          email: credentials.email,
          password: credentials.password
        })
      }
    )
    
    return {
      id: response.user_id,
      email: response.email,
      accessToken: response.access_token,
      refreshToken: response.refresh_token,
    }
  }
})
```

**통합 플로우**:
1. 사용자가 Next.js 로그인 폼 제출
2. NextAuth.js가 FastAPI `/auth/signin` 호출
3. FastAPI가 Supabase 인증 수행
4. JWT 토큰을 NextAuth.js에 반환
5. NextAuth.js가 httpOnly 쿠키에 토큰 저장

### 1.2 JWT 토큰 자동 갱신

**프론트엔드**: `next-connect-ui/src/lib/auth.ts:8-40`
```typescript
export async function refreshAccessToken(token: any) {
  const response = await fetch(`${API_URL}/auth/refresh`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ refresh_token: token.refreshToken })
  })
  
  const refreshed = await response.json()
  
  return {
    ...token,
    accessToken: refreshed.access_token,
    refreshToken: refreshed.refresh_token,
    accessTokenExpires: Date.now() + (60 * 60 * 1000), // 1시간
  }
}
```

**백엔드**: `langconnect/api/auth.py:138`
```python
@router.post("/refresh", response_model=AuthResponse)
async def refresh_token(request: RefreshRequest) -> AuthResponse:
    supabase = create_client(config.SUPABASE_URL, config.SUPABASE_KEY)
    response = supabase.auth.refresh_session(request.refresh_token)
    
    return AuthResponse(
        access_token=response.session.access_token,
        refresh_token=response.session.refresh_token,
        user_id=response.session.user.id,
        email=response.session.user.email
    )
```

## 2. API 통신 통합

### 2.1 HTTP 클라이언트 설정

**프론트엔드 API 클라이언트**: `next-connect-ui/src/lib/api.ts`

```typescript
const api = axios.create({
  baseURL: process.env.NEXT_PUBLIC_API_URL || 'http://localhost:8080',
  timeout: 30000,
})

// 요청 인터셉터 - 토큰 자동 추가
api.interceptors.request.use(async (config) => {
  const session = await getSession()
  if (session?.accessToken) {
    config.headers.Authorization = `Bearer ${session.accessToken}`
  }
  return config
})

// 응답 인터셉터 - 토큰 갱신 처리
api.interceptors.response.use(
  (response) => response,
  async (error) => {
    if (error.response?.status === 401) {
      // 토큰 만료 시 자동 갱신
      await signIn()
    }
    return Promise.reject(error)
  }
)
```

### 2.2 CORS 설정

**백엔드 CORS 설정**: `langconnect/server.py`

```python
app.add_middleware(
    CORSMiddleware,
    allow_origins=config.ALLOW_ORIGINS,
    allow_credentials=True,
    allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
    allow_headers=["*"],
)
```

**환경 변수**: `.env`
```bash
ALLOW_ORIGINS=["http://localhost:3000", "http://localhost:8080", "http://127.0.0.1:3000"]
```

## 3. 데이터 플로우 통합

### 3.1 컬렉션 관리 플로우

```mermaid
sequenceDiagram
    participant U as User
    participant F as Frontend
    participant B as Backend
    participant DB as Database

    U->>F: Create Collection
    F->>B: POST /collections
    B->>DB: INSERT INTO langchain_pg_collection
    DB-->>B: Return collection data
    B-->>F: CollectionResponse
    F-->>U: Success message
```

**프론트엔드 코드**: `next-connect-ui/src/hooks/use-collections.ts`
```typescript
const createCollection = async (data: CollectionCreate) => {
  const response = await api.post('/collections', data)
  return response.data as CollectionResponse
}
```

**백엔드 코드**: `langconnect/api/collections.py:13`
```python
@router.post("", response_model=CollectionResponse)
async def collections_create(
    collection_data: CollectionCreate,
    user: Annotated[AuthenticatedUser, Depends(resolve_user)],
):
    collection_info = await CollectionsManager(user.identity).create(
        collection_data.name, collection_data.metadata
    )
    return CollectionResponse(**collection_info)
```

### 3.2 문서 업로드 플로우

```mermaid
sequenceDiagram
    participant U as User
    participant F as Frontend
    participant B as Backend
    participant O as OpenAI
    participant DB as Database

    U->>F: Upload Files
    F->>B: POST /collections/{id}/documents (multipart)
    B->>B: Parse files (PDF, DOCX, etc.)
    B->>B: Chunk text (1000 chars, 200 overlap)
    B->>O: Generate embeddings
    O-->>B: Vector embeddings
    B->>DB: Store documents + embeddings
    DB-->>B: Confirm storage
    B-->>F: Upload results
    F-->>U: Success with stats
```

**프론트엔드 업로드**: `next-connect-ui/src/components/file-upload.tsx`
```typescript
const uploadFiles = async (files: FileList, collectionId: string) => {
  const formData = new FormData()
  Array.from(files).forEach(file => {
    formData.append('files', file)
  })
  formData.append('chunk_size', '1000')
  formData.append('chunk_overlap', '200')

  const response = await api.post(
    `/collections/${collectionId}/documents`,
    formData,
    { headers: { 'Content-Type': 'multipart/form-data' } }
  )
  
  return response.data
}
```

**백엔드 처리**: `langconnect/api/documents.py:57`
```python
@router.post("/collections/{collection_id}/documents")
async def documents_create(
    files: list[UploadFile] = File(...),
    chunk_size: int = Form(1000),
    chunk_overlap: int = Form(200),
):
    # 파일 처리 및 임베딩 생성
    docs_to_index = await process_document(
        files, chunk_size, chunk_overlap
    )
    
    # 벡터 저장소에 저장
    vectorstore = get_vectorstore(collection_name)
    vectorstore.add_documents(docs_to_index)
```

### 3.3 검색 플로우

```mermaid
sequenceDiagram
    participant U as User
    participant F as Frontend
    participant B as Backend
    participant O as OpenAI
    participant DB as Database

    U->>F: Enter search query
    F->>B: POST /collections/{id}/documents/search
    B->>O: Generate query embedding
    O-->>B: Query vector
    B->>DB: Vector similarity search
    DB-->>B: Similar documents
    B-->>F: SearchResult[]
    F-->>U: Display results
```

**프론트엔드 검색**: `next-connect-ui/src/hooks/use-documents.ts`
```typescript
const searchDocuments = async (
  collectionId: string,
  query: SearchQuery
) => {
  const response = await api.post(
    `/collections/${collectionId}/documents/search`,
    query
  )
  return response.data.results as SearchResult[]
}
```

## 4. 오류 처리 통합

### 4.1 HTTP 상태 코드 매핑

| Backend Status | Frontend Action | User Experience |
|---------------|-----------------|-----------------|
| 200/201 | Success callback | Success message |
| 400 | Validation error display | Form field errors |
| 401 | Trigger token refresh | Automatic retry or login redirect |
| 403 | Permission denied | Access denied message |
| 404 | Resource not found | "Not found" message |
| 422 | Validation errors | Detailed field errors |
| 500 | Generic error handler | "Server error" message |

### 4.2 프론트엔드 오류 처리

**전역 오류 처리**: `next-connect-ui/src/lib/api.ts`
```typescript
api.interceptors.response.use(
  (response) => response,
  async (error) => {
    const status = error.response?.status
    
    switch (status) {
      case 401:
        // 인증 오류 - 토큰 갱신 시도
        await signIn()
        break
      case 422:
        // 유효성 검사 오류
        throw new ValidationError(error.response.data.detail)
      case 500:
        // 서버 오류
        toast.error('서버 오류가 발생했습니다.')
        break
      default:
        throw error
    }
  }
)
```

### 4.3 백엔드 오류 응답 형식

**FastAPI 표준 오류**: `langconnect/api/*.py`
```python
# 400 Bad Request
raise HTTPException(
    status_code=400,
    detail="Invalid request parameters"
)

# 404 Not Found  
raise HTTPException(
    status_code=404,
    detail=f"Collection '{collection_id}' not found"
)

# 422 Validation Error (자동 처리)
# Pydantic 모델 검증 실패 시 자동으로 422 반환
```

## 5. 실시간 통신 (MCP 서버)

### 5.1 MCP 서버 통합

**SSE 서버**: `mcpserver/mcp_sse_server.py`
```python
@app.get("/sse")
async def sse_endpoint(request: Request):
    async def event_stream():
        while True:
            # MCP 메시지 처리
            message = await mcp_server.receive_message()
            yield f"data: {json.dumps(message)}\n\n"
            
    return StreamingResponse(
        event_stream(), 
        media_type="text/plain"
    )
```

**자동 인증 토큰 관리**: `mcpserver/get_access_token.py`
```python
async def get_valid_token():
    # NextAuth.js 쿠키에서 토큰 추출
    session = await get_next_auth_session()
    
    if is_token_expired(session.access_token):
        # 토큰 갱신
        refreshed = await refresh_token(session.refresh_token)
        return refreshed.access_token
    
    return session.access_token
```

## 6. 환경 설정 통합

### 6.1 공통 환경 변수

**공유 설정** (`.env`):
```bash
# 인증 통합
SUPABASE_URL=https://xxx.supabase.co
SUPABASE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
SUPABASE_JWT_SECRET=your-jwt-secret

# API 통신
API_BASE_URL=http://localhost:8080
NEXT_PUBLIC_API_URL=http://localhost:8080

# NextAuth.js 설정  
NEXTAUTH_SECRET=langconnect-next-server-secret
NEXTAUTH_URL=http://localhost:3000

# MCP 서버
SSE_PORT=8765
```

### 6.2 Docker Compose 통합

**서비스 간 네트워킹**: `docker-compose.yml`
```yaml
networks:
  langconnect-network:
    driver: bridge

services:
  api:
    environment:
      POSTGRES_HOST: postgres  # 서비스 이름으로 통신
    networks:
      - langconnect-network
      
  nextjs:
    environment:
      API_URL: http://api:8080  # 내부 통신
      NEXT_PUBLIC_API_URL: http://localhost:8080  # 브라우저 통신
    networks:
      - langconnect-network
```

## 7. 개발 및 테스트 통합

### 7.1 개발 서버 통합

**동시 개발 서버 실행**:
```bash
# 백엔드
uv run python -m langconnect.server

# 프론트엔드  
cd next-connect-ui && npm run dev

# MCP 서버
./run_mcp_sse.sh
```

### 7.2 테스트 환경 통합

**API 키 자동 처리**: `run_tests.sh`
```bash
#!/bin/bash
# .env 백업
cp .env .env.backup

# 테스트용 설정
export IS_TESTING=true
export OPENAI_API_KEY=""

# 테스트 실행
uv run pytest

# .env 복원
mv .env.backup .env
```

## 8. 성능 최적화 통합

### 8.1 캐싱 전략

**프론트엔드 캐싱**:
- React Query로 API 응답 캐싱
- NextAuth.js 세션 캐싱
- Next.js 이미지 최적화

**백엔드 캐싱**:
- PostgreSQL 연결 풀링
- 임베딩 결과 캐싱 (동일 텍스트)
- 컬렉션 메타데이터 캐싱

### 8.2 배치 처리

**문서 처리**: 여러 파일을 한 번에 처리
**임베딩 생성**: OpenAI API 배치 호출
**데이터베이스 저장**: 트랜잭션 기반 배치 삽입

## 9. 보안 통합

### 9.1 인증 보안

- **JWT 토큰**: httpOnly 쿠키로 XSS 방지
- **CSRF 보호**: NextAuth.js 내장 CSRF 토큰
- **토큰 갱신**: 자동 갱신으로 보안 유지

### 9.2 API 보안

- **Bearer 토큰**: 모든 API 호출에 인증 토큰 필요
- **CORS 제한**: 허용된 오리진만 접근
- **입력 검증**: Pydantic 모델로 모든 입력 검증

## 10. 모니터링 및 로깅 통합

### 10.1 로깅 전략

**프론트엔드**: 
- 브라우저 콘솔 로깅
- 오류 리포팅 (Sentry 등)

**백엔드**:
- 구조화된 JSON 로깅
- 요청/응답 로깅
- 성능 메트릭 수집

### 10.2 헬스 체크

**통합 헬스 체크 엔드포인트**:
```python
@app.get("/health")
async def health_check():
    return {
        "status": "healthy",
        "database": await check_db_connection(),
        "supabase": await check_supabase_connection(),
        "timestamp": datetime.utcnow().isoformat()
    }
```

---

**작성일**: 2024-01-15  
**버전**: v1.0.0-pre-migration  
**통합 포인트**: 10개 주요 영역, 35개 세부 통합 지점