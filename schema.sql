-- ============================================
-- Lavix Vault - Database Schema
-- ============================================

-- Enable UUID extension
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================
-- USERS TABLE
-- ============================================
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    uuid UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,
    username VARCHAR(100) UNIQUE NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    last_login TIMESTAMP,
    is_active BOOLEAN DEFAULT TRUE,
    storage_quota_bytes BIGINT DEFAULT 10737418240, -- 10GB default
    storage_used_bytes BIGINT DEFAULT 0
);

-- Index for faster lookups
CREATE INDEX idx_users_username ON users(username);
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_uuid ON users(uuid);

-- ============================================
-- FILES TABLE (Main file metadata)
-- ============================================
CREATE TABLE files (
    id SERIAL PRIMARY KEY,
    uuid UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    
    -- Original file info
    original_filename TEXT NOT NULL,
    display_name TEXT NOT NULL,
    mime_type VARCHAR(255),
    file_size_bytes BIGINT NOT NULL,
    
    -- Encrypted file info
    encrypted_filename TEXT NOT NULL,
    rsa_key_filename TEXT NOT NULL,
    sha256_hash CHAR(64) NOT NULL,
    
    -- Storage location
    minio_bucket VARCHAR(255) NOT NULL DEFAULT 'vault-files',
    minio_path TEXT NOT NULL,
    minio_key_path TEXT NOT NULL,
    
    -- Encryption metadata
    encryption_algorithm VARCHAR(50) DEFAULT 'AES-256-GCM',
    chunk_size INTEGER DEFAULT 67108864, -- 64MB
    total_chunks INTEGER,
    
    -- Timestamps
    uploaded_at TIMESTAMP DEFAULT NOW(),
    last_accessed TIMESTAMP,
    
    -- Flags
    is_deleted BOOLEAN DEFAULT FALSE,
    deleted_at TIMESTAMP
);

-- Indexes
CREATE INDEX idx_files_user_id ON files(user_id);
CREATE INDEX idx_files_uuid ON files(uuid);
CREATE INDEX idx_files_original_filename ON files(original_filename);
CREATE INDEX idx_files_uploaded_at ON files(uploaded_at DESC);
CREATE INDEX idx_files_is_deleted ON files(is_deleted) WHERE is_deleted = FALSE;

-- ============================================
-- FILE PROCESSING TABLE (AI processing status)
-- ============================================
CREATE TABLE file_processing (
    id SERIAL PRIMARY KEY,
    file_id INTEGER REFERENCES files(id) ON DELETE CASCADE,
    
    -- Processing status
    status VARCHAR(50) DEFAULT 'pending', -- pending, processing, completed, failed
    
    -- Text extraction
    text_extracted BOOLEAN DEFAULT FALSE,
    text_extraction_error TEXT,
    extracted_text_length INTEGER,
    
    -- Embeddings
    embeddings_generated BOOLEAN DEFAULT FALSE,
    embedding_model VARCHAR(100),
    total_chunks_embedded INTEGER,
    
    -- Timestamps
    started_at TIMESTAMP,
    completed_at TIMESTAMP,
    failed_at TIMESTAMP,
    
    -- Error tracking
    error_message TEXT,
    retry_count INTEGER DEFAULT 0
);

CREATE INDEX idx_file_processing_file_id ON file_processing(file_id);
CREATE INDEX idx_file_processing_status ON file_processing(status);

-- ============================================
-- VECTOR EMBEDDINGS METADATA
-- (Actual embeddings stored in Chroma)
-- ============================================
CREATE TABLE embeddings (
    id SERIAL PRIMARY KEY,
    file_id INTEGER REFERENCES files(id) ON DELETE CASCADE,
    chunk_index INTEGER NOT NULL,
    chunk_text TEXT,
    chunk_length INTEGER,
    chroma_id VARCHAR(255) UNIQUE NOT NULL,
    created_at TIMESTAMP DEFAULT NOW(),
    
    UNIQUE(file_id, chunk_index)
);

CREATE INDEX idx_embeddings_file_id ON embeddings(file_id);
CREATE INDEX idx_embeddings_chroma_id ON embeddings(chroma_id);

-- ============================================
-- QUERIES TABLE (Chat history with AI)
-- ============================================
CREATE TABLE queries (
    id SERIAL PRIMARY KEY,
    uuid UUID DEFAULT uuid_generate_v4() UNIQUE NOT NULL,
    user_id INTEGER REFERENCES users(id) ON DELETE CASCADE,
    file_id INTEGER REFERENCES files(id) ON DELETE SET NULL,
    
    -- Query details
    question TEXT NOT NULL,
    answer TEXT,
    
    -- Context used
    chunks_used INTEGER,
    model_used VARCHAR(100),
    
    -- Performance metrics
    response_time_ms INTEGER,
    tokens_used INTEGER,
    
    -- Timestamps
    asked_at TIMESTAMP DEFAULT NOW(),
    answered_at TIMESTAMP
);

