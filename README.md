# VM-Isolated OpenCode + VT ARC Setup Guide

A sandboxed version of the [OpenCode + ARC setup guide](https://github.com/dalepike/opencode-arc-guide) that runs OpenCode inside a Docker container. Your API key, config, and all AI interactions are isolated from your host system.

> **Status:** Early development
> **Companion project:** [opencode-arc-guide](https://github.com/dalepike/opencode-arc-guide) (standard guide)

---

## Why Isolate?

The [standard guide](https://github.com/dalepike/opencode-arc-guide) installs OpenCode directly on your machine and stores the API key in your shell config. That works well for most users. This project adds a layer of isolation:

- **API key containment.** The key lives only inside the container, not in your host shell config.
- **Filesystem isolation.** OpenCode can only see files you explicitly share into the container.
- **Disposability.** Destroy and recreate the environment at will. Nothing persists on your host.
- **Reproducibility.** The same image works identically on any machine with Docker.

---

## Three Images

| Image | Command | What It Is |
|-------|---------|------------|
| **Base** | `docker compose run --rm opencode` | Clean OpenCode + VT ARC. No opinions about workflow. |
| **Harness** | `docker compose run --rm opencode-harness` | Lightweight structured workflow (plan, confirm, verify). |
| **Superpowers** | `docker compose run --rm opencode-superpowers` | Full [superpowers](https://github.com/obra/superpowers) methodology: mandatory design-plan-implement-verify phases, TDD, systematic debugging. |

All three read your API key from `.env`. On macOS/Linux, the container can also prompt interactively if `.env` is not set.

---

## Quick Start

### Prerequisites

- macOS: Docker Desktop
- Windows: Docker Desktop + WSL 2 enabled
- Linux: Docker Engine + Docker Compose plugin
- VT ARC API key from [llm.arc.vt.edu](https://llm.arc.vt.edu/)
- VT campus network or VPN connection

### Setup

**All platforms:** Create a `.env` file with your API key before running. This is the recommended and most reliable method.

On macOS and Linux, the container can also prompt interactively if `.env` is missing, but `.env` is required on Windows and in non-interactive shells.

#### macOS

```bash
# 1) Open Terminal and clone this repo
git clone https://github.com/dalepike/vm-opencode-arc-guide.git
cd vm-opencode-arc-guide

# 2) Create your API key file
cp .env.example .env
# Open .env and replace sk-your-key-here with your real key
# Tip: you can use TextEdit or any code editor

# 3) Create the shared project folder (this is what OpenCode can access)
mkdir -p projects

# 4) Run one mode
docker compose run --rm opencode              # base
docker compose run --rm opencode-harness      # lightweight harness
docker compose run --rm opencode-superpowers  # full superpowers methodology
```

#### Linux

```bash
# 1) Open a terminal and clone this repo
git clone https://github.com/dalepike/vm-opencode-arc-guide.git
cd vm-opencode-arc-guide

# 2) Confirm Docker is installed and running
docker --version
docker compose version

# 3) Create your API key file
cp .env.example .env
# Open .env and replace sk-your-key-here with your real key

# 4) Create the shared project folder
mkdir -p projects

# 5) Run one mode
docker compose run --rm opencode
docker compose run --rm opencode-harness
docker compose run --rm opencode-superpowers
```

If Docker commands fail with a permissions error, add your user to the docker group and sign out/sign back in:

```bash
sudo usermod -aG docker "$USER"
```

#### Windows (Command Prompt or Windows Terminal)

Use **Command Prompt** or **Windows Terminal** (not PowerShell ISE).
The `.env` file is **required** on Windows. The interactive API key prompt does not work reliably with Docker on Windows due to TTY limitations.

**Before you start:**
- Docker Desktop must be installed with **WSL 2** backend enabled
- If Docker Desktop prompts you to enable WSL 2, follow its instructions and restart
- Connect to **VT VPN on the Windows host** before running (not inside WSL)

```cmd
# 1) Clone this repo
git clone https://github.com/dalepike/vm-opencode-arc-guide.git
cd vm-opencode-arc-guide

# 2) Create your API key file (REQUIRED on Windows)
copy .env.example .env
notepad .env
# Replace sk-your-key-here with your actual key, save, and close notepad

# 3) Create the shared project folder
mkdir projects

# 4) Run one mode
docker compose run --rm opencode
docker compose run --rm opencode-harness
docker compose run --rm opencode-superpowers
```

The container tests your API key and network connection before launching OpenCode.

### Platform Troubleshooting

- macOS: If Docker commands fail, make sure Docker Desktop is running.
- Linux: If files in `projects/` are not writable, check host folder permissions.
- Linux: If `docker compose` is missing, install the Docker Compose plugin for your distro.
- Windows: If networking fails, connect VT VPN on the Windows host first (not inside WSL), then retry.
- Windows: If Docker Desktop reports WSL issues, run Docker Desktop's WSL 2 setup and restart.
- Windows: If you see `exec entrypoint.sh: no such file or directory`, Git may have converted line endings. Run `git config core.autocrlf input`, delete the repo, and clone again.
- Windows: Use Command Prompt or Windows Terminal, not PowerShell ISE.
- All platforms: `401` means API key is invalid or malformed. Re-open `.env` and confirm there are no extra spaces or quotes around the key.

---

## Image Details

### Base

Clean OpenCode connected to VT ARC. No workflow opinions. Good for exploration and general use.

### Harness

Adds a lightweight AGENTS.md that instructs OpenCode to: understand before modifying, plan before coding, confirm before non-trivial changes, verify after changes.

### Superpowers

Adapted from [obra/superpowers](https://github.com/obra/superpowers) (42k+ stars), the most popular agentic coding methodology. Enforces:

- **Four mandatory phases:** Design, Plan, Implement, Verify. No skipping.
- **TDD as non-negotiable:** Red-green-refactor for every change. No code without a failing test first.
- **Evidence-based verification:** Every claim requires command output, not assertions.
- **Systematic debugging:** Root cause investigation before any fix. Three failed fixes trigger architectural review.
- **Quality gates:** Specific evidence required for each type of claim (tests pass, build succeeded, bug fixed, etc.)

---

## Project Structure

```
vm-opencode-arc-guide/
  README.md                    # This file
  Dockerfile                   # Base image: OpenCode + VT ARC
  Dockerfile.harness           # Harness image: lightweight workflow
  Dockerfile.superpowers       # Superpowers image: full methodology
  docker-compose.yml           # All three services
  .env.example                 # Template for API key
  .env                         # Your actual API key (gitignored)
  config/
    opencode.json              # VT ARC provider config (baked into images)
  scripts/
    entrypoint.sh              # Base entrypoint
    entrypoint-harness.sh      # Harness entrypoint
    entrypoint-superpowers.sh  # Superpowers entrypoint
  harness/
    AGENTS.md                  # Lightweight workflow instructions
    AGENTS.superpowers.md      # Full superpowers methodology
  projects/                    # Shared folder mounted into the container
```

---

## How It Works

1. The container starts and runs its entrypoint script
2. For harness/superpowers images: copies the AGENTS.md into `/work` if none exists
3. If `VT_ARC_API_KEY` is not set and an interactive terminal is available, prompts you to paste it (otherwise exits with `.env` instructions)
4. Tests connectivity to `llm-api.arc.vt.edu`
5. If connected, launches OpenCode
6. OpenCode reads the ARC config and the AGENTS.md from the working directory
7. Your `projects/` folder is mounted at `/work` (read-write)

---

## Customizing

Edit the AGENTS.md files in `harness/` to change the instructions OpenCode follows. Rebuild after changes:

```bash
docker compose build opencode-superpowers
docker compose run --rm opencode-superpowers
```

You can also override per-project by placing your own AGENTS.md in `projects/`. The entrypoint only copies the built-in AGENTS.md if none already exists in the working directory.

---

## Testing

Run the local smoke test suite:

```bash
./scripts/test-smoke.sh
```

Useful flags:

- `--skip-build`: Skip Docker image builds
- `--skip-docker`: Run only static checks (shell syntax + compose config)
- `--skip-shellcheck`: Skip shellcheck if not installed

GitHub Actions runs the same script on every push and pull request via `.github/workflows/smoke-tests.yml`.

Windows VM benchmark (PowerShell):

```powershell
.\scripts\benchmark-windows.ps1 -Iterations 3
```

Optional flags:

- `-SkipBuild`: Skip `docker compose build` timing
- `-OutputDir benchmark-results`: Change output folder
- `-Services opencode,opencode-harness`: Limit services tested

The benchmark writes CSV/JSON plus a text summary to `benchmark-results/`.

---

## Related Projects

| Project | Description |
|---------|-------------|
| [opencode-arc-guide](https://github.com/dalepike/opencode-arc-guide) | Standard (non-isolated) setup guide |
| [OpenCode](https://github.com/anomalyco/opencode) | The OpenCode project itself |
| [VT ARC LLM API](https://docs.arc.vt.edu/ai/011_llm_api_arc_vt_edu.html) | ARC API documentation |
| [obra/superpowers](https://github.com/obra/superpowers) | Original superpowers framework (Claude Code) |

---

*Created: February 17, 2026*
