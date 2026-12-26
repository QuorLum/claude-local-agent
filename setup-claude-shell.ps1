# Local MCP server giving Claude Desktop PowerShell and file access as your user (no admin).
$ErrorActionPreference = 'Stop'
$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if ($me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw 'Run in a normal PowerShell window, not as Administrator.' }

$dir = Join-Path $env:USERPROFILE 'claude-shell'
New-Item -ItemType Directory -Force $dir | Out-Null
py -3 -m venv "$dir\venv"
if ($LASTEXITCODE -ne 0) { throw 'Python not found. Run: winget install Python.Python.3.12  then open a new window.' }
& "$dir\venv\Scripts\python.exe" -m pip install -q "mcp>=1.2,<2"
if ($LASTEXITCODE -ne 0) { throw 'pip install failed.' }

@'
import ctypes, subprocess
from pathlib import Path
from mcp.server.fastmcp import FastMCP

if ctypes.windll.shell32.IsUserAnAdmin():
    raise SystemExit("Refusing to run as Administrator")

mcp = FastMCP("local-shell")
HOME = str(Path.home())

@mcp.tool()
def run_command(command: str, cwd: str = HOME, timeout: int = 120) -> str:
    """Run a PowerShell command on the user's Windows computer. No admin rights."""
    script = "[Console]::OutputEncoding=[Text.Encoding]::UTF8; " + command
    p = subprocess.Popen(["powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script],
                         cwd=str(Path(cwd).expanduser()), stdin=subprocess.DEVNULL,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         text=True, encoding="utf-8", errors="replace")
    try:
        out, _ = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(p.pid)], capture_output=True)
        out, _ = p.communicate()
        return f"Timed out after {timeout}s\n{out[-20000:]}"
    return f"exit code {p.returncode}\n{out[-20000:]}"

@mcp.tool()
def read_file(path: str, offset: int = 0, limit: int = 50000) -> str:
    """Read part of a text file."""
    return Path(path).expanduser().read_text(encoding="utf-8", errors="replace")[offset:offset + limit]

@mcp.tool()
def write_file(path: str, content: str) -> str:
    """Create or overwrite a text file."""
    p = Path(path).expanduser()
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(content, encoding="utf-8")
    return f"Wrote {p}"

mcp.run()
'@ | Set-Content -Encoding ascii "$dir\server.py"

# Normal install and Store-style (MSIX) install keep the config in different places
$targets = @("$env:APPDATA\Claude")
Get-ChildItem "$env:LOCALAPPDATA\Packages" -Directory -Filter 'Claude_*' -ErrorAction SilentlyContinue |
  ForEach-Object { $targets += "$($_.FullName)\LocalCache\Roaming\Claude" }

@'
import json, shutil, sys
from pathlib import Path
d = Path(sys.argv[1])
for folder in sys.argv[2:]:
    cfg = Path(folder) / "claude_desktop_config.json"
    cfg.parent.mkdir(parents=True, exist_ok=True)
    data = {}
    if cfg.exists() and cfg.read_text(encoding="utf-8-sig").strip():
        data = json.loads(cfg.read_text(encoding="utf-8-sig"))
        shutil.copy(cfg, str(cfg) + ".bak")
    data.setdefault("mcpServers", {})["local-shell"] = {
        "command": str(d / "venv" / "Scripts" / "python.exe"),
        "args": [str(d / "server.py")],
    }
    cfg.write_text(json.dumps(data, indent=2), encoding="utf-8")
    print("Configured", cfg)
'@ | Set-Content -Encoding ascii "$dir\configure.py"

& "$dir\venv\Scripts\python.exe" "$dir\configure.py" $dir @targets
if ($LASTEXITCODE -ne 0) { throw 'Could not update the config.' }
Write-Host 'Done. Quit Claude from the tray icon, then open it again.'
