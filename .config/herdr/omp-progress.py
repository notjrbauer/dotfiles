#!/usr/bin/env python3
"""Compatibility entry point for the original Herdr monitor command."""
import os
from pathlib import Path
import sys

if __name__ == "__main__":
    entry = Path(__file__).resolve().parent / "clean-view" / "main.ts"
    os.execvp("bun", ["bun", str(entry), *sys.argv[1:]])
