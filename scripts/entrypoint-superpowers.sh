#!/bin/bash
set -e

# Pass through info flags directly (no auth needed)
case "$1" in
  --version|-v|--help|-h)
    exec opencode "$@"
    ;;
esac

# Copy superpowers AGENTS.md into working directory if none exists
if [ ! -f /work/AGENTS.md ]; then
  cp /opt/harness/AGENTS.md /work/AGENTS.md
  echo "[superpowers] Installed AGENTS.md (design-plan-implement-verify workflow)"
fi

echo ""
echo "╔══════════════════════════════════════════════════╗"
echo "║  OpenCode + VT ARC  (superpowers mode)          ║"
echo "║  AI coding assistant on Virginia Tech's network  ║"
echo "║                                                  ║"
echo "║  Methodology: Design -> Plan -> Implement ->     ║"
echo "║  Verify. TDD required. No skipping phases.       ║"
echo "╚══════════════════════════════════════════════════╝"
echo ""

# Check if API key is already set (via .env or -e flag)
if [ -z "$VT_ARC_API_KEY" ] || [ "$VT_ARC_API_KEY" = "sk-your-key-here" ]; then
  echo "No API key found."
  echo ""
  echo "Recommended: Copy .env.example to .env and add your key there."
  echo "  cp .env.example .env   # then edit .env with your key"
  echo ""
  echo "Get a key at: https://llm.arc.vt.edu/"
  echo "  Profile -> Settings -> Account -> API Keys"
  echo ""
  if [ ! -t 0 ]; then
    echo "Error: No interactive TTY detected."
    echo "Create a .env file with your API key before running."
    echo "  cp .env.example .env   # then edit .env with your key"
    exit 1
  fi
  read -rsp "Or paste your VT ARC API key here: " VT_ARC_API_KEY
  echo ""
fi

# Normalize API key input to avoid Windows CRLF/whitespace issues.
VT_ARC_API_KEY="$(printf '%s' "$VT_ARC_API_KEY" | tr -d '\r\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
export VT_ARC_API_KEY

if [ -z "$VT_ARC_API_KEY" ] || [ "$VT_ARC_API_KEY" = "sk-your-key-here" ]; then
  echo "Error: API key is required."
  exit 1
fi

# Quick connectivity check
echo "Testing connection to VT ARC..."
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
  --connect-timeout 5 \
  --max-time 10 \
  -H "Authorization: Bearer $VT_ARC_API_KEY" \
  https://llm-api.arc.vt.edu/api/v1/models 2>/dev/null || echo "000")

if [ "$HTTP_CODE" = "200" ]; then
  echo "Connected. Launching OpenCode..."
  echo ""
elif [ "$HTTP_CODE" = "401" ]; then
  echo "Error: Invalid API key. Check your key at https://llm.arc.vt.edu/"
  exit 1
elif [ "$HTTP_CODE" = "000" ]; then
  echo "Warning: Cannot reach VT ARC. Are you on campus or connected to VPN?"
  echo "Launching OpenCode anyway (it will retry on its own)..."
  echo ""
else
  echo "Warning: Unexpected response ($HTTP_CODE). Launching anyway..."
  echo ""
fi

exec opencode "$@"
