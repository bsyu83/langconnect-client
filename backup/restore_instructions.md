# LangConnect Client - 시스템 복원 절차

## 개요

이 문서는 LangConnect Client 시스템의 완전한 복원 절차를 설명합니다. 백업된 데이터를 사용하여 시스템을 이전 상태로 복원할 수 있습니다.

## 사전 요구사항

### 필수 소프트웨어
- **Docker**: 20.10+ 
- **Docker Compose**: 2.0+
- **Git**: 최신 버전
- **Node.js**: 20+ (선택적, 개발 환경용)
- **Python**: 3.11+ (선택적, 개발 환경용)
- **UV**: 최신 버전 (선택적, Python 의존성 관리용)

### 시스템 요구사항
- **디스크 공간**: 최소 5GB 사용 가능
- **메모리**: 최소 4GB RAM
- **네트워크**: 인터넷 연결 (Docker 이미지 다운로드용)

## 복원 시나리오별 절차

### 시나리오 1: 완전한 새 환경 복원

#### 1.1 저장소 클론 및 백업 태그 체크아웃

```bash
# 저장소 클론
git clone <repository-url> langconnect-client
cd langconnect-client

# 백업 태그로 체크아웃 (예시)
git checkout v1.0.0-pre-migration

# 또는 특정 커밋으로 체크아웃
git checkout <commit-hash>
```

#### 1.2 백업 파일 확인

```bash
# 백업 디렉토리 확인
ls -la backup/

# 백업 매니페스트 확인
cat backup/backup_manifest_YYYYMMDD_HHMMSS.txt
```

백업 파일에 다음이 포함되어야 합니다:
- `.env.TIMESTAMP` - 환경 변수 파일
- `db_full_TIMESTAMP.sql` - 전체 데이터베이스 덤프
- `postgres_volume_TIMESTAMP.tar.gz` - PostgreSQL 데이터 볼륨
- `requirements_freeze_TIMESTAMP.txt` - Python 의존성
- `package_TIMESTAMP.json` - Node.js 의존성

#### 1.3 환경 변수 복원

```bash
# 백업된 환경 변수 파일 복원
cp backup/.env.TIMESTAMP .env

# 환경 변수 확인 및 수정
nano .env
```

**중요한 환경 변수 확인**:
```bash
# Supabase 설정
SUPABASE_URL=https://your-project.supabase.co
SUPABASE_KEY=your-supabase-anon-key
SUPABASE_JWT_SECRET=your-jwt-secret

# OpenAI 설정
OPENAI_API_KEY=your-openai-api-key

# 데이터베이스 설정
POSTGRES_HOST=vway
POSTGRES_PORT=5432
POSTGRES_USER=vway
POSTGRES_PASSWORD=vway123!
POSTGRES_DB=vway_db

# NextAuth 설정
NEXTAUTH_SECRET=langconnect-next-server-secret
NEXTAUTH_URL=http://localhost:3000
```

#### 1.4 Docker 환경 준비

```bash
# Docker 서비스 상태 확인
docker --version
docker-compose --version

# 기존 컨테이너 및 볼륨 정리 (필요시)
docker-compose down -v
docker volume prune -f
```

### 시나리오 2: 데이터베이스만 복원

#### 2.1 PostgreSQL 서비스 시작

```bash
# PostgreSQL 컨테이너만 시작
docker-compose up -d postgres

# 컨테이너 실행 확인
docker ps | grep postgres
```

#### 2.2 데이터베이스 복원

**방법 A: SQL 덤프 파일 복원**
```bash
# 전체 데이터베이스 복원
docker exec -i langconnect-postgres psql -U vway vway_db < backup/db_full_TIMESTAMP.sql

# 또는 스키마와 데이터 별도 복원
docker exec -i langconnect-postgres psql -U vway vway_db < backup/db_schema_TIMESTAMP.sql
docker exec -i langconnect-postgres pg_restore -U vway -d vway_db backup/db_data_TIMESTAMP.dump
```

