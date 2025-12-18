#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"

echo "=========================================="
echo "🧪 TESTING AI INTEGRATION"
echo "=========================================="
echo

# 1️⃣ Test Ollama directly
echo "1️⃣ Testing Ollama API..."
OLLAMA_TEST=$(curl -s http://localhost:11434/api/generate -d '{
  "model": "llama3.2:3b",
  "prompt": "Generate 3 tags for a file named invoice_2024_q4.pdf. Return only JSON array.",
  "stream": false
}')

echo "RAW Ollama response:"
echo "$OLLAMA_TEST"
echo

if echo "$OLLAMA_TEST" | jq -e '.response' > /dev/null 2>&1; then
    echo "✅ Ollama is working!"
else
    echo "❌ Ollama test failed"
    exit 1
fi
echo

# 2️⃣ Test Python AI service INSIDE API CONTAINER
echo "2️⃣ Testing Python AI service (vault-api)..."

docker exec vault-api python3 - <<'EOF'
import asyncio
import sys

sys.path.append("/app")

async def main():
    try:
        from app.services.ai import generate_tags, check_ollama_health

        health = await check_ollama_health()
        print("Ollama health:", health)

        if not health:
            return False

        tags = await generate_tags(
            "invoice_2024_q4.pdf",
            "Invoice for Q4 2024 consulting services"
        )
        print("Generated tags:", tags)
        return True

    except Exception as e:
        import traceback
        traceback.print_exc()
        return False

ok = asyncio.run(main())
exit(0 if ok else 1)
EOF

echo "✅ Python AI service works!"
echo

# 3️⃣ Upload file (NO AI EXPECTED YET)
echo "3️⃣ Uploading file (encryption + storage test)..."

TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d '{"username":"lavix","password":"1234567890"}' | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
    echo "❌ Login failed"
    exit 1
fi

TEST_FILE="ai_test_file.txt"
echo "This is an invoice for Q4 2024 consulting services" > "$TEST_FILE"

UPLOAD_RESPONSE=$(curl -s -X POST "$API/api/files/upload" \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@$TEST_FILE")

echo "RAW upload response:"
echo "$UPLOAD_RESPONSE"
echo

echo "$UPLOAD_RESPONSE" | jq .

FILE_ID=$(echo "$UPLOAD_RESPONSE" | jq -r '.file_id')

if [[ "$FILE_ID" == "null" ]]; then
    echo "❌ Upload failed"
    exit 1
fi

echo "✅ File uploaded with ID: $FILE_ID"
echo

# 4️⃣ List files (RAW + JSON)
echo "4️⃣ Listing files (debug)..."
LIST_RAW=$(curl -s "$API/api/files/list" \
  -H "Authorization: Bearer $TOKEN")

echo "RAW list response:"
echo "$LIST_RAW"
echo

echo "$LIST_RAW" | jq .

rm -f "$TEST_FILE"

echo
echo "=========================================="
echo "✅ AI TESTING COMPLETE"
echo "=========================================="
echo
