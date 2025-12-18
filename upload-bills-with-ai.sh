#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

echo "=========================================="
echo "📤 UPLOADING BILLS WITH AI ANALYSIS"
echo "=========================================="
echo

# 1. Login
echo "1️⃣ Logging in..."
TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
  echo "❌ Login failed"
  exit 1
fi
echo "✅ Logged in"
echo

# 2. Upload all bills
echo "2️⃣ Uploading bills with AI analysis..."
echo

UPLOADED_IDS=()

for bill in test_bills/*.txt; do
    filename=$(basename "$bill")
    echo "📄 Uploading: $filename"
    
    RESPONSE=$(curl -s -X POST "$API/api/files/upload" \
      -H "Authorization: Bearer $TOKEN" \
      -F "file=@$bill")
    
    FILE_ID=$(echo "$RESPONSE" | jq -r '.file_id')
    AI_TAGS=$(echo "$RESPONSE" | jq -r '.ai_tags // []')
    AI_SUMMARY=$(echo "$RESPONSE" | jq -r '.ai_summary // "N/A"')
    AI_CATEGORY=$(echo "$RESPONSE" | jq -r '.ai_category // "N/A"')
    
    echo "   ✅ Uploaded (ID: $FILE_ID)"
    echo "   🤖 Category: $AI_CATEGORY"
    echo "   🏷️  Tags: $AI_TAGS"
    echo "   📝 Summary: $AI_SUMMARY"
    echo
    
    UPLOADED_IDS+=($FILE_ID)
    
    # Small delay to not overwhelm AI
    sleep 2
done

echo "=========================================="
echo "✅ ALL BILLS UPLOADED"
echo "=========================================="
echo "Uploaded ${#UPLOADED_IDS[@]} bills with IDs: ${UPLOADED_IDS[*]}"
echo

# 3. Show summary
echo "3️⃣ Fetching all bills..."
FILES=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")

echo "$FILES" | jq -r '.files[] | "ID: \(.id) | \(.filename) | Category: \(.ai_category // "N/A") | Tags: \(.ai_tags // [])"'

echo
echo "=========================================="
echo "✅ READY FOR AI QUESTIONS"
echo "=========================================="
echo
echo "Now you can:"
echo "  ./ask-ai.sh \"Where is my electricity bill?\""
echo "  ./ask-ai.sh \"How much is my internet bill and when is it due?\""
echo "  ./ask-ai.sh \"List all bills due in December\""
echo "  ./ask-ai.sh \"What's my total monthly expenses?\""
echo "=========================================="
