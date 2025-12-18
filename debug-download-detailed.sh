#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USERNAME="lavix"
PASSWORD="1234567890"

echo "=========================================="
echo "🔍 LAVIX VAULT DOWNLOAD - DETAILED DEBUG"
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
echo "✅ Token obtained"
echo

# 2. Get file list
echo "2️⃣ Fetching file list..."
FILES_JSON=$(curl -s -H "Authorization: Bearer $TOKEN" "$API/api/files/list")
echo "$FILES_JSON" | jq .
echo

# 3. Pick smallest file for testing
echo "3️⃣ Selecting test file..."
FILE_ID=$(echo "$FILES_JSON" | jq -r '.files | sort_by(.size_bytes) | .[0].id')
FILENAME=$(echo "$FILES_JSON" | jq -r '.files | sort_by(.size_bytes) | .[0].filename')
FILESIZE=$(echo "$FILES_JSON" | jq -r '.files | sort_by(.size_bytes) | .[0].size_bytes')
EXPECTED_SHA=$(echo "$FILES_JSON" | jq -r '.files | sort_by(.size_bytes) | .[0].sha256')

echo "📄 File ID      : $FILE_ID"
echo "📄 Filename     : $FILENAME"
echo "📄 Size         : $FILESIZE bytes"
echo "📄 Expected SHA : $EXPECTED_SHA"
echo

# 4. Clear old docker logs
echo "4️⃣ Clearing old Docker logs..."
docker-compose logs --tail=0 app > /dev/null 2>&1 || true
echo "✅ Logs cleared"
echo

# 5. Attempt download with verbose output
echo "5️⃣ Attempting download..."
echo "   URL: $API/api/files/download/$FILE_ID"
echo

DOWNLOAD_OUTPUT="downloaded_test_${FILE_ID}.bin"
CURL_VERBOSE="curl_verbose_${FILE_ID}.log"

curl -v \
  -H "Authorization: Bearer $TOKEN" \
  "$API/api/files/download/$FILE_ID" \
  -o "$DOWNLOAD_OUTPUT" \
  > "$CURL_VERBOSE" 2>&1

CURL_EXIT=$?
HTTP_CODE=$(grep "< HTTP" "$CURL_VERBOSE" | tail -1 | awk '{print $3}')

echo "📊 Curl exit code: $CURL_EXIT"
echo "📊 HTTP status   : $HTTP_CODE"
echo

# 6. Show curl details
echo "6️⃣ Curl verbose output:"
echo "----------------------------------------"
cat "$CURL_VERBOSE"
echo "----------------------------------------"
echo

# 7. Check downloaded file
echo "7️⃣ Downloaded file inspection:"
if [[ -f "$DOWNLOAD_OUTPUT" ]]; then
  ACTUAL_SIZE=$(stat -c%s "$DOWNLOAD_OUTPUT" 2>/dev/null || stat -f%z "$DOWNLOAD_OUTPUT" 2>/dev/null)
  echo "   File exists  : YES"
  echo "   Actual size  : $ACTUAL_SIZE bytes"
  echo "   First 200 bytes (hex):"
  xxd -l 200 "$DOWNLOAD_OUTPUT" 2>/dev/null || hexdump -C -n 200 "$DOWNLOAD_OUTPUT" 2>/dev/null || echo "   (hexdump not available)"
  echo
  echo "   First 500 chars (text, if applicable):"
  head -c 500 "$DOWNLOAD_OUTPUT" 2>/dev/null || echo "   (binary content)"
else
  echo "   File exists  : NO"
fi
echo

# 8. Get Docker container logs (CRITICAL DEBUG INFO)
echo "8️⃣ Docker container logs (last request):"
echo "=========================================="
docker-compose logs --tail=50 app 2>&1
echo "=========================================="
echo

# 9. Check if error response is JSON
echo "9️⃣ Checking if response is error JSON:"
if [[ -f "$DOWNLOAD_OUTPUT" ]]; then
  if jq . "$DOWNLOAD_OUTPUT" 2>/dev/null; then
    echo "⚠️  Response is JSON (error message)"
  else
    echo "✅ Response is binary (actual file)"
  fi
