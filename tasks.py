# tasks.py - Background jobs

from celery import Celery
import subprocess

celery_app = Celery('tasks', broker='redis://localhost:6379')

@celery_app.task
def encrypt_file_task(file_path):
    """Run your encryption.py in background"""
    subprocess.run(["python3", "encryption.py", file_path])
    # Upload to MinIO
    # Save to database
    

@celery_app.task
def process_file_for_ai(file_path):
    """
    1. Decrypt temporarily (unlock.sh)
    2. Extract text (if PDF/DOCX)
    3. Chunk the text
    4. Generate embeddings with sentence-transformers
    5. Store in Chroma vector DB
    6. Delete decrypted file
    """
    
    # Decrypt
    subprocess.run(["bash", "unlock.sh", file_path])
    
    # Extract text (use libraries)
    text = extract_text(file_path)
    
    # Generate embeddings
    embeddings = generate_embeddings(text)
    
    # Store in Chroma
    chroma_client.add(embeddings)
    
    # Shred decrypted file
    subprocess.run(["shred", "-u", decrypted_file])
