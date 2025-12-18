#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

echo "=========================================="
echo "🗑️  TESTING DELETE FUNCTIONALITY"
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

# 2. List files BEFORE delete
echo "2️⃣ Listing files before delete..."
FILES_BEFORE=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")
echo "$FILES_BEFORE" | jq '.files[] | {id, filename, size_bytes}'

FILE_COUNT_BEFORE=$(echo "$FILES_BEFORE" | jq '.total_files')
echo
echo "📊 Total files BEFORE: $FILE_COUNT_BEFORE"
echo

# 3. Pick file to delete (smallest one)
FILE_TO_DELETE=$(echo "$FILES_BEFORE" | jq -r '.files | sort_by(.size_bytes) | .[0].id')
FILE_NAME=$(echo "$FILES_BEFORE" | jq -r '.files | sort_by(.size_bytes) | .[0].filename')

echo "3️⃣ File selected for deletion:"
echo "   ID: $FILE_TO_DELETE"
echo "   Name: $FILE_NAME"
echo

# 4. Delete the file
echo "4️⃣ Deleting file..."
DELETE_RESPONSE=$(curl -s -X DELETE \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/$FILE_TO_DELETE")

echo "Response: $DELETE_RESPONSE" | jq .
echo

# 5. List files AFTER delete
echo "5️⃣ Listing files after delete..."
FILES_AFTER=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")
echo "$FILES_AFTER" | jq '.files[] | {id, filename, size_bytes}'

FILE_COUNT_AFTER=$(echo "$FILES_AFTER" | jq '.total_files')
echo
echo "📊 Total files AFTER: $FILE_COUNT_AFTER"
echo

# 6. Verify deletion
if [[ "$FILE_COUNT_AFTER" -lt "$FILE_COUNT_BEFORE" ]]; then
  echo "✅ File successfully deleted!"
  echo "   Before: $FILE_COUNT_BEFORE files"
  echo "   After: $FILE_COUNT_AFTER files"
else
  echo "❌ Delete may have failed"
  echo "   Before: $FILE_COUNT_BEFORE files"
  echo "   After: $FILE_COUNT_AFTER files"
fi
echo

# 7. Try to download deleted file (should fail)
echo "6️⃣ Testing download of deleted file (should fail)..."
DOWNLOAD_RESPONSE=$(curl -s -w "HTTP_CODE:%{http_code}" \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/download/$FILE_TO_DELETE")

HTTP_CODE=$(echo "$DOWNLOAD_RESPONSE" | grep "HTTP_CODE" | cut -d: -f2)
echo "   HTTP Status: $HTTP_CODE"

if [[ "$HTTP_CODE" == "404" ]]; then
  echo "   ✅ Correctly returns 404 for deleted file"
else
  echo "   ⚠️  Expected 404, got $HTTP_CODE"
fi
echo

# 8. Check database directly
echo "7️⃣ Checking database (if accessible)..."
echo "Run this command to verify soft delete:"
echo "docker exec -it lavix-db psql -U lavix -d vault -c \"SELECT id, original_filename, is_deleted, deleted_at FROM files WHERE id = $FILE_TO_DELETE;\""
echo

echo "=========================================="
echo "✅ DELETE TEST COMPLETE"
echo "=========================================="
