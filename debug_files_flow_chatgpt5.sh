#!/bin/bash
set -e

API="http://localhost:9999"

echo "=============================="
echo "🔍 FILE UPLOAD FULL DEBUG FLOW"
echo "=============================="

echo
echo "1️⃣ Register user (or reuse if exists)"
curl -s -X POST $API/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"username":"debugger","email":"debugger@test.com","password":"password123"}' | jq || true

echo
echo "2️⃣ Login"
LOGIN=$(curl -s -X POST $API/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"debugger","password":"password123"}')

echo "$LOGIN" | jq
TOKEN=$(echo "$LOGIN" | jq -r '.access_token')

if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
  echo "❌ Login failed"
  exit 1
fi

echo
echo "✅ Token OK"

echo
echo "3️⃣ Get profile (auth check)"
curl -s -X GET $API/api/auth/me \
  -H "Authorization: Bearer $TOKEN" | jq

echo
echo "4️⃣ Prepare test file"
echo "DEBUG FILE CONTENT $(date)" > /tmp/debug_upload.txt
ls -lh /tmp/debug_upload.txt

echo
echo "5️⃣ Upload file"
curl -s -X POST $API/api/files/upload \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@/tmp/debug_upload.txt" | jq

echo
echo "6️⃣ List files"
curl -s -X GET $API/api/files/list \
  -H "Authorization: Bearer $TOKEN" | jq

echo
echo "7️⃣ Check DB rows (CORRECT COLUMNS)"
docker exec -i vault-postgres psql -U vault -d vault <<'SQL'
SELECT
  id,
  user_id,
  original_filename,
  file_size_bytes,
  uploaded_at,
  is_deleted
FROM files
ORDER BY uploaded_at DESC;
SQL

echo
echo "8️⃣ Storage check"
echo "ℹ️ Files are NOT stored locally yet."
echo "ℹ️ MinIO upload/encryption comes next step."

echo
echo "=============================="
echo "✅ DEBUG COMPLETE"
echo "=============================="
