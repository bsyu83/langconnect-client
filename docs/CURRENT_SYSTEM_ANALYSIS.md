# LangConnect Client - 현재 시스템 분석

## 개요

LangConnect Client는 벡터 데이터베이스 관리를 위한 Full-Stack GUI 애플리케이션입니다. PostgreSQL과 pgvector 확장을 사용하여 문서 저장 및 벡터 검색 기능을 제공합니다.

## 시스템 아키텍처

### 전체 구조
```
langconnect-client/
├── langconnect/          # FastAPI 백엔드
├── next-connect-ui/      # Next.js 15 프론트엔드
├── mcpserver/            # MCP 서버 통합
├── init-scripts/         # PostgreSQL 초기화
├── tests/               # Python 테스트
├── docker-compose.yml   # 전체 스택 배포
└── Makefile            # 개발 자동화
```

### 주요 구성 요소

#### 1. 백엔드 (FastAPI)
- **위치**: `langconnect/` 디렉토리
- **언어**: Python 3.11+
- **프레임워크**: FastAPI 0.115.6+
- **인증**: Supabase JWT 통합
- **의존성 관리**: UV package manager

**디렉토리 구조**:
```
langconnect/
├── __init__.py
├── server.py           # FastAPI 애플리케이션 진입점
├── config.py           # 설정 관리
├── auth.py             # 인증 미들웨어
├── api/                # API 라우터
│   ├── auth.py         # 인증 엔드포인트
│   ├── collections.py  # 컬렉션 CRUD
│   └── documents.py    # 문서 관리
├── database/           # 데이터베이스 레이어
│   ├── connection.py   # 연결 관리
│   └── collections.py  # 컬렉션 매니저
├── models/             # Pydantic 모델
│   ├── collection.py   # 컬렉션 모델
│   └── document.py     # 문서 모델
└── services/           # 비즈니스 로직
    └── document_processor.py  # 문서 처리
```

#### 2. 프론트엔드 (Next.js)
- **위치**: `next-connect-ui/` 디렉토리  
- **언어**: TypeScript
- **프레임워크**: Next.js 15 (App Router)
- **인증**: NextAuth.js with Supabase
- **UI**: Radix UI + Tailwind CSS + Shadcn/ui

**디렉토리 구조**:
```
next-connect-ui/src/
├── app/                # App Router 페이지
├── components/         # 재사용 가능한 컴포넌트
├── hooks/              # React 커스텀 훅
├── lib/                # 유틸리티 라이브러리
│   ├── auth.ts         # NextAuth 설정
│   └── api.ts          # API 클라이언트
├── providers/          # React Context Providers
├── translations/       # 다국어 지원 (영어/한국어)
├── types/              # TypeScript 타입 정의
└── middleware.ts       # Next.js 미들웨어
```

#### 3. MCP 서버 통합
- **위치**: `mcpserver/` 디렉토리
- **프로토콜**: Model Context Protocol
- **모드**: stdio/SSE 듀얼 지원
- **도구**: 9개 AI 어시스턴트 도구

**주요 파일**:
```
mcpserver/
├── mcp_server.py       # stdio 모드 서버
├── mcp_sse_server.py   # SSE 모드 서버
├── get_access_token.py # 토큰 자동 관리
├── create_mcp_json.py  # 설정 생성기
└── mcp_config.json     # MCP 설정 파일
```

#### 4. 데이터베이스 (PostgreSQL + pgvector)
- **이미지**: pgvector/pgvector:pg16
- **확장**: vector extension
- **초기화**: `init-scripts/01-init-extensions.sql`
- **벡터 저장소**: langchain-postgres 통합

### 기술 스택

#### 백엔드 기술
- **FastAPI**: 0.115.6+ (ASGI 웹 프레임워크)
- **LangChain**: 0.3.20+ (LLM 통합 프레임워크)
- **LangChain-Postgres**: 0.0.2+ (벡터 저장소)
- **Supabase**: 2.15.1+ (인증 서비스)
- **AsyncPG**: 0.30.0+ (PostgreSQL 드라이버)
- **Pydantic**: 데이터 검증 및 시리얼화

#### 프론트엔드 기술
- **Next.js**: 15.x (React 프레임워크)
- **NextAuth.js**: 4.x (인증 라이브러리)
- **TypeScript**: 5.x (타입 시스템)
- **Tailwind CSS**: 3.x (유틸리티 CSS)
- **Radix UI**: 접근성 우선 UI 컴포넌트
- **React Hook Form**: 폼 관리
- **Zod**: 런타임 타입 검증

#### AI/ML 통합
- **OpenAI**: text-embedding-3-small (벡터 임베딩)
- **FastMCP**: MCP 서버 프레임워크
- **LangGraph SDK**: 0.1.48+ (AI 워크플로우)