**방법 B: Docker 볼륨 복원**
```bash
# PostgreSQL 컨테이너 중지
docker-compose stop postgres

# 기존 볼륨 데이터 백업 (안전장치)
docker run --rm -v langconnect-client_postgres_data:/data -v $(pwd)/backup:/backup \
  alpine tar czf /backup/existing_volume_backup.tar.gz -C /data .

# 볼륨 데이터 복원
docker run --rm -v langconnect-client_postgres_data:/data -v $(pwd)/backup:/backup \
  alpine tar xzf /backup/postgres_volume_TIMESTAMP.tar.gz -C /data

# PostgreSQL 컨테이너 재시작
docker-compose up -d postgres
```

#### 2.3 데이터베이스 연결 확인

```bash
# 연결 테스트
docker exec langconnect-postgres psql -U vway vway_db -c "SELECT COUNT(*) FROM langchain_pg_collection;"

# 테이블 목록 확인
docker exec langconnect-postgres psql -U vway vway_db -c "\dt"

# pgvector 확장 확인
docker exec langconnect-postgres psql -U vway vway_db -c "SELECT * FROM pg_extension WHERE extname='vector';"
```

### 시나리오 3: 전체 시스템 복원

#### 3.1 전체 스택 시작

```bash
# 모든 서비스 빌드 및 시작
make build
make up

# 또는 Docker Compose 직접 사용
docker-compose build
docker-compose up -d
```

#### 3.2 서비스 상태 확인

```bash
# 컨테이너 상태 확인
docker ps

# 로그 확인
docker-compose logs -f

# 개별 서비스 로그
docker-compose logs api
docker-compose logs nextjs
docker-compose logs postgres
```

#### 3.3 헬스 체크

```bash
# API 서버 헬스 체크
curl http://localhost:8080/health

# 프론트엔드 접근 확인
curl http://localhost:3000

# 데이터베이스 연결 확인
docker exec langconnect-postgres pg_isready -U vway -d vway_db
```

## 복원 검증 절차

### 1. 기능 테스트

#### 1.1 인증 테스트
```bash
# 회원가입 테스트
curl -X POST http://localhost:8080/auth/signup \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"testpass123"}'

# 로그인 테스트
curl -X POST http://localhost:8080/auth/signin \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com","password":"testpass123"}'
```

#### 1.2 컬렉션 API 테스트
```bash
# 컬렉션 목록 조회 (인증 토큰 필요)
curl -X GET http://localhost:8080/collections \
  -H "Authorization: Bearer <access_token>"

# 새 컬렉션 생성
curl -X POST http://localhost:8080/collections \
  -H "Authorization: Bearer <access_token>" \
  -H "Content-Type: application/json" \
  -d '{"name":"test-collection","metadata":{"description":"Test collection"}}'
```

#### 1.3 프론트엔드 접근 테스트
1. 브라우저에서 http://localhost:3000 접근
2. 로그인 페이지 표시 확인
3. 회원가입/로그인 기능 테스트
4. 컬렉션 생성 및 문서 업로드 테스트

### 2. 데이터 무결성 검증

```sql
-- 컬렉션 수 확인
SELECT COUNT(*) FROM langchain_pg_collection;

-- 문서 수 확인  
SELECT COUNT(*) FROM langchain_pg_embedding;

-- 컬렉션별 문서 수 통계
SELECT 
  c.name,
  COUNT(e.id) as document_count
FROM langchain_pg_collection c
LEFT JOIN langchain_pg_embedding e ON c.uuid = e.collection_id
GROUP BY c.uuid, c.name;

-- 벡터 차원 확인
SELECT array_length(embedding, 1) as dimension_count
FROM langchain_pg_embedding
LIMIT 1;
```

### 3. MCP 서버 테스트

```bash
# MCP 서버 실행 (stdio 모드)
uv run python mcpserver/mcp_server.py

# MCP SSE 서버 실행
./run_mcp_sse.sh

# MCP 설정 생성
make mcp
```

## 문제 해결

### 일반적인 문제들

#### 1. Docker 컨테이너 실행 실패

**증상**: 컨테이너가 시작되지 않거나 즉시 종료됨

**해결책**:
```bash
# 컨테이너 로그 확인
docker-compose logs <service-name>

# 포트 충돌 확인
netstat -tulpn | grep :5432
netstat -tulpn | grep :3000
netstat -tulpn | grep :8080

# Docker 데몬 재시작
sudo systemctl restart docker

# Docker Compose 강제 재빌드
docker-compose build --no-cache
docker-compose up -d --force-recreate
```

