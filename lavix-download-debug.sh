#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

TOKEN_FILE=".lavix_token"
DEBUG_LOG="download_debug.log"

echo "=============================="
echo "🚀 LAVIX VAULT DOWNLOAD (DEBUG)"
echo "=============================="

echo
echo "1️⃣ Login"

TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USERNAME\",\"password\":\"$PASSWORD\"}" \
  | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
  echo "❌ Login failed"
  exit 1
fi

echo "$TOKEN" > "$TOKEN_FILE"
chmod 600 "$TOKEN_FILE"

echo "✅ Token saved to $TOKEN_FILE"

echo
echo "2️⃣ List files (RAW JSON)"

FILES_JSON=$(curl -s \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/list")

echo "$FILES_JSON" | tee files_raw.json | jq

echo
echo "3️⃣ Pick file to download"

FILE_ID=$(echo "$FILES_JSON" | jq -r '.files[0].id')
FILENAME=$(echo "$FILES_JSON" | jq -r '.files[0].filename')
EXPECTED_SHA=$(echo "$FILES_JSON" | jq -r '.files[0].sha256')

if [[ "$FILE_ID" == "null" ]]; then
  echo "❌ No files found"
  exit 1
fi

OUT_FILE="downloaded_${FILE_ID}_${FILENAME}"

echo "📄 File ID   : $FILE_ID"
echo "📄 Filename  : $FILENAME"
echo "📄 Output as : $OUT_FILE"

echo
echo "4️⃣ Downloading (with DEBUG headers)"

curl -v \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/download/$FILE_ID" \
  -o "$OUT_FILE" \
  2>&1 | tee "$DEBUG_LOG"

echo
echo "5️⃣ Verify download"

if [[ ! -s "$OUT_FILE" ]]; then
  echo "❌ Downloaded file is empty"
  exit 1
fi

echo "✅ File downloaded successfully"

echo
echo "6️⃣ SHA256 verification"

DOWNLOADED_SHA=$(sha256sum "$OUT_FILE" | awk '{print $1}')

echo "Expected : $EXPECTED_SHA"
echo "Actual   : $DOWNLOADED_SHA"

if [[ "$EXPECTED_SHA" != "$DOWNLOADED_SHA" ]]; then
  echo "❌ SHA256 MISMATCH"
  exit 1
fi

echo "✅ SHA256 MATCHED"

echo
echo "=============================="
echo "✅ DOWNLOAD & VERIFY COMPLETE"
echo "=============================="
