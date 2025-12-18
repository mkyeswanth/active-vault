┌─────────────────────────────────────────┐
│  USER UPLOADS FILE via Web Interface    │
└─────────────────┬───────────────────────┘
                  │
         ┌────────▼────────┐
         │  FastAPI Server │ 
         │  (Your Backend) │
         └────────┬────────┘
                  │
    ┌─────────────┼─────────────┐
    │             │             │
    ▼             ▼             ▼
┌───────┐  ┌──────────┐  ┌──────────┐
│ MinIO │  │PostgreSQL│  │  Redis   │
│(Files)│  │(Metadata)│  │ (Queue)  │
└───┬───┘  └──────────┘  └─────┬────┘
    │                           │
    │         ┌─────────────────┘
    │         │
    ▼         ▼
┌───────────────────┐
│ Background Worker │ ← Runs your encryption.py
│ (Celery/Python)   │
└─────────┬─────────┘
          │
          ▼
    ┌─────────────┐
    │ vLLM + AI   │ ← Llama for questions
    │   + Chroma  │ ← Vector search
    └─────────────┘