fi
echo

# 10. Manual SHA check if file looks valid
echo "🔟 SHA-256 verification:"
if [[ -f "$DOWNLOAD_OUTPUT" && $(stat -c%s "$DOWNLOAD_OUTPUT" 2>/dev/null || stat -f%z "$DOWNLOAD_OUTPUT" 2>/dev/null) -gt 100 ]]; then
  ACTUAL_SHA=$(sha256sum "$DOWNLOAD_OUTPUT" 2>/dev/null | awk '{print $1}' || shasum -a 256 "$DOWNLOAD_OUTPUT" 2>/dev/null | awk '{print $1}')
  echo "   Expected : $EXPECTED_SHA"
  echo "   Actual   : $ACTUAL_SHA"
  
  if [[ "$EXPECTED_SHA" == "$ACTUAL_SHA" ]]; then
    echo "   ✅ SHA-256 MATCH!"
  else
    echo "   ❌ SHA-256 MISMATCH"
  fi
else
  echo "   ⚠️  File too small or missing, skipping SHA check"
fi
echo

# 11. Check Docker container filesystem
echo "1️⃣1️⃣ Checking Docker container paths:"
echo "   Encryption script:"
docker exec vault-api ls -lh /app/enc/encryption.py 2>&1 || echo "   ❌ Not found"
echo "   Public key:"
docker exec vault-api ls -lh /app/enc/public_4096.pem 2>&1 || echo "   ❌ Not found"
echo "   Private key:"
docker exec vault-api ls -lh /app/enc/unlock/private_4096.pem 2>&1 || echo "   ❌ Not found"
echo "   Temp directory:"
docker exec vault-api ls -lhd /tmp 2>&1 || echo "   ❌ Not found"
echo

# 12. Test encryption script directly in container
echo "1️⃣2️⃣ Testing encryption script help:"
docker exec vault-api python3 /app/enc/encryption.py 2>&1 | head -20
echo

# 13. Check MinIO connectivity
echo "1️⃣3️⃣ Checking MinIO connectivity from container:"
docker exec vault-api curl -s http://minio:9000/minio/health/live 2>&1 || echo "   ❌ MinIO not reachable"
echo

# 14. Summary
echo "=========================================="
echo "📋 DEBUG SUMMARY"
echo "=========================================="
echo "HTTP Status    : $HTTP_CODE"
echo "File exists    : $([ -f "$DOWNLOAD_OUTPUT" ] && echo "YES" || echo "NO")"
echo "File size      : $([ -f "$DOWNLOAD_OUTPUT" ] && (stat -c%s "$DOWNLOAD_OUTPUT" 2>/dev/null || stat -f%z "$DOWNLOAD_OUTPUT" 2>/dev/null) || echo "N/A") bytes"
echo "Expected size  : $FILESIZE bytes"
echo

if [[ "$HTTP_CODE" == "500" ]]; then
  echo "⚠️  Server returned 500 error"
  echo "   Check the Docker logs above (section 8️⃣) for the Python traceback"
  echo "   Common issues:"
  echo "   - Missing private key"
  echo "   - Encryption script path wrong"
  echo "   - MinIO connection failed"
  echo "   - Temp directory not writable"
elif [[ "$HTTP_CODE" == "200" ]]; then
  echo "✅ HTTP 200 OK - Download succeeded!"
  if [[ "$EXPECTED_SHA" == "$ACTUAL_SHA" ]]; then
    echo "✅ SHA-256 verified!"
  fi
else
  echo "❓ Unexpected HTTP status: $HTTP_CODE"
fi

echo
echo "📁 Debug files created:"
echo "   - $DOWNLOAD_OUTPUT"
echo "   - $CURL_VERBOSE"
echo
echo "=========================================="
echo "🏁 DEBUG COMPLETE"
echo "=========================================="
