#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

echo "=========================================="
echo "🎬 DOWNLOADING: Nee-Jathaga-Shruti-Haasan.mp4"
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

# 2. Get file list and find MP4
echo "2️⃣ Finding MP4 file..."
FILES_JSON=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")

FILE_ID=$(echo "$FILES_JSON" | jq -r '.files[] | select(.filename == "Nee-Jathaga-Shruti-Haasan.mp4") | .id')
FILESIZE=$(echo "$FILES_JSON" | jq -r '.files[] | select(.filename == "Nee-Jathaga-Shruti-Haasan.mp4") | .size_bytes')
EXPECTED_SHA=$(echo "$FILES_JSON" | jq -r '.files[] | select(.filename == "Nee-Jathaga-Shruti-Haasan.mp4") | .sha256')

if [[ -z "$FILE_ID" || "$FILE_ID" == "null" ]]; then
  echo "❌ MP4 file not found"
  exit 1
fi

echo "✅ Found file"
echo "   ID   : $FILE_ID"
echo "   Size : $FILESIZE bytes (~$(echo "scale=2; $FILESIZE/1024/1024" | bc) MB)"
echo "   SHA  : $EXPECTED_SHA"
echo

# 3. Download
OUTPUT_FILE="Nee-Jathaga-Shruti-Haasan.mp4"

echo "3️⃣ Downloading and decrypting..."
echo "   This may take a while for large files..."
echo

curl -# \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/download/$FILE_ID" \
  -o "$OUTPUT_FILE"

CURL_EXIT=$?
echo

if [[ $CURL_EXIT -ne 0 ]]; then
  echo "❌ Download failed with curl error $CURL_EXIT"
  exit 1
fi

# 4. Check if downloaded file is error JSON
if jq . "$OUTPUT_FILE" 2>/dev/null; then
  echo "❌ Download failed - server returned error:"
  cat "$OUTPUT_FILE"
  exit 1
fi

# 5. Verify size
ACTUAL_SIZE=$(stat -c%s "$OUTPUT_FILE" 2>/dev/null || stat -f%z "$OUTPUT_FILE")

echo "4️⃣ File downloaded"
echo "   Expected size : $FILESIZE bytes"
echo "   Actual size   : $ACTUAL_SIZE bytes"

if [[ "$ACTUAL_SIZE" -lt 1000000 ]]; then
  echo "⚠️  Warning: File seems too small (< 1MB)"
fi

echo

# 6. SHA verification
echo "5️⃣ Verifying SHA-256..."
ACTUAL_SHA=$(sha256sum "$OUTPUT_FILE" 2>/dev/null | awk '{print $1}' || shasum -a 256 "$OUTPUT_FILE" | awk '{print $1}')

echo "   Expected : $EXPECTED_SHA"
echo "   Actual   : $ACTUAL_SHA"

if [[ "$EXPECTED_SHA" == "$ACTUAL_SHA" ]]; then
  echo "   ✅ SHA-256 VERIFIED!"
else
  echo "   ❌ SHA-256 MISMATCH"
  exit 1
fi

echo
echo "=========================================="
echo "✅ SUCCESS!"
echo "=========================================="
echo "File saved as: $OUTPUT_FILE"
echo "Size: $(echo "scale=2; $ACTUAL_SIZE/1024/1024" | bc) MB"
echo
echo "You can play it with:"
echo "  mpv $OUTPUT_FILE"
echo "  vlc $OUTPUT_FILE"
echo "=========================================="
