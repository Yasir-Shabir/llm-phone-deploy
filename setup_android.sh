#!/usr/bin/env bash
# =============================================================================
#  setup_android.sh
#  Full one-shot Android SDK + NDK setup for ExecuTorch LLM deployment.
#  Tested on Ubuntu 22.04 / macOS 13+.
#
#  Usage:
#    bash scripts/setup_android.sh
# =============================================================================

set -euo pipefail

# ── Colour helpers ────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

info()    { echo -e "${CYAN}►${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
warn()    { echo -e "${YELLOW}⚠${RESET}  $*"; }
die()     { echo -e "${RED}✗ ERROR:${RESET} $*" >&2; exit 1; }

echo -e "\n${BOLD}🤖  Android SDK Setup for LLM Mobile Deployment${RESET}\n"

# =============================================================================
# 1. Detect OS
# =============================================================================
OS="$(uname -s)"
info "Detected OS: $OS"

if [[ "$OS" == "Darwin" ]]; then
    CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-mac-11076708_latest.zip"
elif [[ "$OS" == "Linux" ]]; then
    CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
else
    die "Unsupported OS: $OS. Use Linux or macOS."
fi

# =============================================================================
# 2. Check Java 17
# =============================================================================
info "Checking Java version …"

if ! command -v java &>/dev/null; then
    warn "Java not found. Installing OpenJDK 17 …"
    if [[ "$OS" == "Linux" ]]; then
        sudo apt-get update -q && sudo apt-get install -y openjdk-17-jdk
    else
        die "Please install Java 17 manually on macOS:\n  brew install openjdk@17"
    fi
fi

JAVA_VER=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}' | cut -d. -f1)
if [[ "$JAVA_VER" != "17" ]]; then
    warn "Java version is $JAVA_VER — ExecuTorch requires Java 17."
    if [[ "$OS" == "Linux" ]]; then
        info "Installing OpenJDK 17 …"
        sudo apt-get update -q && sudo apt-get install -y openjdk-17-jdk
        export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
        export PATH="$JAVA_HOME/bin:$PATH"
    else
        die "Please switch to Java 17:\n  export JAVA_HOME=\$(/usr/libexec/java_home -v 17)"
    fi
fi

success "Java 17 OK  ($(java -version 2>&1 | head -1))"

# =============================================================================
# 3. Create SDK directory
# =============================================================================
ANDROID_SDK_ROOT="$HOME/android-sdk"
info "Setting up Android SDK at $ANDROID_SDK_ROOT …"
mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
cd "$ANDROID_SDK_ROOT"

# =============================================================================
# 4. Download command-line tools
# =============================================================================
ZIP="commandlinetools.zip"
if [[ ! -f "$ZIP" ]]; then
    info "Downloading Android command-line tools …"
    if command -v wget &>/dev/null; then
        wget -q --show-progress "$CMDLINE_TOOLS_URL" -O "$ZIP"
    else
        curl -L --progress-bar "$CMDLINE_TOOLS_URL" -o "$ZIP"
    fi
    success "Downloaded command-line tools."
else
    info "Zip already present — skipping download."
fi

# =============================================================================
# 5. Extract and fix directory layout
# =============================================================================
info "Extracting …"
unzip -q -o "$ZIP" -d cmdline-tools

# SDK requires: cmdline-tools/latest/bin/sdkmanager
if [[ -d "cmdline-tools/cmdline-tools" ]]; then
    mv cmdline-tools/cmdline-tools cmdline-tools/latest
    success "Fixed SDK directory structure."
fi

# =============================================================================
# 6. Write environment variables to shell rc files
# =============================================================================
ENV_BLOCK="
# ── Android SDK (added by setup_android.sh) ──────────────────
export ANDROID_HOME=\"$ANDROID_SDK_ROOT\"
export ANDROID_SDK_ROOT=\"$ANDROID_SDK_ROOT\"
export PATH=\"\$ANDROID_HOME/cmdline-tools/latest/bin:\$PATH\"
export PATH=\"\$ANDROID_HOME/platform-tools:\$PATH\"
export ANDROID_NDK=\"\$ANDROID_HOME/ndk/25.0.8775105\"
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH=\"\$JAVA_HOME/bin:\$PATH\"
# ─────────────────────────────────────────────────────────────
"

for RC in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [[ -f "$RC" ]]; then
        if ! grep -q "Android SDK (added by setup_android.sh)" "$RC"; then
            echo "$ENV_BLOCK" >> "$RC"
            success "Added env vars to $RC"
        else
            info "Env vars already present in $RC — skipping."
        fi
    fi
done

# Apply for current session
export ANDROID_HOME="$ANDROID_SDK_ROOT"
export ANDROID_SDK_ROOT="$ANDROID_SDK_ROOT"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
export PATH="$ANDROID_HOME/platform-tools:$PATH"

# =============================================================================
# 7. Accept SDK licenses
# =============================================================================
info "Accepting SDK licenses …"
yes | sdkmanager --sdk_root="$ANDROID_SDK_ROOT" --licenses > /dev/null 2>&1 || true
success "Licenses accepted."

# =============================================================================
# 8. Install SDK components
# =============================================================================
info "Installing platforms;android-34, platform-tools, build-tools;34.0.0, ndk;25.0.8775105 …"
sdkmanager --sdk_root="$ANDROID_SDK_ROOT" \
    "platforms;android-34" \
    "platform-tools" \
    "build-tools;34.0.0" \
    "ndk;25.0.8775105"
success "SDK components installed."

export ANDROID_NDK="$ANDROID_HOME/ndk/25.0.8775105"

# =============================================================================
# 9. Clone executorch-examples
# =============================================================================
cd "$HOME"
if [[ ! -d "executorch-examples" ]]; then
    info "Cloning executorch-examples …"
    git clone https://github.com/meta-pytorch/executorch-examples.git
    success "Cloned executorch-examples."
else
    info "executorch-examples already cloned — pulling latest …"
    git -C executorch-examples pull --quiet
    success "Updated."
fi

# =============================================================================
# 10. Apply known patches
# =============================================================================
MAIN_ACTIVITY="$HOME/executorch-examples/llm/android/LlamaDemo/app/src/main/java/com/example/executorchllamademo/MainActivity.java"

# Patch 1: deprecated getDetailedError()
if [[ -f "$MAIN_ACTIVITY" ]]; then
    if grep -q "getDetailedError()" "$MAIN_ACTIVITY"; then
        sed -i 's/e.getDetailedError()/e.getMessage()/g' "$MAIN_ACTIVITY"
        success "Patched deprecated getDetailedError() → getMessage()."
    else
        info "No getDetailedError() patch needed."
    fi
fi

# Patch 2: local.properties
LOCAL_PROPS="$HOME/executorch-examples/llm/android/LlamaDemo/local.properties"
echo "sdk.dir=$ANDROID_SDK_ROOT" > "$LOCAL_PROPS"
success "Wrote local.properties with sdk.dir."

# =============================================================================
# 11. Summary
# =============================================================================
echo ""
echo -e "${BOLD}${GREEN}✅  Setup Complete!${RESET}"
echo ""
echo "  ANDROID_HOME : $ANDROID_HOME"
echo "  ANDROID_NDK  : $ANDROID_NDK"
echo "  executorch-examples : $HOME/executorch-examples"
echo ""
echo -e "  Next step → ${BOLD}bash scripts/deploy_android.sh <model.pte> <tokenizer.json>${RESET}"
echo ""
warn "Restart your terminal (or run: source ~/.bashrc) to load env vars."