### 데이터 플로우

#### 1. 인증 플로우
```
사용자 로그인 → NextAuth.js → Supabase 인증 → JWT 토큰 → FastAPI 검증
```

#### 2. 문서 처리 플로우
```
파일 업로드 → FastAPI → 문서 처리기 → 청킹 → OpenAI 임베딩 → pgvector 저장
```

#### 3. 검색 플로우
```
검색 쿼리 → OpenAI 임베딩 → pgvector 유사도 검색 → 하이브리드 검색 → 결과 반환
```

### 환경 설정

#### 필수 환경 변수
- **OPENAI_API_KEY**: OpenAI API 키 (임베딩 모델용)
- **SUPABASE_URL**: Supabase 프로젝트 URL
- **SUPABASE_KEY**: Supabase anon 공개 키
- **SUPABASE_JWT_SECRET**: JWT 검증용 시크릿
- **NEXTAUTH_SECRET**: NextAuth.js 세션 암호화

#### 데이터베이스 설정
- **POSTGRES_HOST**: PostgreSQL 호스트
- **POSTGRES_PORT**: 5432 (기본값)
- **POSTGRES_USER**: 데이터베이스 사용자
- **POSTGRES_PASSWORD**: 데이터베이스 비밀번호
- **POSTGRES_DB**: 데이터베이스 이름

### 배포 및 개발

#### Docker Compose 서비스
- **postgres**: pgvector PostgreSQL 16
- **api**: FastAPI 백엔드 서비스
- **nextjs**: Next.js 프론트엔드 서비스

#### 개발 명령어
```bash
make build    # Next.js 빌드 및 Docker 이미지 생성
make up       # 모든 서비스 시작
make down     # 모든 서비스 중지
make restart  # 서비스 재시작
make test     # 테스트 실행 (OPENAI_API_KEY 자동 처리)
```

#### 포트 설정
- **Frontend**: 3000 (Next.js)
- **Backend**: 8080 (FastAPI)
- **Database**: 5432 (PostgreSQL)
- **MCP SSE**: 8765 (SSE 서버)

### 보안 고려사항

#### 인증 보안
- **JWT 토큰**: httpOnly 쿠키로 안전하게 저장
- **토큰 갱신**: 1시간 만료, 자동 갱신
- **CORS 설정**: 허용된 오리진만 접근 가능
- **Supabase 통합**: OAuth 및 이메일 인증 지원

#### 데이터 보안
- **API 키 관리**: 환경 변수로 안전하게 저장
- **데이터베이스 암호화**: PostgreSQL SCRAM-SHA-256
- **민감 정보 필터링**: 로깅에서 API 키 제외
- **테스트 환경**: 외부 API 호출 차단

### 성능 최적화

#### 백엔드 최적화
- **비동기 처리**: AsyncPG로 고성능 DB 연결
- **연결 풀링**: PostgreSQL 연결 풀 관리
- **청킹 최적화**: 1000자 청크, 200자 오버랩

#### 프론트엔드 최적화
- **번들 최적화**: Next.js 자동 코드 분할
- **이미지 최적화**: Next.js Image 컴포넌트
- **캐싱 전략**: HTTP 캐시 및 SWR
- **다크 모드**: 테마 기반 UI

### 테스트 전략

#### 백엔드 테스트
- **프레임워크**: pytest + pytest-asyncio
- **소켓 차단**: pytest-socket으로 외부 호출 방지
- **테스트 격리**: IS_TESTING 플래그로 모드 분리
- **커버리지**: 단위 테스트 및 통합 테스트

#### 프론트엔드 테스트
- **프레임워크**: Jest + React Testing Library
- **컴포넌트 테스트**: 개별 컴포넌트 단위
- **통합 테스트**: API 연동 시나리오
- **E2E 테스트**: 사용자 워크플로우

### 다국어 지원

#### 지원 언어
- **영어** (기본): 전체 인터페이스
- **한국어**: 주요 UI 컴포넌트 및 메시지
- **확장성**: i18n 구조로 추가 언어 지원 가능

### 모니터링 및 로깅

#### 로깅 시스템
- **구조화된 로그**: JSON 형태로 구조화
- **로그 레벨**: DEBUG, INFO, WARNING, ERROR
- **컨텍스트 정보**: 사용자 ID, 요청 ID 포함
- **성능 메트릭**: 응답 시간 및 처리량

#### 헬스 체크
- **데이터베이스**: PostgreSQL 연결 상태
- **외부 서비스**: Supabase 연결 확인
- **API 엔드포인트**: `/health` 상태 점검

---

**분석 날짜**: $(date +'%Y-%m-%d')  
**분석자**: Claude Code AI Assistant  
**버전**: v1.0.0-pre-migration