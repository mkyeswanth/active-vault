#!/usr/bin/env bash
set -euo pipefail

API="http://localhost:9999"
USER="lavix"
PASS="1234567890"
TEST_FILE="hard_delete_test.txt"

echo "=============================="
echo "🔥 LAVIX HARD DELETE TEST"
echo "=============================="
echo

# 1️⃣ Login
echo "1️⃣ Login"
TOKEN=$(curl -s -X POST "$API/api/auth/login" \
  -H "Content-Type: application/json" \
  -d "{\"username\":\"$USER\",\"password\":\"$PASS\"}" \
  | jq -r '.access_token')

if [[ -z "$TOKEN" || "$TOKEN" == "null" ]]; then
  echo "❌ Login failed"
  exit 1
fi
echo "✅ Token acquired"
echo

# 2️⃣ Upload file
echo "2️⃣ Upload file"
echo "THIS FILE WILL BE HARD DELETED" > "$TEST_FILE"

UPLOAD=$(curl -s -X POST "$API/api/files/upload" \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@$TEST_FILE")

echo "$UPLOAD" | jq
FILE_ID=$(echo "$UPLOAD" | jq -r '.file_id')

if [[ "$FILE_ID" == "null" ]]; then
  echo "❌ Upload failed"
  exit 1
fi

echo "✅ Uploaded file_id=$FILE_ID"
echo

# 3️⃣ Fetch MinIO paths from DB
echo "3️⃣ Fetch MinIO paths from DB"

DB_ROW=$(docker exec -i vault-postgres psql -U vault -d vault -t -A <<EOF
SELECT minio_path, minio_key_path
FROM files
WHERE id = $FILE_ID;
EOF
)

ENC_PATH=$(echo "$DB_ROW" | cut -d'|' -f1)
KEY_PATH=$(echo "$DB_ROW" | cut -d'|' -f2)

echo "Encrypted object: $ENC_PATH"
echo "Key object:       $KEY_PATH"
echo

# 4️⃣ HARD DELETE FROM MINIO
echo "4️⃣ Hard delete objects from MinIO"

docker exec vault-minio mc alias set local http://localhost:9000 vaultadmin vaultadmin123 >/dev/null

docker exec vault-minio mc rm "local/vault-files/$ENC_PATH"
docker exec vault-minio mc rm "local/vault-files/$KEY_PATH"

echo "✅ Objects deleted from MinIO"
echo

# 5️⃣ HARD DELETE FROM DB
echo "5️⃣ Hard delete DB row"

docker exec -i vault-postgres psql -U vault -d vault <<EOF
DELETE FROM files WHERE id = $FILE_ID;
EOF

echo "✅ DB row deleted"
echo

# 6️⃣ VERIFY MINIO
echo "6️⃣ Verify MinIO deletion"

if docker exec vault-minio mc stat "local/vault-files/$ENC_PATH" >/dev/null 2>&1; then
  echo "❌ Encrypted object STILL EXISTS"
  exit 1
else
  echo "✅ Encrypted object removed"
fi

if docker exec vault-minio mc stat "local/vault-files/$KEY_PATH" >/dev/null 2>&1; then
  echo "❌ Key object STILL EXISTS"
  exit 1
else
  echo "✅ Key object removed"
fi

echo

# 7️⃣ VERIFY DB
echo "7️⃣ Verify DB deletion"

COUNT=$(docker exec -i vault-postgres psql -U vault -d vault -t -A <<EOF
SELECT COUNT(*) FROM files WHERE id = $FILE_ID;
EOF
)

if [[ "$COUNT" != "0" ]]; then
  echo "❌ DB row still exists"
  exit 1
else
  echo "✅ DB row fully removed"
fi

rm -f "$TEST_FILE"

echo
echo "=============================="
echo "✅ HARD DELETE TEST PASSED"
echo "=============================="
