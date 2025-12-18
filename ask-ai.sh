#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

if [ $# -eq 0 ]; then
    echo "Usage: ./ask-ai.sh \"Your question\""
    echo
    echo "Examples:"
    echo "  ./ask-ai.sh \"Where is my electricity bill?\""
    echo "  ./ask-ai.sh \"How much is my internet bill?\""
    echo "  ./ask-ai.sh \"When is my water bill due?\""
    echo "  ./ask-ai.sh \"List all bills due in December\""
    exit 1
fi

QUESTION="$1"

echo "=========================================="
echo "🤖 AI ASSISTANT"
echo "=========================================="
echo "Question: $QUESTION"
echo

# 1. Login
TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
  echo "❌ Login failed"
  exit 1
fi

# 2. Get all files with AI metadata
echo "📚 Searching your vault..."
FILES=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")

# 3. Call AI Q&A endpoint
echo "🤔 Asking AI..."
echo

RESPONSE=$(curl -s -X POST "$API/api/files/ask" \
  -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" \
  -d "{\"question\":\"$QUESTION\"}")

# 4. Display answer
echo "----------------------------------------"
echo "💬 AI Answer:"
echo "----------------------------------------"
echo "$RESPONSE" | jq -r '.answer'
echo "----------------------------------------"
echo

# Show related files if available
if echo "$RESPONSE" | jq -e '.related_files' > /dev/null 2>&1; then
    echo "📎 Related Files:"
    echo "$RESPONSE" | jq -r '.related_files[] | "  - \(.filename) (ID: \(.id))"'
    echo
fi

echo "=========================================="
