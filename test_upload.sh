#!/bin/bash

API="http://localhost:9999"

echo "🧹 Creating fresh user..."

# Register NEW user with unique name
curl -s -X POST $API/api/auth/register \
  -H "Content-Type: application/json" \
  -d '{"username":"testuser1","email":"test1@example.com","password":"password123"}' | jq

echo -e "\n🔑 Logging in..."

# Login with NEW user
RESPONSE=$(curl -s -X POST $API/api/auth/login \
  -H "Content-Type: application/json" \
  -d '{"username":"testuser1","password":"password123"}')

echo "$RESPONSE" | jq

# Extract token
TOKEN=$(echo "$RESPONSE" | jq -r '.access_token')

if [ "$TOKEN" = "null" ] || [ -z "$TOKEN" ]; then
    echo "❌ Failed to get token"
    exit 1
fi

echo -e "\n✅ Token received: ${TOKEN:0:50}..."

echo -e "\n👤 Getting profile..."
curl -s -X GET $API/api/auth/me \
  -H "Authorization: Bearer $TOKEN" | jq



echo -e "\n📤 Uploading file..."
UPLOAD_RESPONSE=$(curl -s -X POST $API/api/files/upload \
  -H "Authorization: Bearer $TOKEN" \
  -F "file=@Nee-Jathaga-Shruti-Haasan.mp4")

echo "$UPLOAD_RESPONSE" | jq

echo -e "\n📂 Listing files..."
curl -s -X GET $API/api/files/list \
  -H "Authorization: Bearer $TOKEN" | jq

echo -e "\n✅ Test complete!"