CREATE INDEX idx_queries_user_id ON queries(user_id);
CREATE INDEX idx_queries_file_id ON queries(file_id);
CREATE INDEX idx_queries_asked_at ON queries(asked_at DESC);

-- ============================================
-- AUDIT LOGS (Security tracking)
-- ============================================
CREATE TABLE audit_logs (
    id SERIAL PRIMARY KEY,
    user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    file_id INTEGER REFERENCES files(id) ON DELETE SET NULL,
    
    -- Event details
    action VARCHAR(100) NOT NULL, -- upload, download, delete, query, decrypt
    ip_address INET,
    user_agent TEXT,
    
    -- Additional context
    metadata JSONB,
    
    -- Success/failure
    success BOOLEAN DEFAULT TRUE,
    error_message TEXT,
    
    -- Timestamp
    created_at TIMESTAMP DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_user_id ON audit_logs(user_id);
CREATE INDEX idx_audit_logs_file_id ON audit_logs(file_id);
CREATE INDEX idx_audit_logs_action ON audit_logs(action);
CREATE INDEX idx_audit_logs_created_at ON audit_logs(created_at DESC);

-- ============================================
-- FILE SHARES (Optional: for sharing files)
-- ============================================
CREATE TABLE file_shares (
    id SERIAL PRIMARY KEY,
    file_id INTEGER REFERENCES files(id) ON DELETE CASCADE,
    shared_by INTEGER REFERENCES users(id) ON DELETE CASCADE,
    shared_with INTEGER REFERENCES users(id) ON DELETE CASCADE,
    
    -- Permissions
    can_view BOOLEAN DEFAULT TRUE,
    can_download BOOLEAN DEFAULT FALSE,
    can_query BOOLEAN DEFAULT TRUE,
    
    -- Expiry
    expires_at TIMESTAMP,
    
    -- Timestamps
    created_at TIMESTAMP DEFAULT NOW(),
    revoked_at TIMESTAMP
);

CREATE INDEX idx_file_shares_file_id ON file_shares(file_id);
CREATE INDEX idx_file_shares_shared_with ON file_shares(shared_with);

-- ============================================
-- VIEWS (Helpful queries)
-- ============================================

-- Active files per user
CREATE VIEW user_files_summary AS
SELECT 
    u.id as user_id,
    u.username,
    COUNT(f.id) as total_files,
    SUM(f.file_size_bytes) as total_storage_used,
    u.storage_quota_bytes,
    u.storage_quota_bytes - COALESCE(SUM(f.file_size_bytes), 0) as storage_remaining
FROM users u
LEFT JOIN files f ON u.id = f.user_id AND f.is_deleted = FALSE
GROUP BY u.id, u.username, u.storage_quota_bytes;

-- File processing status
CREATE VIEW file_processing_status AS
SELECT 
    f.id as file_id,
    f.original_filename,
    f.user_id,
    fp.status,
    fp.embeddings_generated,
    fp.started_at,
    fp.completed_at,
    EXTRACT(EPOCH FROM (fp.completed_at - fp.started_at)) as processing_time_seconds
FROM files f
LEFT JOIN file_processing fp ON f.id = fp.file_id
WHERE f.is_deleted = FALSE;

-- ============================================
-- FUNCTIONS
-- ============================================

-- Update storage used trigger
CREATE OR REPLACE FUNCTION update_user_storage()
RETURNS TRIGGER AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        UPDATE users 
        SET storage_used_bytes = storage_used_bytes + NEW.file_size_bytes
        WHERE id = NEW.user_id;
    ELSIF TG_OP = 'DELETE' OR (TG_OP = 'UPDATE' AND NEW.is_deleted = TRUE) THEN
        UPDATE users 
        SET storage_used_bytes = storage_used_bytes - OLD.file_size_bytes
        WHERE id = OLD.user_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_user_storage
AFTER INSERT OR UPDATE OR DELETE ON files
FOR EACH ROW
EXECUTE FUNCTION update_user_storage();

-- ============================================
-- SAMPLE DATA (for testing)
-- ============================================

-- Create test user
INSERT INTO users (username, email, password_hash) VALUES 
('testuser', 'test@vault.local', '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/LewY5GyYqNr9gNxua');
-- Password is: testpassword123
