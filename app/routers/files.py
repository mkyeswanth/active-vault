#!/usr/bin/env python3
"""File endpoints with AI analysis and user isolation"""

from fastapi import APIRouter, UploadFile, File, Depends, HTTPException, Query
from pathlib import Path
import subprocess
import tempfile
import shutil
import logging
import hashlib
import os
from typing import Optional

from minio import Minio
from app.auth import get_current_user
from app.database import get_db
from app.config import settings
from app.services import ai

# Try to import embeddings service (optional)
try:
    EMBEDDINGS_AVAILABLE = True
except ImportError:
    EMBEDDINGS_AVAILABLE = False
    def get_embedding_service():
        return None

logger = logging.getLogger(__name__)
router = APIRouter()

# MinIO client
minio = Minio(
    settings.minio_endpoint,
    access_key=settings.minio_access_key,
    secret_key=settings.minio_secret_key,
    secure=settings.minio_secure
)

# Ensure bucket exists
if not minio.bucket_exists(settings.minio_bucket):
    minio.make_bucket(settings.minio_bucket)


@router.post("/upload")
async def upload_file(
    file: UploadFile = File(...),
    current_user: dict = Depends(get_current_user)
):
    """Upload file with AI analysis and encryption"""
    
    try:
        # Read file
        content = await file.read()
        file_size = len(content)
        sha256 = hashlib.sha256(content).hexdigest()
        
        # Check storage quota
        with get_db() as conn:
            cur = conn.execute(
                "SELECT storage_used_bytes, storage_quota_bytes FROM users WHERE id = %s",
                (current_user["id"],)
            )
            user_data = cur.fetchone()
            
            if user_data["storage_used_bytes"] + file_size > user_data["storage_quota_bytes"]:
                raise HTTPException(status_code=413, detail="Storage quota exceeded")
        
        # Save temp file for AI analysis
        temp_dir = Path(settings.temp_dir)
        temp_dir.mkdir(exist_ok=True)
        temp_path = temp_dir / f"{sha256}_{file.filename}"
        
        with open(temp_path, "wb") as f:
            f.write(content)
        
        logger.info(f"📝 Saved temp file: {temp_path}")
        
        # Extract text for AI analysis
        text_content = await ai.extract_text_preview(temp_path)
        
        if text_content:
            logger.info(f"📄 Extracted {len(text_content)} chars from {file.filename}")
        else:
            logger.warning(f"⚠️  No text extracted from {file.filename}")
        
        # Generate AI metadata
        ai_tags = await ai.generate_tags(file.filename, text_content)
        ai_category = await ai.categorize_file(file.filename, text_content)
        ai_summary = None
        
        if text_content and len(text_content) > 50:
            ai_summary = await ai.generate_summary(text_content)
        
        logger.info(f"🤖 AI Analysis - Category: {ai_category}, Tags: {ai_tags}")
        
        # Encrypt file
        encrypted_path = temp_dir / f"{sha256}_encrypted"
        subprocess.run([
            "python3", settings.encryption_script,
            "encrypt",
            str(temp_path),
            str(encrypted_path),
            settings.public_key
        ], check=True)
        
        # Upload to MinIO
        object_name = f"{current_user['id']}/{sha256}_{file.filename}.enc"
        
        with open(encrypted_path, "rb") as enc_file:
            file_stat = os.stat(encrypted_path)
            minio.put_object(
                settings.minio_bucket,
                object_name,
                enc_file,
                length=file_stat.st_size,
                content_type=file.content_type or "application/octet-stream"
            )
        
        # Insert into database with AI metadata
        with get_db() as conn:
            cur = conn.execute("""
                INSERT INTO files (
                    user_id, filename, object_name, size_bytes, 
                    mime_type, sha256, ai_tags, ai_category, ai_summary
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s)
                RETURNING id, uploaded_at
            """, (
                current_user["id"],
                file.filename,
                object_name,
                file_size,
                file.content_type or "application/octet-stream",
                sha256,
                ai_tags,
                ai_category,
                ai_summary
            ))
            
            result = cur.fetchone()
            file_id = result["id"]
            
            # Update user storage
            conn.execute(
                "UPDATE users SET storage_used_bytes = storage_used_bytes + %s WHERE id = %s",
                (file_size, current_user["id"])
            )
        
        logger.info(f"✅ File uploaded: ID={file_id}, User={current_user['id']}")
        
        # Index in vector database (if available)
        if EMBEDDINGS_AVAILABLE and text_content:
            try:
                embedding_service = get_embedding_service()
                if embedding_service and embedding_service.is_available():
                    await embedding_service.index_document(
                        file_id=file_id,
                        filename=file.filename,
                        text=text_content,
                        metadata={
                            "category": ai_category,
                            "tags": ai_tags,
                            "user_id": current_user["id"]
                        }
                    )
                    logger.info(f"🔍 Indexed in vector DB")
            except Exception as e:
                logger.warning(f"Vector indexing failed (non-critical): {e}")
        
        # Cleanup
        temp_path.unlink(missing_ok=True)
        encrypted_path.unlink(missing_ok=True)
        
        return {
            "file_id": file_id,
            "filename": file.filename,
            "size_bytes": file_size,
            "sha256": sha256,
            "ai_tags": ai_tags,
            "ai_category": ai_category,
            "ai_summary": ai_summary
        }
        
    except subprocess.CalledProcessError as e:
        logger.error(f"Encryption failed: {e}")
        raise HTTPException(status_code=500, detail="Encryption failed")
    except Exception as e:
        logger.error(f"Upload failed: {e}")
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/list")
async def list_files(
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    current_user: dict = Depends(get_current_user)
):
    """List files for current user ONLY"""
    
    with get_db() as conn:
        cur = conn.execute("""
            SELECT id, filename, size_bytes, mime_type, sha256, 
                   uploaded_at, ai_tags, ai_category, ai_summary
            FROM files 
            WHERE user_id = %s
            ORDER BY uploaded_at DESC
            LIMIT %s OFFSET %s
        """, (current_user["id"], limit, skip))
        
        files = cur.fetchall()
        
        # Calculate total size
        cur = conn.execute(
            "SELECT COALESCE(SUM(size_bytes), 0) as total FROM files WHERE user_id = %s",
            (current_user["id"],)
        )
        total_size = cur.fetchone()["total"]
    
    return {
        "files": files,
        "total_files": len(files),
        "total_size_bytes": total_size
    }


