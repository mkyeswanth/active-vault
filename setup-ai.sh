#!/usr/bin/env bash
set -e

echo "=============================="
echo "🤖 LAVIX VAULT – AI SETUP"
echo "=============================="
echo

# 6️⃣ Test Ollama
echo "6️⃣ Testing Ollama..."
TEST_RESPONSE=$(curl -s http://localhost:11434/api/generate -d '{
  "model": "llama3.2:3b",
  "prompt": "Say hello in one word",
  "stream": false
}')

if echo "$TEST_RESPONSE" | jq -e '.response' > /dev/null 2>&1; then
    echo "✅ Ollama test successful!"
    echo "   Response: $(echo "$TEST_RESPONSE" | jq -r '.response')"
else
    echo "⚠️  Ollama test had issues"
    echo "$TEST_RESPONSE"
fi
echo

# 7️⃣ Update database schema (AI columns)
echo "7️⃣ Updating database with AI columns..."
docker exec -i vault-postgres psql -U vault -d vault <<'EOF'
ALTER TABLE files ADD COLUMN IF NOT EXISTS ai_tags TEXT[];
ALTER TABLE files ADD COLUMN IF NOT EXISTS ai_summary TEXT;
ALTER TABLE files ADD COLUMN IF NOT EXISTS ai_category VARCHAR(50);
ALTER TABLE files ADD COLUMN IF NOT EXISTS ai_analyzed_at TIMESTAMP;

CREATE INDEX IF NOT EXISTS idx_files_ai_tags ON files USING GIN(ai_tags);
CREATE INDEX IF NOT EXISTS idx_files_ai_category ON files(ai_category);

SELECT 'AI columns added successfully' AS status;
EOF
echo "✅ Database schema updated"
echo

# 8️⃣ Ensure httpx dependency
echo "8️⃣ Checking Python dependencies..."
if ! grep -q "^httpx==" requirements.txt 2>/dev/null; then
    echo "httpx==0.27.0" >> requirements.txt
    echo "✅ Added httpx to requirements.txt"
else
    echo "✅ httpx already present"
fi
echo

# 9️⃣ Restart API
echo "9️⃣ Restarting API..."
docker compose restart vault-api
sleep 5
echo "✅ API restarted"
echo

# 🔟 Health checks
echo "🔟 Final health check:"
echo

echo "   PostgreSQL:"
docker exec vault-postgres pg_isready -U vault && echo "   ✅ PostgreSQL" || echo "   ❌ PostgreSQL"

echo "   MinIO:"
curl -s http://localhost:9000/minio/health/live > /dev/null && echo "   ✅ MinIO" || echo "   ❌ MinIO"

echo "   Ollama:"
curl -s http://localhost:11434/api/tags > /dev/null && echo "   ✅ Ollama" || echo "   ❌ Ollama"

echo "   API:"
curl -s http://localhost:9999/health > /dev/null && echo "   ✅ FastAPI" || echo "   ❌ FastAPI"

echo
echo "=========================================="
echo "✅ AI SETUP COMPLETE!"
echo "=========================================="
echo
echo "Next steps:"
echo "1️⃣ Add AI service (ai.py)"
echo "2️⃣ Hook AI analysis after upload"
echo "3️⃣ Test AI tagging on files"
echo
