# LangConnect Client - 데이터베이스 스키마

## 개요

LangConnect Client는 PostgreSQL 16과 pgvector 확장을 사용하여 벡터 데이터베이스 기능을 구현합니다. LangChain-Postgres 통합을 통해 문서 저장 및 벡터 검색을 제공합니다.

## 데이터베이스 설정

### PostgreSQL 구성
- **버전**: PostgreSQL 16
- **확장**: pgvector (벡터 연산 지원)
- **이미지**: pgvector/pgvector:pg16
- **인증**: SCRAM-SHA-256

### 연결 설정
```yaml
Host: postgres (Docker 컨테이너 내부) / localhost (로컬)
Port: 5432
Database: vway_db
User: vway
Password: vway123!
SSL Mode: disable (개발 환경)
```

## 핵심 테이블 구조

### 1. langchain_pg_collection 테이블

벡터 컬렉션 메타데이터를 저장하는 테이블입니다.

```sql
CREATE TABLE langchain_pg_collection (
    uuid UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR NOT NULL,
    cmetadata JSONB DEFAULT '{}',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 인덱스
CREATE UNIQUE INDEX idx_collection_name ON langchain_pg_collection(name);
CREATE INDEX idx_collection_metadata ON langchain_pg_collection USING GIN(cmetadata);
```

**컬럼 설명**:
- `uuid`: 컬렉션 고유 식별자 (UUID)
- `name`: 컬렉션 이름 (고유값)
- `cmetadata`: 컬렉션 메타데이터 (JSONB)
- `created_at`: 생성 일시
- `updated_at`: 수정 일시

**예시 데이터**:
```json
{
  "uuid": "550e8400-e29b-41d4-a716-446655440000",
  "name": "research-documents", 
  "cmetadata": {
    "description": "Research paper collection",
    "tags": ["AI", "ML", "research"],
    "owner": "user@example.com"
  },
  "created_at": "2024-01-15T10:30:00Z",
  "updated_at": "2024-01-15T10:30:00Z"
}
```

### 2. langchain_pg_embedding 테이블

문서 청크와 벡터 임베딩을 저장하는 메인 테이블입니다.

```sql
CREATE TABLE langchain_pg_embedding (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    collection_id UUID REFERENCES langchain_pg_collection(uuid) ON DELETE CASCADE,
    embedding VECTOR(1536), -- OpenAI text-embedding-3-small 차원
    document TEXT NOT NULL,
    cmetadata JSONB DEFAULT '{}',
    custom_id VARCHAR,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- 인덱스
CREATE INDEX idx_embedding_collection ON langchain_pg_embedding(collection_id);
CREATE INDEX idx_embedding_metadata ON langchain_pg_embedding USING GIN(cmetadata);
CREATE INDEX idx_embedding_custom_id ON langchain_pg_embedding(custom_id);
CREATE INDEX idx_embedding_vector ON langchain_pg_embedding USING ivfflat (embedding vector_cosine_ops) WITH (lists = 100);
```

**컬럼 설명**:
- `id`: 문서 청크 고유 식별자 (UUID)
- `collection_id`: 소속 컬렉션 참조 (FK)
- `embedding`: 1536차원 벡터 임베딩 (pgvector 타입)
- `document`: 문서 청크 텍스트 내용
- `cmetadata`: 문서 메타데이터 (JSONB)
- `custom_id`: 사용자 정의 ID (파일 ID 등)
- `created_at`: 생성 일시
- `updated_at`: 수정 일시

**예시 데이터**:
```json
{
  "id": "doc-550e8400-e29b-41d4-a716-446655440001",
  "collection_id": "550e8400-e29b-41d4-a716-446655440000",
  "embedding": [0.1, -0.2, 0.3, ..., 0.05], // 1536개 float 배열
  "document": "This is a chunk of text from a research paper about artificial intelligence...",
  "cmetadata": {
    "source": "research_paper.pdf",
    "page": 3,
    "file_id": "file-uuid-123",
    "chunk_index": 5,
    "total_chunks": 25
  },
  "custom_id": "file-uuid-123",
  "created_at": "2024-01-15T10:35:00Z",
  "updated_at": "2024-01-15T10:35:00Z"
}
```

