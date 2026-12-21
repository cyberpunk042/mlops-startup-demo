import sys
from pathlib import Path

# Make `scripts/` importable in tests (it is not part of the installed package).
sys.path.insert(0, str(Path(__file__).parents[1]))