@router.get("/download/{file_id}")
async def download_file(
    file_id: int,
    current_user: dict = Depends(get_current_user)
):
    """Download and decrypt file"""
    
    # Get file info with ownership check
    with get_db() as conn:
        cur = conn.execute(
            "SELECT * FROM files WHERE id = %s AND user_id = %s",
            (file_id, current_user["id"])
        )
        file_info = cur.fetchone()
    
    if not file_info:
        raise HTTPException(status_code=404, detail="File not found")
    
    # Download from MinIO
    temp_dir = Path(settings.temp_dir)
    encrypted_path = temp_dir / f"download_{file_id}_encrypted"
    decrypted_path = temp_dir / f"download_{file_id}_decrypted"
    
    try:
        # Download encrypted file
        minio.fget_object(
            settings.minio_bucket,
            file_info["object_name"],
            str(encrypted_path)
        )
        
        # Decrypt
        subprocess.run([
            "python3", settings.encryption_script,
            "decrypt",
            str(encrypted_path),
            str(decrypted_path),
            settings.private_key
        ], check=True)
        
        # Read and return
        with open(decrypted_path, "rb") as f:
            content = f.read()
        
        from fastapi.responses import Response
        return Response(
            content=content,
            media_type=file_info["mime_type"],
            headers={
                "Content-Disposition": f'attachment; filename="{file_info["filename"]}"'
            }
        )
        
    finally:
        encrypted_path.unlink(missing_ok=True)
        decrypted_path.unlink(missing_ok=True)


