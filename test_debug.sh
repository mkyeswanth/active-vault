#!/bin/bash

API="http://localhost:9999"

echo "🔍 Step 1: Check SECRET_KEY in container"
docker exec -it vault-api python3 -c "from app.config import settings; print('SECRET_KEY:', settings.secret_key[:30])"

echo -e "\n🧹 Step 2: Register user alice3, password123"
curl -s -X POST $API/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"username":"lavix","email":"lavix@xyris.com","password":"1234567890"}' | jq

echo -e "\n🔑 Step 3: Login"
LOGIN_RESPONSE=$(curl -s -X POST $API/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"alice3","password":"password123"}')

echo "$LOGIN_RESPONSE" | jq

TOKEN=$(echo "$LOGIN_RESPONSE" | jq -r '.access_token')

if [ "$TOKEN" = "null" ]; then
    echo "❌ No token received"
    exit 1
fi

echo -e "\n✅ Token: ${TOKEN:0:50}..."

echo -e "\n🔍 Step 4: Decode token in container"
docker exec -it vault-api python3 -c "
from jose import jwt
token = '$TOKEN'
secret = 'lavix-vault-secret-key-change-in-production-2024'
try:
    payload = jwt.decode(token, secret, algorithms=['HS256'])
    print('✅ Token valid:', payload)
except Exception as e:
    print('❌ Token invalid:', e)
"

echo -e "\n👤 Step 5: Get profile"
curl -s -X GET $API/api/auth/me \
  -H "Authorization: Bearer $TOKEN" | jq

echo -e "\n✅ Done!"
