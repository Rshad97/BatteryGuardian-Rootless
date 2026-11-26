from pathlib import Path
import json
root = Path(__file__).resolve().parents[1]
src = (root / "Core/Schema.sql").read_text()
out = root / "Core/Schema.inc"
wanted = "\n".join(json.dumps(line + "\n") for line in src.splitlines()) + "\n"
if not out.exists() or out.read_text() != wanted:
    out.write_text(wanted)
