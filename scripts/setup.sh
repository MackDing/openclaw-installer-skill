#!/bin/bash
#
# OpenClaw Robust Source Installer
# Optimized for Chinese network environments with comprehensive error handling
#

set -euo pipefail

# --- 颜色定义 ---
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
NC='\033[0m'

# --- 日志函数 ---
log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }
log_step() { echo -e "${CYAN}>>>${NC} $1"; }
log_success() { echo -e "${GREEN}✅${NC} $1"; }
log_detail() { echo -e "${BLUE}   ${NC} $1"; }

# --- 错误捕获 ---
cleanup() {
    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        echo ""
        log_error "Installation failed on line ${1:-unknown}"
        echo ""
        log_warn "Common causes:"
        log_detail "1. Network/proxy not working in terminal"
        log_detail "2. Node.js version < 18"
        log_detail "3. Missing build tools (make/g++)"
        log_detail "4. Insufficient disk space or memory"
        echo ""
        log_info "Check README.md -> Troubleshooting for solutions"
    fi
}
trap 'cleanup $LINENO' EXIT

# --- 工具函数 ---
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

get_node_version() {
    node -v | sed 's/v//'
}

compare_versions() {
    # Returns 0 if $1 >= $2
    [ "$(printf '%s\n' "$1" "$2" | sort -V | head -n1)" = "$2" ]
}

# --- 0. 网络连通性检查 (Network Check) ---
log_step "Step 0/5: Checking Network Connectivity..."

NETWORK_OK=false
PROXY_DETECTED=""

# 检测代理环境变量
if [ -n "${https_proxy:-}" ] || [ -n "${HTTPS_PROXY:-}" ] || [ -n "${http_proxy:-}" ] || [ -n "${HTTP_PROXY:-}" ]; then
    PROXY_DETECTED="${https_proxy:-${HTTPS_PROXY:-${http_proxy:-${HTTP_PROXY:-}}}}"
    log_info "Proxy detected: $PROXY_DETECTED"
fi

# 测试网络连接
if curl -s --connect-timeout 10 --max-time 15 https://www.google.com >/dev/null 2>&1; then
    log_success "Network: OK (Google reachable)"
    NETWORK_OK=true
elif curl -s --connect-timeout 10 --max-time 15 https://github.com >/dev/null 2>&1; then
    log_success "Network: OK (GitHub reachable)"
    NETWORK_OK=true
elif curl -s --connect-timeout 10 --max-time 15 https://registry.npmjs.org >/dev/null 2>&1; then
    log_success "Network: Partial (NPM reachable, GitHub may be slow)"
    NETWORK_OK=true
else
    log_warn "Network: FAILED"
    log_error "Cannot reach Google, GitHub, or NPM"
    echo ""
    log_warn "Your terminal proxy/VPN is NOT working!"
    log_detail "Current proxy: ${PROXY_DETECTED:-'(none set)'}"
    echo ""
    log_info "Solutions:"
    log_detail "1. Enable your VPN's 'TUN Mode' or 'Global Mode'"
    log_detail "2. Set proxy manually: export https_proxy=http://127.0.0.1:7890"
    log_detail "3. Adjust the port (7890) to match your VPN software"
    echo ""
    
    read -p "Continue anyway? (installation will likely fail) [y/N]: " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_error "Installation aborted"
        exit 1
    fi
    log_warn "Continuing without network - expect failures"
fi

# --- 1. 环境工具检查 (Environment Check) ---
log_step "Step 1/5: Checking Environment..."

# 检查 Git
if ! command_exists git; then
    log_error "Git is not installed"
    log_info "Install: https://git-scm.com/downloads"
    exit 1
fi
log_success "Git: $(git --version | head -1)"

# 检查 Node.js
if ! command_exists node; then
    log_error "Node.js is not installed"
    log_info "Install Node.js 18+ from https://nodejs.org/"
    log_info "Or use nvm: nvm install 18 && nvm use 18"
    exit 1
fi

NODE_VERSION=$(get_node_version)
NODE_MAJOR=$(echo "$NODE_VERSION" | cut -d'.' -f1)

if [ "$NODE_MAJOR" -lt 18 ]; then
    log_error "Node.js $NODE_VERSION is too old. OpenClaw requires Node.js 18+"
    log_info "Current: $NODE_VERSION"
    log_info "Please upgrade: nvm install 18 && nvm use 18"
    exit 1
fi
log_success "Node.js: $NODE_VERSION ✓"

# 检查 Python (node-gyp 需要)
if command_exists python3; then
    log_success "Python3: $(python3 --version)"
elif command_exists python; then
    log_success "Python: $(python --version)"
else
    log_warn "Python not found - may cause build issues with native modules"
fi

# 检查 C++ 编译器
if command_exists g++ || command_exists clang++; then
    log_success "C++ compiler: $(g++ --version 2>/dev/null | head -1 || clang++ --version 2>/dev/null | head -1)"
else
    log_warn "C++ compiler not found"
    log_warn "Install build tools to avoid native module errors"
    log_detail "macOS: xcode-select --install"
    log_detail "Ubuntu: sudo apt-get install build-essential"
fi

