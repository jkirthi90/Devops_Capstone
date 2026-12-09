import os
import sys

# app.py reads DATABASE_URL at import time; tests never connect to it.
os.environ.setdefault("DATABASE_URL", "postgresql://test:test@localhost:5432/test")
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
