#!/bin/bash
# The test takes an existing local package, never a URL.
set -eu
cd "$(dirname "$0")/../.."
weights="${1:?Pass the local GGUF file}"
python3 - "$weights" <<'PY'
import hashlib,json,sys
from pathlib import Path
spec=json.loads(Path('shared/models/assistant.json').read_text())
file=Path(sys.argv[1])
with file.open('rb') as stream:
    if file.stat().st_size!=spec['bytes'] or hashlib.file_digest(stream,'sha256').hexdigest()!=spec['sha256']:
        sys.exit("Invalid model")
PY
sandbox-exec -p '(version 1) (allow default) (deny network*)' third_party/assistant/host/check_assistant "$weights"
