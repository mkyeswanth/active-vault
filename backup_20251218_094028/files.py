"""File management routes with proper user isolation"""

from fastapi import APIRouter, Depends, UploadFile, File, HTTPException, Query
from sqlalchemy.orm import Session
from typing import List, Optional
import os
from pathlib import Path
import hashlib
import logging

from app.database import get_db
from app.models import User, File as FileModel
from app.routers.auth import get_current_user
from app.services import storage, encryption, ai
from app.services.embeddings import get_embedding_service

router = APIRouter()
logger = logging.getLogger(__name__)


@router.post("/upload")
async def upload_file(
    file: UploadFile = File(...),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Upload file with AI analysis and user isolation"""
    
    try:
        # Read file content
        content = await file.read()
        file_size = len(content)
        
        # Calculate SHA256
        sha256 = hashlib.sha256(content).hexdigest()
        
        # Check storage quota
        if current_user.storage_used_bytes + file_size > current_user.storage_quota_bytes:
            raise HTTPException(status_code=413, detail="Storage quota exceeded")
        
        # Save temporarily for processing
        temp_dir = Path(os.getenv("TEMP_DIR", "/tmp"))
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
        
        # Generate AI metadata (with actual content!)
        ai_tags = await ai.generate_tags(file.filename, text_content)
        ai_category = await ai.categorize_file(file.filename, text_content)
        ai_summary = None
        
        if text_content and len(text_content) > 50:
            ai_summary = await ai.generate_summary(text_content)
        
        logger.info(f"🤖 AI Analysis - Category: {ai_category}, Tags: {ai_tags}")
        
        # Upload to MinIO (with encryption)
        object_name = f"{current_user.id}/{sha256}_{file.filename}"
        storage_result = storage.upload_file(content, object_name, file.content_type)
        
        if not storage_result["success"]:
            # Clean up temp file
            temp_path.unlink(missing_ok=True)
            raise HTTPException(status_code=500, detail="Storage upload failed")
        
        # Create database record with USER ISOLATION
        db_file = FileModel(
            user_id=current_user.id,  # ← CRITICAL: Assign to current user
            filename=file.filename,
            object_name=object_name,
            size_bytes=file_size,
            mime_type=file.content_type or "application/octet-stream",
            sha256=sha256,
            ai_tags=ai_tags,
            ai_category=ai_category,
            ai_summary=ai_summary
        )
        
        db.add(db_file)
        db.commit()
        db.refresh(db_file)
        
        # Update user storage
        current_user.storage_used_bytes += file_size
        db.commit()
        
        logger.info(f"✅ File uploaded: ID={db_file.id}, User={current_user.id}")
        
        # Index in vector database for semantic search
        if text_content:
            embedding_service = get_embedding_service()
            await embedding_service.index_document(
                file_id=db_file.id,
                filename=file.filename,
                text=text_content,
                metadata={
                    "category": ai_category,
                    "tags": ai_tags,
                    "user_id": current_user.id
                }
            )
            logger.info(f"🔍 Indexed in vector DB")
        
        # Clean up temp file
        temp_path.unlink(missing_ok=True)
        
        return {
            "file_id": db_file.id,
            "filename": file.filename,
            "size_bytes": file_size,
            "sha256": sha256,
            "ai_tags": ai_tags,
            "ai_category": ai_category,
            "ai_summary": ai_summary
        }
        
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Upload failed: {e}")
        raise HTTPException(status_code=500, detail=str(e))


@router.get("/list")
async def list_files(
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """List files for current user ONLY (user isolation)"""
    
    # CRITICAL: Filter by user_id
    files = db.query(FileModel).filter(
        FileModel.user_id == current_user.id
    ).order_by(
        FileModel.uploaded_at.desc()
    ).offset(skip).limit(limit).all()
    
    total_size = sum(f.size_bytes for f in files)
    
    return {
        "files": [
            {
                "id": f.id,
                "filename": f.filename,
                "size_bytes": f.size_bytes,
                "mime_type": f.mime_type,
                "uploaded_at": f.uploaded_at,
                "sha256": f.sha256,
                "ai_category": f.ai_category,
                "ai_tags": f.ai_tags,
                "ai_summary": f.ai_summary
            }
            for f in files
        ],
        "total_files": len(files),
        "total_size_bytes": total_size
    }


@router.get("/download/{file_id}")
async def download_file(
    file_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Download file with user isolation check"""
    
    # CRITICAL: Check ownership
    db_file = db.query(FileModel).filter(
        FileModel.id == file_id,
        FileModel.user_id == current_user.id  # ← Ensure user owns this file
    ).first()
    
    if not db_file:
        raise HTTPException(status_code=404, detail="File not found")
    
    # Download from MinIO
    file_data = storage.download_file(db_file.object_name)
    
    if not file_data:
        raise HTTPException(status_code=404, detail="File not found in storage")
    
    from fastapi.responses import StreamingResponse
    import io
    
    return StreamingResponse(
        io.BytesIO(file_data),
        media_type=db_file.mime_type,
        headers={
            "Content-Disposition": f'attachment; filename="{db_file.filename}"'
        }
    )


@router.delete("/{file_id}")
async def delete_file(
    file_id: int,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Delete file with user isolation check"""
    
    # CRITICAL: Check ownership
    db_file = db.query(FileModel).filter(
        FileModel.id == file_id,
        FileModel.user_id == current_user.id
    ).first()
    
    if not db_file:
        raise HTTPException(status_code=404, detail="File not found")
    
    # Delete from MinIO
    storage.delete_file(db_file.object_name)
    
    # Delete from vector database
    embedding_service = get_embedding_service()
    await embedding_service.delete_document(file_id)
    
    # Update user storage
    current_user.storage_used_bytes -= db_file.size_bytes
    
    # Delete from database
    db.delete(db_file)
    db.commit()
    
    logger.info(f"🗑️ Deleted file {file_id} for user {current_user.id}")
    
    return {"success": True, "message": "File deleted"}


@router.post("/ask")
async def ask_question(
    question: str,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Ask questions about user's documents with semantic search"""
    
    try:
        # Use semantic search to find relevant documents
        embedding_service = get_embedding_service()
        search_results = await embedding_service.search(
            query=question,
            top_k=5,
            filter_metadata={"user_id": current_user.id}  # ← User isolation
        )
        
        # Build context from search results
        context_parts = []
        related_files = []
        
        for result in search_results:
            context_parts.append(f"[{result['filename']}]: {result['chunk']}")
            
            if result['file_id'] not in [f['id'] for f in related_files]:
                related_files.append({
                    'id': result['file_id'],
                    'filename': result['filename'],
                    'category': result['metadata'].get('category', 'unknown')
                })
        
        context = "\n\n".join(context_parts)
        
        # Get AI answer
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
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Semantic search across user's documents"""
    
    embedding_service = get_embedding_service()
    results = await embedding_service.search(
        query=query,
        top_k=10,
        filter_metadata={"user_id": current_user.id}
    )
    
    # Get unique files
    file_ids = list(set(r['file_id'] for r in results))
    
    # Fetch file details
    files = db.query(FileModel).filter(
        FileModel.id.in_(file_ids),
        FileModel.user_id == current_user.id
    ).all()
    
    return {
        "query": query,
        "results": [
            {
                "file_id": f.id,
                "filename": f.filename,
                "category": f.ai_category,
                "summary": f.ai_summary,
                "tags": f.ai_tags
            }
            for f in files
        ]
    }