#### 2. 데이터베이스 연결 실패

**증상**: `FATAL: password authentication failed` 오류

**해결책**:
```bash
# 환경 변수 확인
grep POSTGRES .env

# 데이터베이스 컨테이너 로그 확인
docker-compose logs postgres

# 데이터베이스 컨테이너 재시작
docker-compose restart postgres

# pgvector 확장 수동 설치
docker exec langconnect-postgres psql -U vway vway_db -c "CREATE EXTENSION IF NOT EXISTS vector;"
```

#### 3. 환경 변수 문제

**증상**: API 키 관련 오류 또는 인증 실패

**해결책**:
```bash
# 환경 변수 마스킹 해제
cp backup/.env.TIMESTAMP .env

# Supabase 설정 확인
echo $SUPABASE_URL
echo $SUPABASE_KEY

# OpenAI API 키 테스트
curl -H "Authorization: Bearer $OPENAI_API_KEY" \
  https://api.openai.com/v1/models | head -20
```

#### 4. 의존성 충돌

**증상**: 패키지 설치 오류 또는 버전 불일치

**해결책**:
```bash
# Python 의존성 재설치
uv sync --reinstall

# Node.js 의존성 재설치
cd next-connect-ui
rm -rf node_modules package-lock.json
npm install
cd ..

# Docker 이미지 재빌드
docker-compose build --no-cache
```

### 긴급 복구 절차

#### 1. 최소 기능 복구

데이터베이스가 손상된 경우, 최소한의 기능을 위해 빈 데이터베이스로 시작:

```bash
# 새 데이터베이스 초기화
docker-compose down -v
docker-compose up -d postgres

# pgvector 확장 설치
docker exec langconnect-postgres psql -U vway vway_db -c "CREATE EXTENSION IF NOT EXISTS vector;"

# 애플리케이션 서비스 시작
docker-compose up -d
```

#### 2. 부분 데이터 복구

```bash
# 컬렉션 메타데이터만 복구
docker exec -i langconnect-postgres psql -U vway vway_db -c "TRUNCATE langchain_pg_embedding;"
docker exec -i langconnect-postgres psql -U vway vway_db < backup/db_schema_TIMESTAMP.sql

# 특정 컬렉션만 복구
cat backup/db_full_TIMESTAMP.sql | grep "specific-collection" | \
  docker exec -i langconnect-postgres psql -U vway vway_db
```

## 복원 후 확인 사항

### 체크리스트

- [ ] 모든 Docker 컨테이너가 정상 실행 중
- [ ] PostgreSQL 데이터베이스 연결 가능
- [ ] pgvector 확장 설치 완료
- [ ] 환경 변수 올바르게 설정
- [ ] API 서버 헬스 체크 통과
- [ ] 프론트엔드 접근 가능
- [ ] 인증 시스템 작동
- [ ] 컬렉션 CRUD 작동
- [ ] 문서 업로드/검색 작동
- [ ] MCP 서버 연결 가능
- [ ] 벡터 검색 기능 정상
- [ ] 데이터 무결성 검증 완료

### 성능 확인

```bash
# API 응답 시간 측정
time curl http://localhost:8080/health

# 데이터베이스 쿼리 성능
docker exec langconnect-postgres psql -U vway vway_db -c "\timing on" -c "SELECT COUNT(*) FROM langchain_pg_embedding;"

# 메모리 사용량
docker stats --no-stream
```

## 백업 스케줄 권장사항

복원이 완료된 후, 정기적인 백업 스케줄을 설정하는 것을 권장합니다:

```bash
# 일일 백업 (crontab 예시)
0 2 * * * /path/to/langconnect-client/backup_system.sh

# 주간 전체 백업
0 1 * * 0 /path/to/langconnect-client/backup_system.sh && \
  tar -czf weekly_backup_$(date +%Y%m%d).tar.gz backup/
```

---

**작성일**: 2024-01-15  
**버전**: v1.0.0-pre-migration  
**최종 업데이트**: 시스템 분석 완료 후  

**중요**: 복원 전에 반드시 현재 시스템을 백업하고, 테스트 환경에서 복원 절차를 검증한 후 프로덕션에 적용하세요.