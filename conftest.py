"""Pytest configuration.

Adds the repository root to sys.path so tests under tests/ can import the
top-level modules (app, pricing, inventory, utils) directly.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
