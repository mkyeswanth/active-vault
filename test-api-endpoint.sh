#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

echo "==============================="
echo "🔍 LAVIX API ENDPOINT TEST"
echo "==============================="
echo

# 1. Test root
echo "1️⃣ Testing root endpoint..."
curl -s "$API/" | jq . || echo "❌ Root failed"
echo

# 2. Login
echo "2️⃣ Testing login..."
LOGIN_RESPONSE=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}")

echo "Login Response:"
echo "$LOGIN_RESPONSE" | jq .

TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
  echo "❌ Login failed - cannot continue"
  exit 1
fi
echo "✅ Login successful"
echo

# 3. Test /files/list with detailed error info
echo "3️⃣ Testing /api/files/list..."
echo "Making request to: $API/api/files/list"
echo

FILES_RESPONSE=$(curl -s -w "\nHTTP_CODE:%{http_code}\n" \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/list")

HTTP_CODE=$(echo "$FILES_RESPONSE" | grep "HTTP_CODE" | cut -d: -f2)
BODY=$(echo "$FILES_RESPONSE" | grep -v "HTTP_CODE")

echo "HTTP Status: $HTTP_CODE"
echo "Response Body:"
echo "$BODY"
echo

if [[ "$HTTP_CODE" != "200" ]]; then
  echo "❌ /files/list returned error code $HTTP_CODE"
  echo
  echo "📋 Checking if it's a 404 (wrong route)..."
  
  # Try alternate paths
  echo "Trying /files/list (no /api prefix)..."
  curl -s -w "Status: %{http_code}\n" \
    -H "Authorization: Bearer $TOKEN" \
    "http://localhost:9999/files/list"
  echo
  
  exit 1
fi

# Try to parse as JSON
echo "$BODY" | jq . 2>&1 || {
  echo "❌ Response is not valid JSON"
  echo "Raw response:"
  echo "$BODY"
  exit 1
}

echo "✅ /files/list works!"
echo

# 4. If we have files, test download
FILE_ID=$(echo "$BODY" | jq -r '.files[0].id // empty')

if [[ -n "$FILE_ID" && "$FILE_ID" != "null" ]]; then
  echo "4️⃣ Testing download for file ID: $FILE_ID"
  
  curl -s -w "\nHTTP_CODE:%{http_code}\n" \
    -H "Authorization: Bearer $TOKEN" \
    "$API/api/files/download/$FILE_ID" \
    -o "test_download.tmp"
  
  if [[ -s "test_download.tmp" ]]; then
    echo "✅ Download successful ($(stat -c%s test_download.tmp 2>/dev/null || stat -f%z test_download.tmp) bytes)"
    rm -f test_download.tmp
  else
    echo "❌ Download failed or empty"
  fi
else
  echo "4️⃣ No files to test download"
fi

echo
echo "==============================="
echo "✅ API TEST COMPLETE"
echo "==============================="
