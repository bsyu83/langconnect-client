#!/bin/bash

# LangConnect Client - 시스템 백업 스크립트
# 작성일: 2024-01-15
# 버전: v1.0.0-pre-migration

set -e

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 로그 함수
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 백업 디렉토리 및 타임스탬프
BACKUP_DIR="backup"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
BACKUP_PREFIX="langconnect_backup_${TIMESTAMP}"

# 백업 디렉토리 생성
mkdir -p "${BACKUP_DIR}"

log_info "LangConnect Client 시스템 백업을 시작합니다..."
log_info "백업 타임스탬프: ${TIMESTAMP}"

# 1. 환경 변수 백업
log_info "1. 환경 변수 파일 백업..."
if [ -f ".env" ]; then
    cp .env "${BACKUP_DIR}/.env.${TIMESTAMP}"
    # 민감 정보 마스킹 버전 생성
    sed 's/=.*/=REDACTED/' .env > "${BACKUP_DIR}/.env.masked.${TIMESTAMP}"
    log_success "환경 변수 파일 백업 완료"
else
    log_warning ".env 파일을 찾을 수 없습니다"
fi

cp .env.example "${BACKUP_DIR}/.env.example.${TIMESTAMP}"

# 2. PostgreSQL 데이터베이스 백업
log_info "2. PostgreSQL 데이터베이스 백업..."

# Docker 컨테이너 실행 확인
if docker ps | grep -q "langconnect-postgres"; then
    log_info "PostgreSQL 컨테이너가 실행 중입니다. 데이터베이스를 백업합니다..."
    
    # 전체 데이터베이스 덤프
    docker exec langconnect-postgres pg_dump -U vway vway_db > "${BACKUP_DIR}/db_full_${TIMESTAMP}.sql"
    
    # 스키마만 백업
    docker exec langconnect-postgres pg_dump -U vway -s vway_db > "${BACKUP_DIR}/db_schema_${TIMESTAMP}.sql"
    
    # 데이터만 백업 (압축)
    docker exec langconnect-postgres pg_dump -U vway -a --format=custom vway_db > "${BACKUP_DIR}/db_data_${TIMESTAMP}.dump"
    
    log_success "데이터베이스 백업 완료"
else
    log_warning "PostgreSQL 컨테이너가 실행되지 않았습니다. make up을 먼저 실행하세요."
    
    # 대안: 로컬 PostgreSQL 연결 시도
    if command -v pg_dump >/dev/null 2>&1; then
        log_info "로컬 PostgreSQL에 연결을 시도합니다..."
        pg_dump -h localhost -p 5432 -U vway vway_db > "${BACKUP_DIR}/db_full_${TIMESTAMP}.sql" 2>/dev/null && \
            log_success "로컬 PostgreSQL 백업 완료" || \
            log_error "데이터베이스 백업 실패"
    else
        log_error "pg_dump를 찾을 수 없습니다. PostgreSQL 클라이언트를 설치하거나 Docker를 사용하세요."
    fi
fi

# 3. Docker 볼륨 백업
log_info "3. Docker 볼륨 백업..."
if docker volume ls | grep -q "langconnect-client_postgres_data"; then
    docker run --rm -v langconnect-client_postgres_data:/data -v "$(pwd)/${BACKUP_DIR}":/backup \
        alpine tar czf "/backup/postgres_volume_${TIMESTAMP}.tar.gz" -C /data .
    log_success "Docker 볼륨 백업 완료"
else
    log_warning "PostgreSQL 볼륨을 찾을 수 없습니다"
fi

# 4. 의존성 목록 백업
log_info "4. 의존성 목록 백업..."

# Python 의존성
if command -v uv >/dev/null 2>&1; then
    uv pip freeze > "${BACKUP_DIR}/requirements_freeze_${TIMESTAMP}.txt"
    log_success "Python 의존성 목록 백업 완료"
else
    cp requirements.txt "${BACKUP_DIR}/requirements_${TIMESTAMP}.txt"
    log_warning "uv를 찾을 수 없어 requirements.txt를 복사했습니다"
fi

# Node.js 의존성
if [ -d "next-connect-ui" ]; then
    cd next-connect-ui
    if [ -f "package.json" ]; then
        cp package.json "../${BACKUP_DIR}/package_${TIMESTAMP}.json"
        cp package-lock.json "../${BACKUP_DIR}/package-lock_${TIMESTAMP}.json" 2>/dev/null || true
        
        # 설치된 패키지 목록
        if command -v npm >/dev/null 2>&1; then
            npm list --json > "../${BACKUP_DIR}/npm_list_${TIMESTAMP}.json" 2>/dev/null || true
        fi
    fi
    cd ..
    log_success "Node.js 의존성 목록 백업 완료"
fi

