#!/usr/bin/env python3
"""AI service using Ollama with improved document processing"""

import json
import os
from typing import List, Optional
import logging
from pathlib import Path
from ollama import Client
import re

# Configuration
OLLAMA_URL = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434")
DEFAULT_MODEL = os.getenv("OLLAMA_MODEL", "llama3.2:3b")

# Initialize Ollama client
client = Client(host=OLLAMA_URL)

logger = logging.getLogger(__name__)
logger.info(f"🤖 AI Service: Using Ollama at {OLLAMA_URL}")


async def check_ollama_health() -> bool:
    """Check if Ollama is running"""
    try:
        models = client.list()
        return bool(models.get('models'))
    except Exception as e:
        logger.warning(f"Ollama health check failed: {e}")
        return False


async def generate_tags(filename: str, content_preview: Optional[str] = None) -> List[str]:
    """Generate smart tags from filename and content"""
    
    # If no content, use basic extraction
    if not content_preview or len(content_preview.strip()) < 10:
        logger.warning(f"No content preview for {filename}, using basic tags")
        return extract_basic_tags(filename)
    
    prompt = f"""Extract 5 SPECIFIC, RELEVANT tags from this document. Tags must describe the actual content, not generic words.

Filename: {filename}
Content: {content_preview[:800]}

RULES:
- Include document type (invoice, receipt, bill, contract, etc.)
- Include key entities (company names, product names)
- Include dates or years if present
- Include amounts or financial info if present
- NO generic words like "based", "filename", "content", "preview", "can", "make"
- Tags should be lowercase, use underscores for spaces
- Be SPECIFIC to this document

Good examples: ["bike_tyres", "invoice_2025", "continental_brand", "payment_1200", "january"]
Bad examples: ["based", "filename", "content", "can", "preview"]

Return ONLY a JSON array of tags, nothing else:"""
    
    try:
        response = client.generate(
            model=DEFAULT_MODEL,
            prompt=prompt,
            options={
                "temperature": 0.2,  # Lower for more consistent output
                "num_predict": 100
            }
        )
        
        tags_text = response['response'].strip()
        logger.info(f"AI tags raw response: {tags_text}")
        
        # Try to parse as JSON
        try:
            # Clean up the response
            tags_text = tags_text.replace("```json", "").replace("```", "").strip()
            
            # Try to extract JSON array
            json_match = re.search(r'\[.*?\]', tags_text, re.DOTALL)
            if json_match:
                tags_text = json_match.group(0)
            
            tags = json.loads(tags_text)
            
            if isinstance(tags, list):
                # Filter out generic/bad tags
                bad_words = {'based', 'filename', 'content', 'preview', 'can', 'make', 
                           'provide', 'analyzed', 'file', 'document', 'the', 'and', 'for'}
                
                clean_tags = [
                    str(tag).lower().strip().replace(" ", "_")
                    for tag in tags
                    if isinstance(tag, str) and len(tag) > 1 
                    and str(tag).lower() not in bad_words
                ]
                
                if clean_tags:
                    return clean_tags[:5]
                else:
                    logger.warning(f"All AI tags were generic, using fallback")
                    return extract_basic_tags(filename)
        except json.JSONDecodeError as e:
            logger.warning(f"Failed to parse AI tags as JSON: {e}")
        
        # Fallback: extract words from response
        words = re.findall(r'\b[a-z0-9_]+\b', tags_text.lower())
        bad_words = {'based', 'filename', 'content', 'preview', 'can', 'make', 
                    'provide', 'analyzed', 'file', 'the', 'and', 'for', 'with'}
        clean_words = [w for w in words if len(w) > 2 and w not in bad_words]
        
        if clean_words:
            return clean_words[:5]
        
    except Exception as e:
        logger.error(f"AI tag generation failed: {e}")
    
    # Final fallback
    return extract_basic_tags(filename)


async def generate_summary(content: str, max_length: int = 200) -> str:
    """Generate a brief summary of file content"""
    
    if not content or len(content.strip()) < 20:
        return "Content too short to summarize"
    
    prompt = f"""Read this document and write ONE clear sentence summarizing what it is.

Content:
{content[:2000]}

Requirements:
- ONE sentence only
- Maximum 150 characters
- Focus on: what type of document, main subject, key details
- Be specific and informative

Summary:"""
    
    try:
        response = client.generate(
            model=DEFAULT_MODEL,
            prompt=prompt,
            options={
                "temperature": 0.3,
                "num_predict": 100
            }
        )
        
        summary = response['response'].strip()
        summary = summary.strip('"\'').strip()
        
        # Take first sentence if multiple
        summary = summary.split('.')[0] + '.'
        
        if len(summary) > max_length:
            summary = summary[:max_length-3] + "..."
        
        return summary
        
    except Exception as e:
        logger.error(f"AI summary generation failed: {e}")
        return "AI analysis unavailable"


async def answer_question(question: str, context: str, filename: str = "") -> str:
    """Answer questions about file content"""
    
    if not context or len(context.strip()) < 10:
        return "I don't have enough information from the documents to answer that question."
    
    prompt = f"""You are analyzing documents for a user. Answer their question based ONLY on the document content provided.

Document Content:
{context[:4000]}

User Question: {question}

Instructions:
- Answer ONLY based on what's in the document content above
- Be specific and cite details from the document
- If the answer is not in the document, say "I cannot find that information in the uploaded documents."
- Keep your answer clear and concise

Answer:"""
    
    try:
        response = client.generate(
            model=DEFAULT_MODEL,
            prompt=prompt,
            options={
                "temperature": 0.5,
                "num_predict": 300
            }
        )
        
        answer = response['response'].strip()
        return answer
        
    except Exception as e:
        logger.error(f"AI Q&A failed: {e}")
        return f"AI service error: {str(e)}"