## 데이터 관계

### 일대다 관계
```
langchain_pg_collection (1) --> langchain_pg_embedding (N)
```

- 하나의 컬렉션에는 여러 문서 청크가 포함될 수 있습니다
- 컬렉션 삭제 시 관련 문서들이 CASCADE로 함께 삭제됩니다
- `collection_id` 외래 키로 관계를 유지합니다

### 사용자별 격리
```
사용자 ID (애플리케이션 레벨) --> 컬렉션 (데이터베이스 레벨)
```

- 데이터베이스 레벨에서는 사용자 구분이 없습니다
- 애플리케이션 레벨에서 Supabase 인증을 통해 사용자별로 컬렉션 접근을 제어합니다
- `CollectionsManager` 클래스에서 `user_id`를 사용하여 접근 제어를 구현합니다

## 벡터 연산 및 인덱싱

### pgvector 설정
```sql
-- pgvector 확장 활성화
CREATE EXTENSION IF NOT EXISTS vector;

-- 벡터 연산자
-- <-> : 코사인 거리
-- <#> : 음의 내적
-- <=> : L2 거리 (유클리드 거리)
```

### 인덱스 전략
- **IVFFlat 인덱스**: 코사인 유사도 검색용
- **GIN 인덱스**: JSONB 메타데이터 검색용
- **B-Tree 인덱스**: UUID 및 텍스트 필드 검색용

### 벡터 검색 쿼리 예시
```sql
-- 코사인 유사도 기반 검색
SELECT id, document, cmetadata, 1 - (embedding <-> $1) AS similarity
FROM langchain_pg_embedding 
WHERE collection_id = $2
ORDER BY embedding <-> $1
LIMIT $3;

-- 메타데이터 필터링과 함께 검색
SELECT id, document, cmetadata, 1 - (embedding <-> $1) AS similarity
FROM langchain_pg_embedding 
WHERE collection_id = $2 
  AND cmetadata @> $3  -- JSONB 포함 연산자
ORDER BY embedding <-> $1
LIMIT $4;
```

## 데이터 모델 매핑

### Pydantic 모델과 데이터베이스 매핑

#### CollectionResponse 모델
```python
class CollectionResponse(BaseModel):
    uuid: str                    # langchain_pg_collection.uuid
    name: str                    # langchain_pg_collection.name
    metadata: dict[str, Any]     # langchain_pg_collection.cmetadata
    document_count: int          # 계산된 필드 (COUNT 쿼리)
    chunk_count: int            # 계산된 필드 (COUNT 쿼리)
```

#### DocumentResponse 모델
```python
class DocumentResponse(BaseModel):
    id: str                      # langchain_pg_embedding.id
    collection_id: str           # langchain_pg_embedding.collection_id
    content: str                 # langchain_pg_embedding.document
    metadata: dict[str, Any]     # langchain_pg_embedding.cmetadata
    created_at: str             # langchain_pg_embedding.created_at
    updated_at: str             # langchain_pg_embedding.updated_at
```

## 데이터 생명주기

### 1. 컬렉션 생성
```sql
INSERT INTO langchain_pg_collection (name, cmetadata)
VALUES ($1, $2)
RETURNING uuid, name, cmetadata;
```

### 2. 문서 처리 및 저장
1. **파일 업로드**: 사용자가 PDF, TXT, MD, DOCX, HTML 파일 업로드
2. **문서 파싱**: 파일 형식에 따라 텍스트 추출
3. **청킹**: 1000자 단위로 분할 (200자 오버랩)
4. **임베딩**: OpenAI text-embedding-3-small 모델로 벡터화
5. **저장**: 청크와 임베딩을 데이터베이스에 저장

