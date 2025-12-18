#!/usr/bin/env python3
"""Configuration management"""

from pydantic_settings import BaseSettings
from pathlib import Path
import os


class Settings(BaseSettings):
    """Application settings"""
    
    # App
    app_name: str = "Lavix Vault"
    app_version: str = "1.0.0"
    debug: bool = False
    secret_key: str = os.getenv("SECRET_KEY", "lavix-vault-secret-key-change-in-production-2024")
    
    # Database
    database_url: str = "postgresql://vault:vault_secure_pass_2024@vault-postgres:5432/vault"
    db_host: str = "vault-postgres"
    db_port: int = 5432
    db_name: str = "vault"
    db_user: str = "vault"
    db_pass: str = "vault_secure_pass_2024"
    
    # MinIO
    minio_endpoint: str = "vault-minio:9000"
    minio_access_key: str = "vaultadmin"
    minio_secret_key: str = "vaultadmin123"
    minio_bucket: str = "vault-files"
    minio_secure: bool = False
    
    # Chroma
    chroma_host: str = "vault-chroma"
    chroma_port: int = 8000
    
    # Ollama
    ollama_base_url: str = "http://vault-ollama:11434"
    ollama_model: str = "llama3.2:3b"
    
    # Redis
    redis_url: str = "redis://vault-redis:6379/0"
    
    # Embedding
    embedding_model: str = "sentence-transformers/all-MiniLM-L6-v2"
    
    # Processing
    chunk_size: int = 1000
    chunk_overlap: int = 200
    max_chunks_for_context: int = 5
    max_file_size: int = 1073741824
    
    # Paths
    temp_dir: Path = Path("/app/temp")
    encryption_script: Path = Path("/app/enc/encryption.py")
    unlock_script: Path = Path("/app/enc/unlock/unlock.sh")
    private_key: Path = Path("/app/enc/unlock/private_4096.pem")
    public_key: Path = Path("/app/enc/public_4096.pem")

    #temp_dir: Path = Path("./temp")
    #encryption_script: Path = Path("./enc/encryption.py")
    #unlock_script: Path = Path("./enc/unlock/unlock.sh")
    #private_key: Path = Path("./enc/unlock/private_4096.pem")
    #public_key: Path = Path("./enc/public_4096.pem")
    
    # Security
    algorithm: str = "HS256"
    access_token_expire_minutes: int = 30
    
    class Config:
        env_file = ".env"
        case_sensitive = False
        extra = "allow"


settings = Settings()
settings.temp_dir.mkdir(exist_ok=True, parents=True)

# Debug print
print(f"🔑 Loaded SECRET_KEY: {settings.secret_key[:20]}...")
