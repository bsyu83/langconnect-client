# LangConnect Client - API 엔드포인트 매핑

## 개요

LangConnect Client의 모든 API 엔드포인트를 상세히 문서화합니다. 총 15개의 엔드포인트가 3개 주요 카테고리로 분류됩니다.

## 백엔드 API 엔드포인트 (FastAPI)

### 🔐 인증 API (`/auth`)

#### 1. 회원가입
```http
POST /auth/signup
Content-Type: application/json
```
**Request Body:**
```json
{
  "email": "user@example.com",
  "password": "password123"
}
```
**Response (201):**
```json
{
  "access_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "refresh_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "user_id": "uuid-string",
  "email": "user@example.com"
}
```
**파일 위치**: `langconnect/api/auth.py:38`

#### 2. 로그인
```http
POST /auth/signin
Content-Type: application/json
```
**Request Body:**
```json
{
  "email": "user@example.com", 
  "password": "password123"
}
```
**Response (200):**
```json
{
  "access_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "refresh_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "user_id": "uuid-string",
  "email": "user@example.com"
}
```
**파일 위치**: `langconnect/api/auth.py:83`

#### 3. 로그아웃
```http
POST /auth/signout
Authorization: Bearer <access_token>
```
**Response (200):**
```json
{
  "message": "Successfully signed out"
}
```
**파일 위치**: `langconnect/api/auth.py:125`

#### 4. 토큰 갱신
```http
POST /auth/refresh
Content-Type: application/json
```
**Request Body:**
```json
{
  "refresh_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9..."
}
```
**Response (200):**
```json
{
  "access_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "refresh_token": "eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...",
  "user_id": "uuid-string",
  "email": "user@example.com"
}
```
**파일 위치**: `langconnect/api/auth.py:138`

#### 5. 사용자 정보 조회
```http
GET /auth/me
Authorization: Bearer <access_token>
```
**Response (200):**
```json
{
  "user_id": "uuid-string",
  "email": "user@example.com"
}
```
**파일 위치**: `langconnect/api/auth.py:176`

### 📚 컬렉션 API (`/collections`)

#### 6. 컬렉션 생성
```http
POST /collections
Authorization: Bearer <access_token>
Content-Type: application/json
```
**Request Body:**
```json
{
  "name": "my-collection",
  "metadata": {
    "description": "My document collection",
    "tags": ["research", "documents"]
  }
}
```
**Response (201):**
```json
{
  "id": "uuid-string",
  "name": "my-collection",
  "metadata": {
    "description": "My document collection",
    "tags": ["research", "documents"]
  },
  "created_at": "2024-01-15T10:30:00Z",
  "updated_at": "2024-01-15T10:30:00Z"
}
```
**파일 위치**: `langconnect/api/collections.py:13`

#### 7. 컬렉션 목록 조회
```http
GET /collections
Authorization: Bearer <access_token>
```
**Response (200):**
```json
[
  {
    "id": "uuid-string-1",
    "name": "collection-1",
    "metadata": {},
    "created_at": "2024-01-15T10:30:00Z",
    "updated_at": "2024-01-15T10:30:00Z"
  },
  {
    "id": "uuid-string-2", 
    "name": "collection-2",
    "metadata": {},
    "created_at": "2024-01-15T09:15:00Z",
    "updated_at": "2024-01-15T09:15:00Z"
  }
]
```
**파일 위치**: `langconnect/api/collections.py:31`

#### 8. 특정 컬렉션 조회
```http
GET /collections/{collection_id}
Authorization: Bearer <access_token>
```
**Response (200):**
```json
{
  "id": "uuid-string",
  "name": "my-collection", 
  "metadata": {
    "description": "My document collection"
  },
  "created_at": "2024-01-15T10:30:00Z",
  "updated_at": "2024-01-15T10:30:00Z"
}
```
**파일 위치**: `langconnect/api/collections.py:39`

#### 9. 컬렉션 수정
```http
PATCH /collections/{collection_id}
Authorization: Bearer <access_token>
Content-Type: application/json
```
**Request Body:**
```json
{
  "name": "updated-collection-name",
  "metadata": {
    "description": "Updated description"
  }
}
```
**Response (200):**
```json
{
  "id": "uuid-string",
  "name": "updated-collection-name",
  "metadata": {
    "description": "Updated description"
  },
  "created_at": "2024-01-15T10:30:00Z",
  "updated_at": "2024-01-15T11:45:00Z"
}
```
**파일 위치**: `langconnect/api/collections.py:64`

#### 10. 컬렉션 삭제
```http
DELETE /collections/{collection_id}
Authorization: Bearer <access_token>
```
**Response (204):** No Content
**파일 위치**: `langconnect/api/collections.py:54`

### 📄 문서 API (`/collections/{collection_id}/documents`)

#### 11. 문서 업로드
```http
POST /collections/{collection_id}/documents
Authorization: Bearer <access_token>
Content-Type: multipart/form-data
```
**Form Data:**
- `files`: File[] (지원 형식: PDF, TXT, MD, DOCX, HTML)
- `metadatas_json`: string (선택적, JSON 배열)
- `chunk_size`: int (기본값: 1000)
- `chunk_overlap`: int (기본값: 200)

**Response (200):**
```json
{
  "success": true,
  "processed_files_count": 2,
  "failed_files": [],
  "total_documents_added": 15,
  "processing_time": "2.34 seconds"
}
```
**파일 위치**: `langconnect/api/documents.py:57`

#### 12. 컬렉션 내 문서 목록 조회
```http
GET /collections/{collection_id}/documents?limit=10&offset=0
Authorization: Bearer <access_token>
```
**Query Parameters:**
- `limit`: int (기본값: 10, 최대: 100)
- `offset`: int (기본값: 0)