async def categorize_file(filename: str, content_preview: Optional[str] = None) -> str:
    """Categorize file into predefined categories"""
    
    categories = [
        "invoice", "receipt", "bill", "contract", "legal",
        "personal", "work", "financial", "photo", "video",
        "audio", "code", "presentation", "spreadsheet", "document", "other"
    ]
    
    # If no content, use basic categorization
    if not content_preview or len(content_preview.strip()) < 10:
        return extract_basic_category(filename)
    
    prompt = f"""Categorize this file into ONE category from this list:
{', '.join(categories)}

Filename: {filename}
Content: {content_preview[:500]}

Based on the content, what type of document is this?
Return ONLY the category name, nothing else."""
    
    try:
        response = client.generate(
            model=DEFAULT_MODEL,
            prompt=prompt,
            options={
                "temperature": 0.2,
                "num_predict": 10
            }
        )
        
        category = response['response'].strip().lower()
        
        # Find matching category
        for valid_cat in categories:
            if valid_cat in category:
                return valid_cat
        
        return "document"
        
    except Exception as e:
        logger.error(f"AI categorization failed: {e}")
        return extract_basic_category(filename)


def extract_basic_tags(filename: str) -> List[str]:
    """Extract basic tags from filename without AI"""
    name = Path(filename).stem.lower()
    
    # Split by common delimiters
    words = re.findall(r'[a-z0-9]+', name)
    
    # Remove stopwords
    stopwords = {'the', 'and', 'for', 'with', 'file', 'doc', 'document', 
                'pdf', 'txt', 'jpg', 'png', 'my', 'new', 'old'}
    tags = [w for w in words if len(w) > 2 and w not in stopwords]
    
    # Extract years
    years = re.findall(r'20\d{2}', name)
    tags.extend(years)
    
    # Remove duplicates while preserving order
    seen = set()
    unique_tags = []
    for tag in tags:
        if tag not in seen:
            seen.add(tag)
            unique_tags.append(tag)
    
    return unique_tags[:5] if unique_tags else ['untagged']


def extract_basic_category(filename: str) -> str:
    """Extract basic category from file extension and filename"""
    ext = Path(filename).suffix.lower()
    name = filename.lower()
    
    # Check filename keywords first
    if any(word in name for word in ['invoice', 'bill', 'receipt']):
        return 'invoice'
    if any(word in name for word in ['contract', 'agreement']):
        return 'contract'
    if any(word in name for word in ['report', 'statement']):
        return 'financial'
    
    # Then check extension
    category_map = {
        '.pdf': 'document',
        '.doc': 'document', '.docx': 'document',
        '.xls': 'spreadsheet', '.xlsx': 'spreadsheet',
        '.ppt': 'presentation', '.pptx': 'presentation',
        '.jpg': 'photo', '.jpeg': 'photo', '.png': 'photo', '.gif': 'photo',
        '.mp4': 'video', '.avi': 'video', '.mov': 'video', '.mkv': 'video',
        '.mp3': 'audio', '.wav': 'audio', '.flac': 'audio',
        '.py': 'code', '.js': 'code', '.java': 'code', '.cpp': 'code',
        '.txt': 'document', '.md': 'document',
    }
    
    return category_map.get(ext, 'other')


async def extract_text_preview(file_path: Path) -> Optional[str]:
    """Extract text preview from file for AI analysis"""
    
    try:
        ext = file_path.suffix.lower()
        
        # Plain text files
        if ext in ['.txt', '.md', '.log', '.csv', '.json', '.xml']:
            with open(file_path, 'r', encoding='utf-8', errors='ignore') as f:
                content = f.read(5000)
                logger.info(f"Extracted {len(content)} chars from text file")
                return content
        
        # PDF files
        elif ext == '.pdf':
            try:
                import pdfplumber
                text = ""
                with pdfplumber.open(file_path) as pdf:
                    # Extract from first 10 pages
                    for i, page in enumerate(pdf.pages[:10]):
                        page_text = page.extract_text()
                        if page_text:
                            text += page_text + "\n"
                
                if text.strip():
                    logger.info(f"Extracted {len(text)} chars from PDF")
                    return text[:5000]
                else:
                    logger.warning(f"No text found in PDF: {file_path}")
                    return None
                    
            except ImportError:
                logger.error("pdfplumber not installed! Install: pip install pdfplumber")
                return None
            except Exception as e:
                logger.error(f"PDF extraction failed: {e}")
                return None
        
        # DOCX files
        elif ext == '.docx':
            try:
                from docx import Document
                doc = Document(file_path)
                text = "\n".join([para.text for para in doc.paragraphs])
                logger.info(f"Extracted {len(text)} chars from DOCX")
                return text[:5000]
            except ImportError:
                logger.error("python-docx not installed! Install: pip install python-docx")
                return None
            except Exception as e:
                logger.error(f"DOCX extraction failed: {e}")
                return None
        
        # Images with OCR
        elif ext in ['.jpg', '.jpeg', '.png', '.tiff', '.bmp']:
            try:
                from PIL import Image
                import pytesseract
                
                img = Image.open(file_path)
                text = pytesseract.image_to_string(img)
                
                if text.strip():
                    logger.info(f"Extracted {len(text)} chars from image via OCR")
                    return text[:5000]
                else:
                    logger.warning(f"No text found in image: {file_path}")
                    return None
                    
            except ImportError:
                logger.error("PIL or pytesseract not installed!")
                return None
            except Exception as e:
                logger.error(f"OCR extraction failed: {e}")
                return None
        
        logger.info(f"No text extraction method for: {ext}")
        return None
        
    except Exception as e:
        logger.error(f"Text extraction failed for {file_path}: {e}")
        return None