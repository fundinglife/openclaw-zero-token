#!/usr/bin/env bash
set -e

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="$HOME/.openclaw"
AGENT_DIR="$STATE_DIR/agents/main/agent"
CONFIG_FILE="$STATE_DIR/openclaw.json"

echo ""
echo "🦞 OpenClaw Install"
echo "===================="
echo "Repo:   $REPO_DIR"
echo "State:  $STATE_DIR"
echo ""

# ── 1. pnpm ──────────────────────────────────────────────────────────────────
if ! command -v pnpm &>/dev/null; then
  echo "Installing pnpm..."
  npm install -g pnpm
  echo "✓ pnpm installed"
else
  echo "✓ pnpm $(pnpm --version) already installed"
fi

# ── 2. Dependencies + build ───────────────────────────────────────────────────
echo ""
echo "Installing dependencies..."
cd "$REPO_DIR"
export PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1
pnpm install --frozen-lockfile

echo ""
echo "Building..."
pnpm build

echo ""
echo "✓ Build complete"

# ── 3. State dir + config ─────────────────────────────────────────────────────
mkdir -p "$AGENT_DIR"

if [ -f "$CONFIG_FILE" ]; then
  echo ""
  echo "⚠️  $CONFIG_FILE already exists — skipping (not overwriting your config)"
else
  echo ""
  echo "Creating $CONFIG_FILE..."

  # Detect chromium path
  CHROMIUM_PATH=""
  for p in /usr/bin/chromium /usr/bin/chromium-browser /usr/bin/google-chrome /snap/bin/chromium; do
    [ -f "$p" ] && CHROMIUM_PATH="$p" && break
  done
  [ -z "$CHROMIUM_PATH" ] && CHROMIUM_PATH="/usr/bin/chromium"

  # Generate a random auth token
  AUTH_TOKEN=$(node -e "process.stdout.write(require('crypto').randomBytes(24).toString('hex'))")

  cat > "$CONFIG_FILE" <<EOF
{
  "browser": {
    "attachOnly": true,
    "defaultProfile": "openclaw",
    "profiles": {
      "openclaw": {
        "cdpUrl": "http://127.0.0.1:9222",
        "color": "#4285F4"
      }
    }
  },
  "models": {
    "mode": "merge",
    "providers": {}
  },
  "agents": {
    "defaults": {
      "model": {
        "primary": "kimi-web/moonshot-v1-32k"
      },
      "models": {
        "kimi-web/moonshot-v1-32k": { "alias": "Kimi Web" },
        "claude-web/claude-sonnet-4-6": { "alias": "Claude Web" },
        "claude-web/claude-opus-4-6": { "alias": "Claude Opus" },
        "claude-web/claude-haiku-4-6": { "alias": "Claude Haiku" },
        "chatgpt-web/gpt-4": { "alias": "ChatGPT Web" },
        "deepseek-web/deepseek-chat": { "alias": "DeepSeek V3" },
        "deepseek-web/deepseek-reasoner": { "alias": "DeepSeek R1" },
        "gemini-web/gemini-pro": { "alias": "Gemini Pro" },
        "gemini-web/gemini-ultra": { "alias": "Gemini Ultra" },
        "glm-web/glm-4-plus": { "alias": "GLM Web" },
        "glm-intl-web/glm-4-plus": { "alias": "GLM-4 Plus (International)" },
        "glm-intl-web/glm-4-think": { "alias": "GLM-4 Think" },
        "perplexity-web/perplexity-web": { "alias": "Perplexity Web" },
        "qwen-web/qwen3.5-plus": { "alias": "Qwen Web" }
      },
      "workspace": "~/.openclaw/workspace"
    }
  },
  "ui": {
    "assistant": {
      "name": "OpenClaw",
      "avatar": "🦞"
    }
  },
  "commands": {
    "native": "auto",
    "nativeSkills": "auto",
    "restart": true
  },
  "gateway": {
    "port": 3001,
    "mode": "local",
    "bind": "loopback",
    "auth": {
      "mode": "token",
      "token": "$AUTH_TOKEN"
    },
    "tailscale": {
      "mode": "off",
      "resetOnExit": false
    },
    "http": {
      "endpoints": {
        "chatCompletions": {
          "enabled": true
        }
      }
    }
  },
  "tools": {
    "profile": "full",
    "sessions": {
      "visibility": "all"
    }
  }
}
EOF
  echo "✓ Config written (token: $AUTH_TOKEN)"
fi

# ── 4. Auth profiles (optional — copy from sibling if present) ────────────────
AUTH_SRC="$REPO_DIR/auth-profiles.json"
AUTH_DEST="$AGENT_DIR/auth-profiles.json"

if [ -f "$AUTH_SRC" ] && [ ! -f "$AUTH_DEST" ]; then
  cp "$AUTH_SRC" "$AUTH_DEST"
  echo "✓ auth-profiles.json deployed from repo"
elif [ -f "$AUTH_DEST" ]; then
  echo "✓ auth-profiles.json already present — skipping"
else
  echo "⚠️  No auth-profiles.json found. Run ./onboard.sh webauth after starting Chrome debug mode."
fi

# ── 5. Done ───────────────────────────────────────────────────────────────────
echo ""
echo "======================================"
echo "✓ OpenClaw installed successfully!"
echo ""
echo "Next steps:"
echo "  1. Start Chrome in debug mode:  ./start-chrome-debug.sh"
echo "  2. Start the gateway:           node scripts/run-node.mjs gateway"
echo "  3. Open the UI:                 http://localhost:3001"
echo ""
AUTH_TOKEN_DISPLAY=$(node -e "
try {
  const cfg = JSON.parse(require('fs').readFileSync('$CONFIG_FILE','utf8'));
  process.stdout.write(cfg.gateway.auth.token);
} catch(e) { process.stdout.write('(check $CONFIG_FILE)'); }
")
echo "  Gateway token: $AUTH_TOKEN_DISPLAY"
echo "======================================"
echo ""
