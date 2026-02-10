---
name: openclaw-source-builder
description: Robustly installs OpenClaw from source for Chinese users, handling network checks, proxy configuration, dependencies, and build processes with comprehensive error recovery.
version: 2.2.0
author: OpenClawCommunity
tags: [openclaw, installer, china, network-proxy, build-from-source]
metadata:
  requirements:
    network: "Global Proxy/VPN Access Required"
    tools: ["git", "node>=18", "pnpm"]
    optional_tools: ["nvm", "python3", "make", "g++"]
    keys: ["LLM_API_KEY", "TELEGRAM_BOT_TOKEN", "TELEGRAM_CHAT_ID"]
  platforms: ["macOS", "Linux", "WSL2"]
  language: ["zh-CN", "en"]
---

# OpenClaw Robust Installer Skill

This skill automates the deployment of OpenClaw from source code, with special optimizations for users in China facing network restrictions.

## Capabilities

When the user asks to "Install OpenClaw", "Build from source", "Deploy OpenClaw", or similar, follow these steps:

### 1. Pre-flight Verification (Crucial - DO NOT SKIP)

Before running any script, you MUST ask the user to confirm prerequisites:

> "I am about to run the OpenClaw installation script. This requires:
> 1. **Global proxy/VPN enabled** in your terminal (required for GitHub/NPM access)
> 2. **Node.js 18+** installed
> 3. Your **LLM API Key** ready (OpenAI/Anthropic/Moonshot/DeepSeek)
> 4. Your **Telegram Bot Token** and **Chat ID** ready
>
> Please confirm all prerequisites are met. Continue? (yes/no)"

**Wait for explicit confirmation before proceeding.**

### 2. Execution

Once confirmed, execute the robust setup script:

```bash
bash {{ skill_path }}/scripts/setup.sh [optional_target_directory]
```

The script will:
- Check network connectivity (Google/GitHub)
- Verify Node.js version (18+ required)
- Install pnpm if missing
- Clone/update OpenClaw source
- Install dependencies with retry logic
- Build the project with memory optimization
- Create `.env` file from template

### 3. Post-Install Guidance

If successful, provide clear next steps:

> "✅ OpenClaw installation complete!
>
> Next steps:
> 1. Edit `{{ target_dir }}/.env` with your API keys:
>    - LLM_API_KEY (OpenAI/Anthropic/Moonshot/DeepSeek)
>    - TELEGRAM_BOT_TOKEN (from @BotFather)
>    - TELEGRAM_CHAT_ID (from @userinfobot)
> 2. Run: `cd {{ target_dir }} && npm start`
> 3. Open http://localhost:18790 in your browser
>
> Need help? Check README.md in the skill folder."

## Troubleshooting Guide (For AI)

Analyze error logs and provide specific solutions:

### Network Issues
**Symptoms:** `Connection refused`, `ETIMEDOUT`, `getaddrinfo failed`
**Action:** 
- Tell user: "Your terminal proxy is not active. Run: `export https_proxy=http://127.0.0.1:7890` (adjust port to match your VPN)"
- Suggest: "Ensure your VPN has 'TUN mode' or 'global mode' enabled for terminal traffic"

### Node Version Issues
**Symptoms:** `Node.js version too old`, `ERR_UNSUPPORTED_ESM_URL`
**Action:**
- Tell user: "Node.js 18+ required. Run: `nvm use 18` or `nvm install 18`"
- Or: "Download latest Node.js from https://nodejs.org/"

### Build Tool Issues
**Symptoms:** `node-gyp rebuild failed`, `make: command not found`, `g++: not found`
**Action by OS:**
- **macOS:** `xcode-select --install`
- **Ubuntu/Debian:** `sudo apt-get install build-essential python3`
- **CentOS/RHEL:** `sudo yum groupinstall "Development Tools"`
- **Windows:** Use WSL2 instead

### Memory Issues
**Symptoms:** `JavaScript heap out of memory`, `FATAL ERROR: Reached heap limit`
**Action:** Script already uses `--max-old-space-size=4096`. If still failing:
- Tell user: "Close other applications to free RAM"
- Or: "Increase swap space: `sudo fallocate -l 4G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile`"

### Permission Issues
**Symptoms:** `EACCES`, `permission denied`, `EPERM`
**Action:**
- Tell user: "Fix npm permissions: `sudo chown -R $(whoami) ~/.npm`"
- Or: "Use npx instead: `npx pnpm install`"

### China-Specific Mirror Issues
**Symptoms:** `404 Not Found` on npm packages, slow downloads
**Action:**
- Suggest: "Switch to npm mirror: `npm config set registry https://registry.npmmirror.com`"
- Or: "Use cnpm: `npm install -g cnpm --registry=https://registry.npmmirror.com`"

## Important Notes

- **Never skip the network check** — 90% of failures are proxy-related
- **Always verify Node version** before starting — saves time on rebuilds
- **Preserve the .env.example file** — users need it as a template
- **Respect the target directory** — don't overwrite existing git repos

## Skill Usage Examples

**User:** "Install OpenClaw for me"
**AI:** [Run pre-flight checks] → [Execute setup.sh] → [Provide config guidance]

**User:** "Build OpenClaw in ~/projects"
**AI:** [Confirm prerequisites] → [Execute setup.sh ~/projects] → [Verify success]

**User:** "OpenClaw install failed with network error"
**AI:** [Diagnose network issue] → [Suggest proxy settings] → [Offer to retry]