@router.delete("/{file_id}")
async def delete_file(
    file_id: int,
    current_user: dict = Depends(get_current_user)
):
    """Delete file with ownership check"""
    
    # Get file info
    with get_db() as conn:
        cur = conn.execute(
            "SELECT * FROM files WHERE id = %s AND user_id = %s",
            (file_id, current_user["id"])
        )
        file_info = cur.fetchone()
    
    if not file_info:
        raise HTTPException(status_code=404, detail="File not found")
    
    # Delete from MinIO
    try:
        minio.remove_object(settings.minio_bucket, file_info["object_name"])
    except Exception as e:
        logger.warning(f"MinIO deletion failed: {e}")
    
    # Delete from vector database
    if EMBEDDINGS_AVAILABLE:
        try:
            embedding_service = get_embedding_service()
            if embedding_service and embedding_service.is_available():
                await embedding_service.delete_document(file_id)
        except Exception as e:
            logger.warning(f"Vector deletion failed: {e}")
    
    # Delete from database and update storage
    with get_db() as conn:
        conn.execute(
            "UPDATE users SET storage_used_bytes = storage_used_bytes - %s WHERE id = %s",
            (file_info["size_bytes"], current_user["id"])
        )
        conn.execute("DELETE FROM files WHERE id = %s", (file_id,))
    
    logger.info(f"🗑️ Deleted file {file_id}")
    
    return {"success": True, "message": "File deleted"}


@router.post("/ask")
async def ask_question(
    question: str,
    current_user: dict = Depends(get_current_user)
):
    """Ask questions about documents with AI"""
    
    try:
        context_parts = []
        related_files = []
        
        # Try vector search first
        if EMBEDDINGS_AVAILABLE:
            try:
                embedding_service = get_embedding_service()
                if embedding_service and embedding_service.is_available():
                    search_results = await embedding_service.search(
                        query=question,
                        top_k=5,
                        filter_metadata={"user_id": current_user["id"]}
                    )
                    
                    for result in search_results:
                        context_parts.append(f"[{result['filename']}]: {result['chunk']}")
                        if result['file_id'] not in [f['id'] for f in related_files]:
                            related_files.append({
                                'id': result['file_id'],
                                'filename': result['filename'],
                                'category': result['metadata'].get('category', 'unknown')
                            })
            except Exception as e:
                logger.warning(f"Vector search failed: {e}")
        
        # Fallback: Get recent files
        if not context_parts:
            with get_db() as conn:
                cur = conn.execute("""
                    SELECT id, filename, ai_category, ai_summary
                    FROM files
                    WHERE user_id = %s
                    ORDER BY uploaded_at DESC
                    LIMIT 5
                """, (current_user["id"],))
                
                recent_files = cur.fetchall()
                
                for f in recent_files:
                    summary = f["ai_summary"] or "No summary available"
                    context_parts.append(f"[File ID {f['id']}: {f['filename']}]: {summary}")
                    related_files.append({
                        'id': f['id'],
                        'filename': f['filename'],
                        'category': f['ai_category'] or 'unknown'
                    })
        
        context = "\n\n".join(context_parts)
        answer = await ai.answer_question(question, context)
        
        return {
            "question": question,
            "answer": answer,
            "related_files": related_files[:5]
        }
        
    except Exception as e:
        logger.error(f"Q&A failed: {e}")
        return {
            "question": question,
            "answer": f"AI service error: {str(e)}",
            "related_files": []
        }


@router.get("/search")
async def search_files(
    query: str,
    current_user: dict = Depends(get_current_user)
):
    """Semantic search across documents"""
    
    if not EMBEDDINGS_AVAILABLE:
        raise HTTPException(status_code=503, detail="Vector search not available")
    
    try:
        embedding_service = get_embedding_service()
        if not embedding_service or not embedding_service.is_available():
            raise HTTPException(status_code=503, detail="Embedding service unavailable")
        
        results = await embedding_service.search(
            query=query,
            top_k=10,
            filter_metadata={"user_id": current_user["id"]}
        )
        
        # Get unique file IDs
        file_ids = list(set(r['file_id'] for r in results))
        
        # Fetch file details
        with get_db() as conn:
            placeholders = ','.join(['%s'] * len(file_ids))
            cur = conn.execute(f"""
                SELECT id, filename, ai_category, ai_summary, ai_tags
                FROM files
                WHERE id IN ({placeholders}) AND user_id = %s
            """, (*file_ids, current_user["id"]))
            
            files = cur.fetchall()
        
        return {
            "query": query,
            "results": files
        }
        
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Search failed: {e}")
        raise HTTPException(status_code=500, detail=str(e))