# 检查 pnpm
if ! command_exists pnpm; then
    log_warn "pnpm not found. Installing..."
    if npm install -g pnpm 2>/dev/null; then
        log_success "pnpm installed successfully"
    else
        log_error "Failed to install pnpm"
        log_info "Try manually: sudo npm install -g pnpm"
        exit 1
    fi
else
    log_success "pnpm: $(pnpm --version)"
fi

# --- 2. 源码获取 (Source Acquisition) ---
log_step "Step 2/5: Fetching OpenClaw Source Code..."

# 确定目标目录
TARGET_DIR="${1:-./openclaw}"
TARGET_DIR="$(cd "$(dirname "$TARGET_DIR")" && pwd)/$(basename "$TARGET_DIR")"

log_info "Target directory: $TARGET_DIR"

if [ -d "$TARGET_DIR" ]; then
    if [ -d "$TARGET_DIR/.git" ]; then
        log_warn "Directory exists and is a git repo. Updating..."
        cd "$TARGET_DIR"
        
        # 保存当前的 .env 文件
        if [ -f ".env" ]; then
            cp ".env" ".env.backup.$(date +%Y%m%d%H%M%S)"
            log_info "Backed up existing .env file"
        fi
        
        # 拉取最新代码
        if ! git pull; then
            log_error "Failed to update repository"
            log_info "Try: git stash && git pull"
            exit 1
        fi
    else
        log_error "Directory '$TARGET_DIR' exists but is NOT a git repository"
        log_info "Remove it first: rm -rf '$TARGET_DIR'"
        exit 1
    fi
else
    log_info "Cloning OpenClaw repository..."
    if ! git clone https://github.com/openclaw/openclaw.git "$TARGET_DIR"; then
        log_error "Failed to clone repository"
        log_warn "Network issue? Check your proxy settings"
        exit 1
    fi
    cd "$TARGET_DIR"
fi

log_success "Source code ready at: $TARGET_DIR"

# --- 3. 依赖安装 (Dependency Installation) ---
log_step "Step 3/5: Installing Dependencies..."

# 设置 npm 镜像（可选，针对中国用户）
if [ "${USE_NPM_MIRROR:-false}" = "true" ]; then
    log_info "Using npm mirror: https://registry.npmmirror.com"
    npm config set registry https://registry.npmmirror.com
fi

# 首次安装尝试
log_info "Running pnpm install (this may take several minutes)..."

if pnpm install; then
    log_success "Dependencies installed"
else
    log_warn "Initial install failed. Attempting recovery..."
    
    # 清理缓存重试
    log_info "Cleaning node_modules and lockfile..."
    rm -rf node_modules pnpm-lock.yaml
    
    # 设置镜像后重试
    log_info "Retrying with npm mirror..."
    npm config set registry https://registry.npmmirror.com
    
    if pnpm install; then
        log_success "Dependencies installed (with mirror)"
    else
        log_error "Failed to install dependencies after retry"
        log_warn "Possible causes:"
        log_detail "1. Network instability"
        log_detail "2. Package version conflicts"
        log_detail "3. Native module compilation issues"
        exit 1
    fi
fi

# --- 4. 构建项目 (Build Project) ---
log_step "Step 4/5: Building Project..."

# 防止 OOM 的 Node 内存设置
export NODE_OPTIONS="--max-old-space-size=4096"
log_info "Node memory limit set to 4GB"

# 构建 UI
log_info "Building UI..."
if pnpm ui:build; then
    log_success "UI build complete"
else
    log_error "UI build failed"
    log_warn "Try increasing memory: export NODE_OPTIONS='--max-old-space-size=8192'"
    exit 1
fi

# 构建 Core
log_info "Building Core..."
if npm run build; then
    log_success "Core build complete"
else
    log_error "Core build failed"
    exit 1
fi

# --- 5. 配置引导 (Configuration) ---
log_step "Step 5/5: Finalizing Setup..."

# 创建 .env 文件
if [ ! -f ".env" ]; then
    if [ -f ".env.example" ]; then
        cp .env.example .env
        log_success "Created .env from template"
    else
        log_warn ".env.example not found. You'll need to create .env manually"
    fi
else
    log_info ".env already exists (not modified)"
fi

# 移除错误捕获（成功完成）
trap - EXIT

# --- 完成信息 (Completion Message) ---
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║          ✅ OPENCLAW INSTALLATION COMPLETE!                  ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
echo ""
log_info "Installation directory: $TARGET_DIR"
echo ""
log_step "NEXT STEPS:"
echo ""
log_detail "1. Configure your environment:"
echo "   cd $TARGET_DIR"
echo "   nano .env"
echo ""
log_detail "2. Add your credentials to .env:"
echo "   - LLM_API_KEY (OpenAI/Anthropic/Moonshot/DeepSeek)"
echo "   - TELEGRAM_BOT_TOKEN (from @BotFather)"
echo "   - TELEGRAM_CHAT_ID (from @userinfobot)"
echo ""
log_detail "3. Start OpenClaw:"
echo "   npm start"
echo ""
log_detail "4. Open in browser: http://localhost:18790"
echo ""
echo -e "${CYAN}══════════════════════════════════════════════════════════════${NC}"
log_info "Need help? Visit: https://docs.openclaw.ai/"
echo -e "${CYAN}══════════════════════════════════════════════════════════════${NC}"
echo ""
