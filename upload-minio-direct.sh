#!/usr/bin/env bash
set -euo pipefail

# ==========================================
# Direct MinIO Upload (No Encryption - Testing Only)
# ==========================================

# MinIO Configuration
MINIO_ENDPOINT="localhost:9002"
MINIO_ACCESS_KEY="vaultadmin"
MINIO_SECRET_KEY="vaultadmin123"
MINIO_BUCKET="vault-files"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
RED='\033[0;31m'
NC='\033[0m'

# Check if file provided
if [ $# -eq 0 ]; then
    echo -e "${RED}Usage: $0 <file_path>${NC}"
    echo "Example: $0 ~/Documents/test.pdf"
    exit 1
fi

FILE_PATH="$1"
FILE_PATH="${FILE_PATH/#\~/$HOME}"

if [ ! -f "$FILE_PATH" ]; then
    echo -e "${RED}❌ File not found: $FILE_PATH${NC}"
    exit 1
fi

FILENAME=$(basename "$FILE_PATH")
FILESIZE=$(du -h "$FILE_PATH" | cut -f1)

echo
echo "=========================================="
echo -e "${CYAN}📤 DIRECT MINIO UPLOAD${NC}"
echo "=========================================="
echo -e "${BLUE}📄 File:${NC} $FILENAME"
echo -e "${BLUE}📊 Size:${NC} $FILESIZE"
echo -e "${BLUE}🪣 Bucket:${NC} $MINIO_BUCKET"
echo "=========================================="
echo

# Install mc (MinIO Client) if not present
if ! command -v mc &> /dev/null; then
    echo -e "${CYAN}📦 Installing MinIO client...${NC}"
    wget -q https://dl.min.io/client/mc/release/linux-amd64/mc -O /tmp/mc
    chmod +x /tmp/mc
    MC_CMD="/tmp/mc"
else
    MC_CMD="mc"
fi

# Configure MinIO alias
echo -e "${CYAN}🔧 Configuring MinIO connection...${NC}"
$MC_CMD alias set lavix-minio http://$MINIO_ENDPOINT $MINIO_ACCESS_KEY $MINIO_SECRET_KEY > /dev/null 2>&1

# Create bucket if doesn't exist
$MC_CMD mb lavix-minio/$MINIO_BUCKET > /dev/null 2>&1 || true

# Upload file
echo -e "${CYAN}⬆️  Uploading...${NC}"
UPLOAD_OUTPUT=$($MC_CMD cp "$FILE_PATH" lavix-minio/$MINIO_BUCKET/$FILENAME 2>&1)

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✅ Upload successful!${NC}"
    echo
    echo "=========================================="
    echo -e "${BLUE}📍 MinIO Path:${NC} $MINIO_BUCKET/$FILENAME"
    echo "=========================================="
    echo
    
    # Get file info
    echo -e "${CYAN}📋 File Details:${NC}"
    $MC_CMD stat lavix-minio/$MINIO_BUCKET/$FILENAME
    
    echo
    echo "=========================================="
    echo -e "${GREEN}💡 Access via:${NC}"
    echo -e "   ${CYAN}Browser: http://localhost:9090${NC}"
    echo -e "   ${CYAN}MinIO Console: Login with credentials above${NC}"
    echo "=========================================="
    
else
    echo -e "${RED}❌ Upload failed${NC}"
    echo "$UPLOAD_OUTPUT"
    exit 1
fi
