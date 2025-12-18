#!/usr/bin/env bash
set -euo pipefail

# ==========================================
# Upload file to Lavix Vault with AI Analysis
# ==========================================

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Check if file argument provided
if [ $# -eq 0 ]; then
    echo -e "${RED}❌ Error: No file specified${NC}"
    echo
    echo "Usage:"
    echo "  $0 <file_path>"
    echo
    echo "Examples:"
    echo "  $0 ~/Documents/Invoice.pdf"
    echo "  $0 \"~/Documents/Appointment Receipt.pdf\""
    echo "  $0 ./my-bill.txt"
    exit 1
fi

FILE_PATH="$1"

# Expand tilde and resolve path
FILE_PATH="${FILE_PATH/#\~/$HOME}"

# Check if file exists
if [ ! -f "$FILE_PATH" ]; then
    echo -e "${RED}❌ Error: File not found: $FILE_PATH${NC}"
    exit 1
fi

FILENAME=$(basename "$FILE_PATH")
FILESIZE=$(du -h "$FILE_PATH" | cut -f1)

echo
echo "=========================================="
echo -e "${CYAN}📤 UPLOADING TO LAVIX VAULT${NC}"
echo "=========================================="
echo -e "${BLUE}📄 File:${NC} $FILENAME"
echo -e "${BLUE}📊 Size:${NC} $FILESIZE"
echo "=========================================="
echo

# 1. Login
echo -e "${YELLOW}🔑 Authenticating...${NC}"
TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
    echo -e "${RED}❌ Authentication failed${NC}"
    exit 1
fi
echo -e "${GREEN}✅ Authenticated${NC}"
echo

# 2. Upload file with AI analysis
echo -e "${YELLOW}🤖 Uploading and analyzing with AI...${NC}"
echo -e "${CYAN}(This may take a few seconds)${NC}"
echo

RESPONSE=$(curl -s -X POST "$API/api/files/upload" \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@$FILE_PATH")

# Check if upload was successful
if echo "$RESPONSE" | jq -e '.file_id' > /dev/null 2>&1; then
    FILE_ID=$(echo "$RESPONSE" | jq -r '.file_id')
    AI_TAGS=$(echo "$RESPONSE" | jq -r '.ai_tags // []')
    AI_SUMMARY=$(echo "$RESPONSE" | jq -r '.ai_summary // "No summary available"')
    AI_CATEGORY=$(echo "$RESPONSE" | jq -r '.ai_category // "uncategorized"')
    
    echo "=========================================="
    echo -e "${GREEN}✅ UPLOAD SUCCESSFUL${NC}"
    echo "=========================================="
    echo -e "${BLUE}📋 File ID:${NC} $FILE_ID"
    echo -e "${BLUE}📂 Category:${NC} $AI_CATEGORY"
    echo -e "${BLUE}🏷️  Tags:${NC}"
    echo "$AI_TAGS" | jq -r '.[] | "     • \(.)"'
    echo -e "${BLUE}📝 Summary:${NC}"
    echo "   $AI_SUMMARY"
    echo "=========================================="
    echo
    echo -e "${GREEN}💡 You can now ask questions about this file:${NC}"
    echo -e "   ${CYAN}./ask-ai.sh \"What is in $FILENAME?\"${NC}"
    echo -e "   ${CYAN}./ask-ai.sh \"Show me details from $FILENAME\"${NC}"
    echo "=========================================="
    echo
    
else
    # Upload failed, show error
    echo -e "${RED}❌ UPLOAD FAILED${NC}"
    echo "=========================================="
    ERROR_MSG=$(echo "$RESPONSE" | jq -r '.detail // .message // "Unknown error"')
    echo -e "${RED}Error:${NC} $ERROR_MSG"
    echo "=========================================="
    exit 1
fi
