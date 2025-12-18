#!/usr/bin/env python3
"""
Lavix Vault - AI Service Test
"""

import sys
from app.config import settings

def test_config():
    """Test configuration"""
    print("🔧 Configuration Test")
    print(f"   App Name: {settings.app_name}")
    print(f"   Debug: {settings.debug}")
    print(f"   Database: {settings.db_host}:{settings.db_port}")
    print(f"   MinIO: {settings.minio_endpoint}")
    print(f"   Chroma: {settings.chroma_host}:{settings.chroma_port}")
    print(f"   Ollama: {settings.ollama_base_url}")
    print(f"   Model: {settings.ollama_model}")
    print("✅ Config loaded successfully!\n")

def test_database():
    """Test database connection"""
    import psycopg
    print("🗄️  Database Test")
    try:
        conn = psycopg.connect(
            host=settings.db_host,
            port=settings.db_port,
            dbname=settings.db_name,
            user=settings.db_user,
            password=settings.db_pass
        )
        cur = conn.cursor()
        cur.execute("SELECT COUNT(*) FROM users;")
        count = cur.fetchone()[0]
        print(f"   Users in database: {count}")
        cur.close()
        conn.close()
        print("✅ Database connection works!\n")
    except Exception as e:
        print(f"❌ Database error: {e}\n")

def test_minio():
    """Test MinIO connection"""
    from minio import Minio
    print("💾 MinIO Test")
    try:
        client = Minio(
            settings.minio_endpoint,
            access_key=settings.minio_access_key,
            secret_key=settings.minio_secret_key,
            secure=settings.minio_secure
        )
        # List buckets
        buckets = client.list_buckets()
        print(f"   Buckets: {[b.name for b in buckets]}")
        
        # Try to create vault-files bucket if not exists
        if not any(b.name == settings.minio_bucket for b in buckets):
            client.make_bucket(settings.minio_bucket)
            print(f"   Created bucket: {settings.minio_bucket}")
        
        print("✅ MinIO connection works!\n")
    except Exception as e:
        print(f"❌ MinIO error: {e}\n")

def test_chroma():
    """Test Chroma connection"""
    import chromadb
    print("🔍 Chroma Test")
    try:
        client = chromadb.HttpClient(
            host=settings.chroma_host,
            port=settings.chroma_port
        )
        # Get heartbeat
        heartbeat = client.heartbeat()
        print(f"   Heartbeat: {heartbeat}")
        
        # List collections
        collections = client.list_collections()
        print(f"   Collections: {[c.name for c in collections]}")
        
        print("✅ Chroma connection works!\n")
    except Exception as e:
        print(f"❌ Chroma error: {e}\n")

def test_ollama():
    """Test Ollama connection"""
    import requests
    print("🤖 Ollama Test")
    try:
        # Check if Ollama is running
        response = requests.get(f"{settings.ollama_base_url}/api/tags")
        if response.status_code == 200:
            models = response.json()
            model_names = [m['name'] for m in models.get('models', [])]
            print(f"   Available models: {model_names}")
            
            if settings.ollama_model in model_names:
                print(f"   ✅ Required model '{settings.ollama_model}' is available")
            else:
                print(f"   ⚠️  Model '{settings.ollama_model}' not found!")
                print(f"   Run: docker exec -it vault-ollama ollama pull {settings.ollama_model}")
            
            print("✅ Ollama connection works!\n")
        else:
            print(f"❌ Ollama returned status code: {response.status_code}\n")
    except Exception as e:
        print(f"❌ Ollama error: {e}\n")

def test_ai_generation():
    """Test AI text generation with Ollama"""
    import requests
    print("🧠 AI Generation Test")
    try:
        # Check if model exists first
        response = requests.get(f"{settings.ollama_base_url}/api/tags")
        models = response.json()
        model_names = [m['name'] for m in models.get('models', [])]
        
        if settings.ollama_model not in model_names:
            print(f"   ⚠️  Model '{settings.ollama_model}' not available")
            print(f"   Skipping generation test")
            print(f"   Run: docker exec -it vault-ollama ollama pull {settings.ollama_model}\n")
            return
        
        print(f"   Generating with model: {settings.ollama_model}")
        
        response = requests.post(
            f"{settings.ollama_base_url}/api/generate",
            json={
                "model": settings.ollama_model,
                "prompt": "Say 'Hello from Lavix Vault!' in exactly 5 words.",
                "stream": False
            },
            timeout=30
        )
        
        if response.status_code == 200:
            result = response.json()
            answer = result.get('response', 'No response')
            print(f"   AI Response: {answer.strip()}")
            print("✅ AI generation works!\n")
        else:
            print(f"❌ Generation failed with status: {response.status_code}\n")
            
    except requests.exceptions.Timeout:
        print(f"❌ AI generation timed out (model might still be loading)\n")
    except Exception as e:
        print(f"❌ AI generation error: {e}\n")

def test_redis():
    """Test Redis connection"""
    import redis
    print("📮 Redis Test")
    try:
        # Parse Redis URL
        r = redis.from_url(settings.redis_url)
        
        # Test ping
        r.ping()
        print("   Redis PING: PONG")
        
        # Test set/get
        r.set('test_key', 'test_value')
        value = r.get('test_key')
        print(f"   Test key value: {value.decode()}")
        
        # Clean up
        r.delete('test_key')
        
        print("✅ Redis connection works!\n")
    except Exception as e:
        print(f"❌ Redis error: {e}\n")

def main():
    print("\n" + "="*60)
    print("🚀 Lavix Vault - System Test (Ollama Edition)")
    print("="*60 + "\n")
    
    test_config()
    test_database()
    test_redis()
    test_minio()
    test_chroma()
    test_ollama()
    test_ai_generation()
    
    print("="*60)
    print("🎉 Testing Complete!")
    print("="*60 + "\n")
    
    print("Next steps:")
    print("1. If model not found, pull it:")
    print(f"   docker exec -it vault-ollama ollama pull {settings.ollama_model}")
    print("\n2. Create test data in database")
    print("\n3. Build the FastAPI endpoints")
    print("")

if __name__ == "__main__":
    main()