# 5. 프로젝트 메타데이터 백업
log_info "5. 프로젝트 메타데이터 백업..."
cp pyproject.toml "${BACKUP_DIR}/pyproject_${TIMESTAMP}.toml"
cp Makefile "${BACKUP_DIR}/Makefile_${TIMESTAMP}"
cp docker-compose.yml "${BACKUP_DIR}/docker-compose_${TIMESTAMP}.yml"

# Git 정보
if [ -d ".git" ]; then
    git log --oneline -10 > "${BACKUP_DIR}/git_log_${TIMESTAMP}.txt"
    git status --porcelain > "${BACKUP_DIR}/git_status_${TIMESTAMP}.txt"
    git remote -v > "${BACKUP_DIR}/git_remotes_${TIMESTAMP}.txt"
fi

log_success "프로젝트 메타데이터 백업 완료"

# 6. 시스템 정보 수집
log_info "6. 시스템 정보 수집..."
cat > "${BACKUP_DIR}/system_info_${TIMESTAMP}.txt" << EOF
백업 생성 정보
===============
날짜: $(date)
사용자: $(whoami)
호스트: $(hostname)
작업 디렉토리: $(pwd)
운영체제: $(uname -a)

Docker 정보
===========
Docker 버전: $(docker --version 2>/dev/null || echo "Docker not found")
Docker Compose 버전: $(docker-compose --version 2>/dev/null || echo "Docker Compose not found")

실행 중인 컨테이너:
$(docker ps 2>/dev/null || echo "Cannot access Docker")

볼륨 목록:
$(docker volume ls 2>/dev/null || echo "Cannot access Docker volumes")

Python 환경
===========
Python 버전: $(python --version 2>/dev/null || echo "Python not found")
UV 버전: $(uv --version 2>/dev/null || echo "UV not found")

Node.js 환경
============
Node.js 버전: $(node --version 2>/dev/null || echo "Node.js not found")
NPM 버전: $(npm --version 2>/dev/null || echo "NPM not found")

디스크 사용량
=============
$(df -h . 2>/dev/null || echo "Cannot get disk usage")
EOF

# 7. 백업 파일 목록 및 크기 정보
log_info "7. 백업 완료 정보 생성..."
cat > "${BACKUP_DIR}/backup_manifest_${TIMESTAMP}.txt" << EOF
LangConnect Client 백업 매니페스트
================================
백업 생성 시각: $(date)
백업 ID: ${BACKUP_PREFIX}

백업된 파일 목록:
EOF

# 백업된 파일 목록과 크기 추가
ls -la "${BACKUP_DIR}/"*"${TIMESTAMP}"* >> "${BACKUP_DIR}/backup_manifest_${TIMESTAMP}.txt" 2>/dev/null || true

# 8. 백업 검증
log_info "8. 백업 파일 검증..."
BACKUP_FILES=(
    ".env.${TIMESTAMP}"
    ".env.example.${TIMESTAMP}"
    "pyproject_${TIMESTAMP}.toml"
    "docker-compose_${TIMESTAMP}.yml"
    "system_info_${TIMESTAMP}.txt"
    "backup_manifest_${TIMESTAMP}.txt"
)

MISSING_FILES=()
for file in "${BACKUP_FILES[@]}"; do
    if [ ! -f "${BACKUP_DIR}/${file}" ]; then
        MISSING_FILES+=("${file}")
    fi
done

if [ ${#MISSING_FILES[@]} -eq 0 ]; then
    log_success "모든 필수 백업 파일이 생성되었습니다"
else
    log_warning "누락된 백업 파일: ${MISSING_FILES[*]}"
fi

# 9. 백업 아카이브 생성 (선택적)
read -p "백업을 단일 아카이브 파일로 압축하시겠습니까? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    log_info "백업 아카이브 생성 중..."
    tar -czf "${BACKUP_PREFIX}.tar.gz" -C "${BACKUP_DIR}" $(ls "${BACKUP_DIR}" | grep "${TIMESTAMP}")
    log_success "백업 아카이브 생성 완료: ${BACKUP_PREFIX}.tar.gz"
fi

# 백업 요약 출력
echo
log_success "=== 백업 완료 ==="
log_info "백업 위치: ${BACKUP_DIR}/"
log_info "백업 타임스탬프: ${TIMESTAMP}"
log_info "생성된 파일 수: $(find "${BACKUP_DIR}" -name "*${TIMESTAMP}*" | wc -l)"

echo
echo "백업된 주요 파일:"
find "${BACKUP_DIR}" -name "*${TIMESTAMP}*" -exec basename {} \; | sort

echo
log_info "복원을 위해 backup/restore_instructions.md 파일을 참조하세요"
log_success "백업이 성공적으로 완료되었습니다!"