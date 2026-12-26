# claude-local-agent

Give the **Claude desktop app** a shell and file access on your own computer, so normal chat can work like a local agent. One script, a tiny MCP server, no API key. Unofficial: not affiliated with Anthropic.

## What you get

Three tools in chat: `run_command`, `read_file`, `write_file`. Ask Claude to inspect your system, edit a project, install user-level tools or run a build.

| OS | Script | Shell | Status |
|---|---|---|---|
| Linux (Debian/Ubuntu/Pop!_OS) | `setup-claude-shell.sh` | bash | used on Pop!_OS 24.04 |
| Windows | `setup-claude-shell.ps1` | PowerShell | **not yet tested on Windows** |

## Read this first

- Claude can read, change and delete **anything your user account can**, including SSH keys and browser data.
- Keep tool approval prompts on. Web pages and downloaded files can contain instructions meant to trick an AI (prompt injection).
- Linux: the server runs with `no-new-privs`, which blocks sudo escalation. It is a guardrail, **not a sandbox**. Membership of the `docker` group is effectively root.
- Windows: the server only refuses to run as Administrator.

## Install on Linux

1. Install [Claude Desktop for Linux](https://code.claude.com/docs/en/desktop-linux) (beta), sign in, then quit it.
2. Run as your normal user:

```bash
sudo apt install python3-venv
git clone https://github.com/QuorLum/claude-local-agent.git
cd claude-local-agent
bash setup-claude-shell.sh
```

3. Reopen Claude and ask: *"Use local-shell to show my OS version."*

## Install on Windows

1. Install [Claude Desktop](https://claude.com/download), sign in, then quit it from the tray.
2. In a normal PowerShell window: `winget install Python.Python.3.12`, then open a new window.
3. In the repo folder: `powershell -ExecutionPolicy Bypass -File .\setup-claude-shell.ps1`
4. Reopen Claude and test as above.

## Tips

- The desktop app stops waiting after about 4 minutes. Ask Claude to run long jobs in the background and log to a file.
- Tell Claude which folder to use as its workspace.

## Optional: local voiceovers

`voice/qwen_tts.py` sends text to a running [Voicebox](https://github.com/jamiepine/voicebox) server with a Qwen voice profile:

```bash
export VOICEBOX_URL=http://127.0.0.1:17493   # change to your port
python3 voice/qwen_tts.py "Hello there" hello.wav --profile MyVoice --instruct "Warm, calm narrator"
```

`--instruct` is meant for Qwen CustomVoice profiles. Only clone voices you have permission to use.

For code-made videos, this pairs with [lemo-opuscar](https://github.com/lemomo-ai/lemo-opuscar) (a separate project with its own licences).

## Uninstall

Delete the `local-shell` entry from `claude_desktop_config.json` (Settings → Developer → Edit Config), then delete `~/.local/share/claude-shell` (Linux) or `%USERPROFILE%\claude-shell` (Windows).

## License

MIT
