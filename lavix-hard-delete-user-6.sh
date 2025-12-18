#!/usr/bin/env bash
set -euo pipefail

USER_ID=6
BUCKET="vault-files"

echo "======================================="
echo "🔥 HARD DELETE ALL FILES FOR USER $USER_ID"
echo "======================================="
echo

# 1️⃣ Fetch all MinIO paths from DB
echo "1️⃣ Fetching files from DB..."

FILES=$(docker exec -i vault-postgres psql -U vault -d vault -t -A <<EOF
SELECT minio_path, minio_key_path
FROM files
WHERE user_id = $USER_ID;
EOF
)

if [[ -z "$FILES" ]]; then
  echo "⚠️ No files found for user $USER_ID"
  exit 0
fi

echo "Found files:"
echo "$FILES"
echo

# 2️⃣ Configure MinIO client
docker exec vault-minio mc alias set local http://localhost:9000 vaultadmin vaultadmin123 >/dev/null

# 3️⃣ Delete MinIO objects
echo "2️⃣ Deleting MinIO objects..."

while IFS='|' read -r ENC KEY; do
  echo "Deleting:"
  echo " - $ENC"
  echo " - $KEY"

  docker exec vault-minio mc rm "local/$BUCKET/$ENC" || true
  docker exec vault-minio mc rm "local/$BUCKET/$KEY" || true
done <<< "$FILES"

echo "✅ MinIO objects removed"
echo

# 4️⃣ HARD DELETE DB ROWS
echo "3️⃣ Deleting DB rows..."

docker exec -i vault-postgres psql -U vault -d vault <<EOF
DELETE FROM files WHERE user_id = $USER_ID;
EOF

echo "✅ DB rows deleted"
echo

# 5️⃣ VERIFY DB
echo "4️⃣ Verifying DB..."

COUNT=$(docker exec -i vault-postgres psql -U vault -d vault -t -A <<EOF
SELECT COUNT(*) FROM files WHERE user_id = $USER_ID;
EOF
)

if [[ "$COUNT" != "0" ]]; then
  echo "❌ DB still has files!"
  exit 1
else
  echo "✅ DB clean"
fi

echo

# 6️⃣ VERIFY MINIO PREFIX
echo "5️⃣ Verifying MinIO folder..."

docker exec vault-minio mc ls "local/$BUCKET/user_$USER_ID" || echo "✅ user_$USER_ID folder empty / removed"

echo
echo "======================================="
echo "✅ HARD DELETE USER $USER_ID COMPLETE"
echo "======================================="
