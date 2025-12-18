#!/usr/bin/env bash
set -e

API="http://localhost:9999"

echo "=============================="
echo "🚀 LAVIX VAULT FINAL TEST"
echo "=============================="


echo
echo "1️⃣ Health check"
curl -s $API/health | jq

echo
echo "2️⃣ Register user"
curl -s -X POST $API/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"username":"finaluser","email":"final@test.com","password":"password123"}' | jq || true

echo
echo "3️⃣ Login"
TOKEN=$(curl -s -X POST $API/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"finaluser","password":"password123"}' | jq -r '.access_token')

if [ -z "$TOKEN" ] || [ "$TOKEN" = "null" ]; then
  echo "❌ Login failed"
  exit 1
fi

echo "✅ Token acquired"

echo
echo "4️⃣ Auth verification"
curl -s $API/api/auth/me \
  -H "Authorization: Bearer $TOKEN" | jq

echo
echo "5️⃣ Upload encrypted file"
echo "THIS IS THE FINAL ENCRYPTED FILE" > final_test.txt

UPLOAD=$(curl -s -X POST $API/api/files/upload \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@final_test.txt")

echo "$UPLOAD" | jq

echo
echo "6️⃣ List files"
curl -s $API/api/files/list \
  -H "Authorization: Bearer $TOKEN" | jq

echo
echo "7️⃣ Verify DB row"
docker exec -it vault-postgres psql -U vault -d vault -c \
"SELECT id, original_filename, encrypted_filename, minio_path FROM files;"

echo
echo "8️⃣ Verify MinIO objects"
docker exec -it vault-minio mc alias set local http://localhost:9000 vaultadmin vaultadmin123 || true
docker exec -it vault-minio mc ls local/vault-files || true

echo
echo "9️⃣ API logs (last 30 lines)"
docker compose logs vault-api --tail=30

echo
echo "=============================="
echo "✅ FINAL TEST COMPLETED"
echo "=============================="