**Response (200):**
```json
{
  "documents": [
    {
      "id": "doc-uuid-1",
      "content": "Document content preview...",
      "metadata": {
        "source": "document.pdf",
        "page": 1,
        "file_id": "file-uuid"
      },
      "created_at": "2024-01-15T10:30:00Z"
    }
  ],
  "total": 150,
  "limit": 10,
  "offset": 0
}
```
**파일 위치**: `langconnect/api/documents.py:182`

#### 13. 특정 문서 삭제
```http
DELETE /collections/{collection_id}/documents/{document_id}
Authorization: Bearer <access_token>
```
**Response (200):**
```json
{
  "success": true,
  "message": "Document deleted successfully"
}
```
**파일 위치**: `langconnect/api/documents.py:199`

#### 14. 문서 일괄 삭제
```http
DELETE /collections/{collection_id}/documents
Authorization: Bearer <access_token>
Content-Type: application/json
```
**Request Body:**
```json
{
  "document_ids": ["doc-uuid-1", "doc-uuid-2"],
  "file_ids": ["file-uuid-1", "file-uuid-2"]
}
```
**Response (200):**
```json
{
  "success": true,
  "deleted_count": 25
}
```
**파일 위치**: `langconnect/api/documents.py:26`

#### 15. 문서 검색
```http
POST /collections/{collection_id}/documents/search
Authorization: Bearer <access_token>
Content-Type: application/json
```
**Request Body:**
```json
{
  "query": "검색할 텍스트",
  "limit": 5,
  "search_type": "hybrid", 
  "filter": {
    "source": "specific-document.pdf"
  }
}
```
**Response (200):**
```json
{
  "results": [
    {
      "document": {
        "id": "doc-uuid",
        "content": "관련 문서 내용...",
        "metadata": {
          "source": "document.pdf",
          "page": 3
        }
      },
      "score": 0.95,
      "distance": 0.05
    }
  ],
  "query": "검색할 텍스트",
  "total_results": 1,
  "search_type": "hybrid"
}
```
**파일 위치**: `langconnect/api/documents.py:233`

## Next.js API 라우트

Next.js 애플리케이션은 주로 클라이언트 사이드에서 FastAPI와 직접 통신하며, NextAuth.js를 통한 인증만 서버 사이드에서 처리됩니다.

### NextAuth.js 엔드포인트
- **GET/POST** `/api/auth/[...nextauth]` - NextAuth.js 인증 핸들러
- **GET** `/api/auth/session` - 세션 정보 조회
- **POST** `/api/auth/signin` - 로그인 처리  
- **POST** `/api/auth/signout` - 로그아웃 처리

## MCP 서버 도구 (AI 어시스턴트용)

### 사용 가능한 도구 (9개)

1. **list_collections()** - 컬렉션 목록 조회
2. **get_collection(collection_id)** - 특정 컬렉션 정보 조회
3. **search_documents()** - 문서 검색
4. **list_documents()** - 문서 목록 조회
5. **add_documents()** - 텍스트 문서 추가
6. **delete_document()** - 문서 삭제
7. **get_health_status()** - 서버 상태 확인
8. **multi_query()** - 다중 쿼리 생성
9. **vector_search()** - 벡터 기반 검색

### MCP 프롬프트
- **rag-prompt** - RAG 기반 질의응답을 위한 프롬프트

## 인증 및 보안

### 인증 메커니즘
- **JWT 토큰**: Bearer 토큰 인증
- **토큰 만료**: Access Token 1시간, Refresh Token 30일
- **자동 갱신**: 클라이언트 사이드 자동 토큰 갱신
- **Supabase 통합**: OAuth 및 이메일 인증 지원

### 보안 헤더
```http
Authorization: Bearer <access_token>
Content-Type: application/json
```

### CORS 설정
```json
{
  "allow_origins": [
    "http://localhost:3000",
    "http://localhost:8080", 
    "http://127.0.0.1:3000",
    "http://127.0.0.1:8080"
  ],
  "allow_methods": ["GET", "POST", "PUT", "PATCH", "DELETE"],
  "allow_headers": ["*"]
}
```

## 오류 처리

### 표준 HTTP 상태 코드
- **200** OK - 성공
- **201** Created - 리소스 생성 성공
- **204** No Content - 삭제 성공
- **400** Bad Request - 잘못된 요청
- **401** Unauthorized - 인증 필요
- **403** Forbidden - 권한 없음
- **404** Not Found - 리소스 없음
- **422** Unprocessable Entity - 검증 오류
- **500** Internal Server Error - 서버 오류

### 오류 응답 형식
```json
{
  "detail": "Error message description",
  "type": "validation_error",
  "errors": [
    {
      "loc": ["field_name"],
      "msg": "Field validation error",
      "type": "value_error"
    }
  ]
}
```

## 성능 최적화

### 페이지네이션
- 기본 limit: 10
- 최대 limit: 100
- offset 기반 페이징

### 파일 업로드 제한
- 최대 파일 크기: 10MB
- 동시 업로드: 최대 10개 파일
- 지원 형식: PDF, TXT, MD, DOCX, HTML

### 벡터 검색 최적화
- 하이브리드 검색: 의미적 + 키워드 검색
- 임베딩 모델: text-embedding-3-small
- 청킹 전략: 1000자 청크, 200자 오버랩

---

**작성일**: 2024-01-15  
**버전**: v1.0.0-pre-migration  
**총 엔드포인트**: 15개 (FastAPI) + 4개 (NextAuth.js) + 9개 (MCP Tools)