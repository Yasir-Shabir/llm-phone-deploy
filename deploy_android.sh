#!/usr/bin/env bash
# =============================================================================
#  deploy_android.sh
#  Build the ExecuTorch LlamaDemo APK, install it on a connected Android
#  device, then push your .pte model + tokenizer files via ADB.
#
#  Prerequisites:
#    1. Run scripts/setup_android.sh first (or set up SDK manually)
#    2. Enable USB Debugging on your phone
#    3. Connect phone via USB or Wireless ADB
#
#  Usage:
#    bash scripts/deploy_android.sh <path/to/model.pte> <path/to/tokenizer.json>
#
#  Example:
#    bash scripts/deploy_android.sh qwen3_0.6B_model.pte phone_model/tokenizer.json
# =============================================================================

set -euo pipefail

# ── Colour helpers ────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
CYAN='\033[0;36m'; BOLD='\033[1m'; RESET='\033[0m'

info()    { echo -e "${CYAN}►${RESET} $*"; }
success() { echo -e "${GREEN}✓${RESET} $*"; }
warn()    { echo -e "${YELLOW}⚠${RESET}  $*"; }
die()     { echo -e "${RED}✗ ERROR:${RESET} $*" >&2; exit 1; }

# ── Arguments ─────────────────────────────────────────────────────────────────
MODEL_PTE="${1:-}"
TOKENIZER="${2:-}"

echo -e "\n${BOLD}🤖  Android Deployment — ExecuTorch LLM${RESET}\n"

if [[ -z "$MODEL_PTE" || -z "$TOKENIZER" ]]; then
    die "Usage: bash scripts/deploy_android.sh <model.pte> <tokenizer.json>\n\n  Example:\n    bash scripts/deploy_android.sh qwen3_0.6B_model.pte phone_model/tokenizer.json"
fi

[[ -f "$MODEL_PTE" ]]  || die "Model file not found: $MODEL_PTE"
[[ -f "$TOKENIZER" ]]  || die "Tokenizer file not found: $TOKENIZER"

MODEL_SIZE_MB=$(du -m "$MODEL_PTE" | cut -f1)
info "Model   : $MODEL_PTE  (${MODEL_SIZE_MB} MB)"
info "Tokenizer: $TOKENIZER"

# =============================================================================
# 1. Environment checks
# =============================================================================
info "Checking environment …"

command -v adb       &>/dev/null || die "adb not found. Run setup_android.sh first."
command -v java      &>/dev/null || die "java not found. Run setup_android.sh first."

JAVA_VER=$(java -version 2>&1 | awk -F '"' '/version/ {print $2}' | cut -d. -f1)
[[ "$JAVA_VER" == "17" ]] || die "Java 17 required (found: $JAVA_VER). Export JAVA_HOME=/path/to/java17."

[[ -n "${ANDROID_HOME:-}" ]] || die "ANDROID_HOME not set. Run setup_android.sh or source ~/.bashrc."
[[ -d "$HOME/executorch-examples" ]] || die "executorch-examples not found. Run setup_android.sh first."

success "Environment OK."

# =============================================================================
# 2. Check ADB device
# =============================================================================
info "Checking for connected Android device …"
ADB_DEVICES=$(adb devices | grep -v "List of" | grep "device$" | wc -l | tr -d ' ')

if [[ "$ADB_DEVICES" -eq 0 ]]; then
    die "No Android device found via ADB.\n\n  • Connect your phone via USB and enable USB Debugging.\n  • Or connect wirelessly: adb connect <phone-ip>:5555\n  • Then allow the RSA key prompt on your phone."
fi

success "Found $ADB_DEVICES connected device(s)."
adb devices | grep -v "List of"

# =============================================================================
# 3. Build the APK
# =============================================================================
LLAMA_DEMO_DIR="$HOME/executorch-examples/llm/android/LlamaDemo"
APK_PATH="$LLAMA_DEMO_DIR/app/build/outputs/apk/debug/app-debug.apk"

cd "$LLAMA_DEMO_DIR"

info "Building LlamaDemo APK (first run may take 5–10 min) …"
export JAVA_HOME=${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk-amd64}
export PATH="$JAVA_HOME/bin:$PATH"

./gradlew :app:assembleDebug 2>&1 | tail -20

[[ -f "$APK_PATH" ]] || die "APK not found after build. Check Gradle output above."
APK_SIZE=$(du -m "$APK_PATH" | cut -f1)
success "APK built: $APK_PATH  (${APK_SIZE} MB)"

# =============================================================================
# 4. Install APK on device
# =============================================================================
info "Installing APK on device …"
adb install -r "$APK_PATH"
success "APK installed!"

# =============================================================================
# 5. Create on-device directory
# =============================================================================
ON_DEVICE_DIR="/data/local/tmp/llama"
info "Creating on-device directory: $ON_DEVICE_DIR"

adb shell mkdir -p "$ON_DEVICE_DIR"
adb shell chmod 777 "$ON_DEVICE_DIR"
success "Directory created and writable."

# =============================================================================
# 6. Push model files
# =============================================================================
MODEL_FILENAME=$(basename "$MODEL_PTE")
TOKENIZER_FILENAME=$(basename "$TOKENIZER")

info "Pushing tokenizer ($(du -m "$TOKENIZER" | cut -f1) MB) …"
adb push "$TOKENIZER" "$ON_DEVICE_DIR/$TOKENIZER_FILENAME"
success "Tokenizer pushed."

info "Pushing model (${MODEL_SIZE_MB} MB) — this may take several minutes …"
adb push "$MODEL_PTE" "$ON_DEVICE_DIR/$MODEL_FILENAME"
success "Model pushed!"

# =============================================================================
# 7. Verify files on device
# =============================================================================
info "Verifying files on device …"
adb shell ls -lh "$ON_DEVICE_DIR"

# =============================================================================
# 8. Summary
# =============================================================================
echo ""
echo -e "${BOLD}${GREEN}✅  Deployment Complete!${RESET}"
echo ""
echo "  Files are in: $ON_DEVICE_DIR"
echo "  Model  : $MODEL_FILENAME"
echo "  Tokenizer: $TOKENIZER_FILENAME"
echo ""
echo "  Next steps on your phone:"
echo "  1. Open the 'LlamaDemo' app"
echo "  2. Tap the ⚙️  gear icon (Settings)"
echo "  3. Tap the arrow next to 'Model' and select: $MODEL_FILENAME"
echo "  4. Tap the arrow next to 'Tokenizer' and select: $TOKENIZER_FILENAME"
echo "  5. Select model type (e.g., Qwen3)"
echo "  6. Tap 'Load Model'"
echo "  7. Start chatting! 🎉"
echo ""
