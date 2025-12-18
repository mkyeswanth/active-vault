#!/usr/bin/env python3
"""Auth endpoints"""

from fastapi import APIRouter, HTTPException, status, Depends
from datetime import timedelta
from app.schemas import UserRegister, UserLogin, UserResponse, Token
from app.auth import (
    get_password_hash, authenticate_user, create_access_token,
    get_current_user, ACCESS_TOKEN_EXPIRE_MINUTES
)
from app.database import get_db

router = APIRouter()


@router.post("/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def register(user: UserRegister):
    with get_db() as conn:
        cur = conn.cursor()
        
        cur.execute("SELECT id FROM users WHERE username = %s", (user.username,))
        if cur.fetchone():
            raise HTTPException(status_code=400, detail="Username already exists")
        
        cur.execute("SELECT id FROM users WHERE email = %s", (user.email,))
        if cur.fetchone():
            raise HTTPException(status_code=400, detail="Email already exists")
        
        hashed_password = get_password_hash(user.password)
        
        cur.execute("""
            INSERT INTO users (username, email, password_hash)
            VALUES (%s, %s, %s)
            RETURNING id, username, email, storage_used_bytes, storage_quota_bytes
        """, (user.username, user.email, hashed_password))
        
        return cur.fetchone()


@router.post("/login", response_model=Token)
async def login(credentials: UserLogin):
    user = authenticate_user(credentials.username, credentials.password)
    if not user:
        raise HTTPException(status_code=401, detail="Incorrect username or password")
    
    # FIX: Convert user_id to string for JWT
    access_token = create_access_token(
        data={"sub": str(user['id']), "username": user['username']},  # Convert to string!
        expires_delta=timedelta(minutes=ACCESS_TOKEN_EXPIRE_MINUTES)
    )
    
    return {"access_token": access_token, "token_type": "bearer"}


@router.get("/me", response_model=UserResponse)
async def get_me(current_user: dict = Depends(get_current_user)):
    with get_db() as conn:
        cur = conn.cursor()
        cur.execute("""
            SELECT id, username, email, storage_used_bytes, storage_quota_bytes
            FROM users WHERE id = %s
        """, (current_user['id'],))
        return cur.fetchone()
