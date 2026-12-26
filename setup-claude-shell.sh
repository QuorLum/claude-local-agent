#!/usr/bin/env bash
# Local MCP server giving Claude Desktop a shell and file access as your user (no sudo).
set -euo pipefail
[ "$(id -u)" -ne 0 ] || { echo "Run as your normal user, not with sudo."; exit 1; }
command -v setpriv >/dev/null || { echo "setpriv not found (package: util-linux)"; exit 1; }

DIR="$HOME/.local/share/claude-shell"
mkdir -p "$DIR"
python3 -m venv "$DIR/venv" || { echo "Install python3-venv first: sudo apt install python3-venv"; exit 1; }
"$DIR/venv/bin/pip" install -q "mcp>=1.2,<2"

cat > "$DIR/server.py" <<'PY'
import os, signal, subprocess
from pathlib import Path
from mcp.server.fastmcp import FastMCP

mcp = FastMCP("local-shell")
HOME = str(Path.home())
ENV = {**os.environ, "PATH": f"{HOME}/.local/bin:" + os.environ.get("PATH", "/usr/bin:/bin")}

@mcp.tool()
def run_command(command: str, cwd: str = HOME, timeout: int = 120) -> str:
    """Run a bash command on the user's computer. sudo is unavailable."""
    p = subprocess.Popen(["bash", "-lc", command], cwd=os.path.expanduser(cwd), env=ENV,
                         stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                         stderr=subprocess.STDOUT, text=True, errors="replace",
                         start_new_session=True)
    try:
        out, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        os.killpg(p.pid, signal.SIGKILL)
        out, _ = p.communicate()
        return f"Timed out after {timeout}s\n{out[-20000:]}"
    return f"exit code {p.returncode}\n{out[-20000:]}"

@mcp.tool()
def read_file(path: str, offset: int = 0, limit: int = 50000) -> str:
    """Read part of a text file."""
    return Path(path).expanduser().read_text(errors="replace")[offset:offset + limit]

@mcp.tool()
def write_file(path: str, content: str) -> str:
    """Create or overwrite a text file."""
    p = Path(path).expanduser()
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(content)
    return f"Wrote {p}"

mcp.run()
PY

"$DIR/venv/bin/python" - "$DIR" "$(command -v setpriv)" <<'PY'
import json, shutil, sys
from pathlib import Path
d, setpriv = sys.argv[1:]
cfg = Path.home() / ".config/Claude/claude_desktop_config.json"
cfg.parent.mkdir(parents=True, exist_ok=True)
data = {}
if cfg.exists() and cfg.read_text().strip():
    data = json.loads(cfg.read_text())
    shutil.copy(cfg, str(cfg) + ".bak")
data.setdefault("mcpServers", {})["local-shell"] = {
    "command": setpriv,
    "args": ["--no-new-privs", f"{d}/venv/bin/python", f"{d}/server.py"],
}
cfg.write_text(json.dumps(data, indent=2))
print("Configured", cfg)
PY
echo "Done. Quit Claude Desktop completely and open it again."
