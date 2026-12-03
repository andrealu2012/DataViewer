#!/usr/bin/env bash
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "$0")" && pwd)"
CLIENT_DIR="$PROJECT_ROOT/client"
MAIN_PY="$CLIENT_DIR/main.py"
VENV_DIR="${VENV_DIR:-$PROJECT_ROOT/.venv}"

if [[ ! -f "$MAIN_PY" ]]; then
    echo "Missing client entrypoint: $MAIN_PY" >&2
    exit 1
fi

pick_python() {
    if [[ -n "${PYTHON_BIN:-}" ]]; then
        printf '%s\n' "$PYTHON_BIN"
        return
    fi

    # Prefer system Python. Conda interpreters make venv binaries as
    # symlinks, which break after conda is moved or replaced.
    local candidate
    for candidate in /usr/bin/python3 python3; do
        if command -v "$candidate" >/dev/null 2>&1; then
            printf '%s\n' "$candidate"
            return
        fi
    done

    echo "python3 not found" >&2
    exit 1
}

venv_python_ok() {
    [[ -x "$VENV_DIR/bin/python" ]] && "$VENV_DIR/bin/python" -c "import sys" >/dev/null 2>&1
}

if ! venv_python_ok; then
    PYTHON_BIN="$(pick_python)"
    echo "Creating virtualenv at $VENV_DIR with $PYTHON_BIN"
    rm -rf "$VENV_DIR"
    "$PYTHON_BIN" -m venv "$VENV_DIR"
    "$VENV_DIR/bin/python" -m pip install --upgrade pip
    "$VENV_DIR/bin/python" -m pip install -r "$PROJECT_ROOT/requirements.txt"
fi

cd "$CLIENT_DIR"
exec "$VENV_DIR/bin/python" "$MAIN_PY" "$@"