### 3. 검색 처리
1. **쿼리 임베딩**: 검색 쿼리를 벡터로 변환
2. **벡터 검색**: 코사인 유사도 기반 검색
3. **하이브리드 검색**: 키워드 검색과 의미적 검색 결합
4. **결과 반환**: 유사도 점수와 함께 문서 반환

### 4. 데이터 삭제
```sql
-- 특정 문서 삭제
DELETE FROM langchain_pg_embedding WHERE id = $1;

-- 파일 기반 일괄 삭제
DELETE FROM langchain_pg_embedding WHERE custom_id = $1;

-- 컬렉션 삭제 (CASCADE로 관련 문서도 삭제)
DELETE FROM langchain_pg_collection WHERE uuid = $1;
```

## 성능 최적화

### 청킹 전략
- **청크 크기**: 1000자 (토큰 기준 약 750개)
- **오버랩**: 200자 (컨텍스트 유지)
- **분할 방법**: RecursiveCharacterTextSplitter 사용

### 임베딩 최적화
- **모델**: OpenAI text-embedding-3-small (1536차원)
- **배치 처리**: 여러 청크를 한 번에 임베딩
- **캐싱**: 동일 텍스트 재임베딩 방지

### 쿼리 최적화
- **인덱스 활용**: IVFFlat 벡터 인덱스로 빠른 근사 검색
- **제한된 결과**: LIMIT을 사용하여 메모리 사용량 제어
- **메타데이터 필터링**: GIN 인덱스로 효율적인 JSONB 검색

## 백업 및 복구

### 데이터베이스 백업
```bash
# 전체 데이터베이스 덤프
docker exec langconnect-postgres pg_dump -U vway vway_db > backup.sql

# 스키마만 백업
docker exec langconnect-postgres pg_dump -U vway -s vway_db > schema.sql

# 데이터만 백업
docker exec langconnect-postgres pg_dump -U vway -a vway_db > data.sql
```

### pgvector 특별 고려사항
- 벡터 데이터는 바이너리 형태로 저장되므로 텍스트 덤프가 매우 클 수 있습니다
- `pg_dump --format=custom`을 사용하여 압축된 백업 생성을 권장합니다
- 벡터 인덱스는 복구 후 재구축이 필요할 수 있습니다

### 복구 절차
```bash
# 데이터베이스 복구
docker exec -i langconnect-postgres psql -U vway vway_db < backup.sql

# 인덱스 재구축 (필요시)
docker exec langconnect-postgres psql -U vway -d vway_db -c "REINDEX TABLE langchain_pg_embedding;"
```

## 모니터링 및 유지보수

### 용량 모니터링
```sql
-- 테이블 크기 확인
SELECT 
    schemaname,
    tablename,
    pg_size_pretty(pg_total_relation_size(schemaname||'.'||tablename)) as size
FROM pg_tables 
WHERE schemaname = 'public';

-- 벡터 데이터 통계
SELECT 
    collection_id,
    COUNT(*) as document_count,
    AVG(length(document)) as avg_chunk_length
FROM langchain_pg_embedding 
GROUP BY collection_id;
```

### 성능 모니터링
```sql
-- 느린 쿼리 확인
SELECT query, mean_exec_time, calls 
FROM pg_stat_statements 
WHERE query LIKE '%langchain_pg_embedding%'
ORDER BY mean_exec_time DESC;

-- 인덱스 사용률
SELECT 
    indexname,
    idx_tup_read,
    idx_tup_fetch
FROM pg_stat_user_indexes 
WHERE relname = 'langchain_pg_embedding';
```

---

**작성일**: 2024-01-15  
**데이터베이스 버전**: PostgreSQL 16 + pgvector  
**벡터 차원**: 1536 (OpenAI text-embedding-3-small)  
**스키마 버전**: v1.0.0-pre-migration