# Windows Installation Issues - February 19, 2026

## Context

Live demo walkthrough with Ginny Clark (Windows, PowerShell). Goal was to run `docker compose run --rm opencode` after cloning the repo and installing Docker Desktop.

## Issues Encountered

### 1. Interactive prompt not displaying (PowerShell + Docker TTY)

**Symptom:** After `docker compose run --rm opencode`, the build completed successfully but returned to a blank PowerShell prompt with a blinking cursor. No banner, no API key prompt, no error.

**Root cause:** PowerShell does not reliably support Docker's `stdin_open: true` and `tty: true` settings. The `read -rp` prompt in entrypoint.sh never rendered.

**Attempted workarounds:**
- Adding `-it` flag explicitly: not tested (moved to .env approach)
- Switching to `cmd.exe`: not tested
- Pre-setting API key via `.env` file to skip interactive prompt: attempted

### 2. Shell script fails with "no such file or directory"

**Symptom:** `exec /usr/local/bin/entrypoint.sh: no such file or directory`

**Root cause:** Windows Git clones files with CRLF line endings by default. The `\r` appended to `#!/bin/bash` makes the shebang line invalid inside the Linux container. The script exists at the correct path but the kernel cannot find the interpreter `#!/bin/bash\r`.

**Resolution:** Session ended before fix was applied. The fix would have been to reconvert line endings and rebuild.

## Recommended Fixes

### Fix 1: Add .gitattributes (prevents CRLF issue permanently)

Add to repo root:
```
# Force LF line endings for all shell scripts
*.sh text eol=lf
```

This ensures shell scripts always have Unix line endings regardless of the user's Git config.

### Fix 2: Remove interactive API key prompt from default flow

The entrypoint's `read -rp` prompt is unreliable on Windows. Instead:

- Make the `.env` file the primary path in documentation
- Add clear Windows-specific instructions: "Copy .env.example to .env and edit it before running"
- Keep the interactive prompt as a fallback but don't rely on it in the README

### Fix 3: Add Windows-specific section to README

The current README assumes Mac/Linux terminal behavior. Add a Windows section covering:

- Use Command Prompt or Windows Terminal (not PowerShell ISE)
- Create `.env` file before first run
- Note about Docker Desktop potentially requiring WSL 2 and a restart

### Fix 4: Validate entrypoint in Dockerfile

Add a health check to the Dockerfile to catch the CRLF issue at build time:

```dockerfile
# Validate entrypoint is executable and has correct line endings
RUN head -1 /usr/local/bin/entrypoint.sh | grep -qP '#!/bin/bash$' || \
    (echo "ERROR: entrypoint.sh has Windows line endings" && exit 1)
```

## Priority

1. `.gitattributes` - low effort, prevents the blocking issue entirely
2. Windows README section - medium effort, improves first-run experience
3. `.env` as primary flow - medium effort, removes TTY dependency
4. Dockerfile validation - low effort, catches the issue early with a clear error

## Lesson Learned

Docker-based projects that target cross-platform audiences need to account for Windows line ending conversion from the start. A `.gitattributes` file should be included in every repo that contains shell scripts.
