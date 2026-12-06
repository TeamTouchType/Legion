#!/bin/sh
# Start Card Art Studio (creates its Python venv with Pillow on first run).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ ! -x "$HERE/.venv/bin/python" ]; then
  python3 -m venv "$HERE/.venv"
  "$HERE/.venv/bin/pip" install -q -r "$HERE/requirements.txt"
fi
exec "$HERE/.venv/bin/python" "$HERE/server.py" "$@"
