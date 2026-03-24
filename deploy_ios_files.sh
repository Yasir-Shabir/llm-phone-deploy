#!/usr/bin/env bash
# =============================================================================
#  deploy_ios_files.sh
#  Copy your .pte model and tokenizer into the iOS Simulator's file system
#  so the ExecuTorch etLLM demo app can load them.
#
#  Prerequisites:
#    • macOS with Xcode 15+
#    • etLLM app already built and launched in the Simulator at least once
#      (Xcode → Open apple/etLLM.xcodeproj → ▶️ Run on Simulator)
#
#  Usage:
#    bash scripts/deploy_ios_files.sh <path/to/model.pte> <path/to/tokenizer.json>
#
#  Example:
#    bash scripts/deploy_ios_files.sh qwen3_0.6B_model.pte phone_model/tokenizer.json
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
FOLDER_NAME="${3:-Qwen3test}"   # The folder you created in Files app on Simulator

echo -e "\n${BOLD}🍎  iOS Simulator — Model File Deployment${RESET}\n"

if [[ -z "$MODEL_PTE" || -z "$TOKENIZER" ]]; then
    die "Usage: bash scripts/deploy_ios_files.sh <model.pte> <tokenizer.json> [folder_name]\n\n  Example:\n    bash scripts/deploy_ios_files.sh qwen3_0.6B_model.pte phone_model/tokenizer.json Qwen3test"
fi

[[ -f "$MODEL_PTE" ]]  || die "Model file not found: $MODEL_PTE"
[[ -f "$TOKENIZER" ]]  || die "Tokenizer file not found: $TOKENIZER"

MODEL_SIZE_MB=$(du -m "$MODEL_PTE" | cut -f1)
info "Model    : $MODEL_PTE  (${MODEL_SIZE_MB} MB)"
info "Tokenizer: $TOKENIZER"
info "Folder   : $FOLDER_NAME  (inside iOS Simulator Files app)"

# =============================================================================
# 1. OS check
# =============================================================================
[[ "$(uname -s)" == "Darwin" ]] || die "This script requires macOS."
command -v xcrun &>/dev/null || die "Xcode not found. Install Xcode 15+ from the Mac App Store."

# =============================================================================
# 2. Find running simulator
# =============================================================================
info "Looking for a booted iOS Simulator …"

SIM_DIR=$(xcrun simctl get_app_container booted com.apple.DocumentsApp 2>/dev/null | head -1 || true)

# Fallback: find the Qwen3test folder directly
info "Searching for '$FOLDER_NAME' folder in Simulator storage …"
DEST_DIR=$(find "$HOME/Library/Developer/CoreSimulator/Devices" \
    -type d -iname "$FOLDER_NAME" 2>/dev/null | head -1 || true)

if [[ -z "$DEST_DIR" ]]; then
    echo ""
    warn "Could not find '$FOLDER_NAME' folder in the Simulator."
    echo ""
    echo "  Please follow these steps in the Simulator first:"
    echo "  1. Boot the Simulator in Xcode (▶️ Run etLLM app)"
    echo "  2. Press the Home button on the Simulator"
    echo "  3. Open the 'Files' app → Browse → On My iPhone"
    echo "  4. Tap ••• → New Folder → name it: $FOLDER_NAME"
    echo "  5. Re-run this script."
    echo ""
    # Offer to show all simulator device dirs
    info "Available Simulator Devices:"
    find "$HOME/Library/Developer/CoreSimulator/Devices" -maxdepth 1 -type d | head -10
    die "Stopping — create the folder in the Simulator first."
fi

success "Found destination: $DEST_DIR"

# =============================================================================
# 3. Copy files
# =============================================================================
MODEL_DEST="$DEST_DIR/qwen3_model.pte"
TOKENIZER_DEST="$DEST_DIR/tokenizer.json"

info "Copying tokenizer …"
cp "$TOKENIZER" "$TOKENIZER_DEST"
success "Tokenizer copied."

info "Copying model (${MODEL_SIZE_MB} MB) — please wait …"
cp "$MODEL_PTE" "$MODEL_DEST"
success "Model copied."

# =============================================================================
# 4. Verify
# =============================================================================
info "Contents of $FOLDER_NAME:"
ls -lh "$DEST_DIR"

# =============================================================================
# 5. Summary
# =============================================================================
echo ""
echo -e "${BOLD}${GREEN}✅  Files Ready in iOS Simulator!${RESET}"
echo ""
echo "  Destination : $DEST_DIR"
echo "  Model file  : qwen3_model.pte"
echo "  Tokenizer   : tokenizer.json"
echo ""
echo "  Next steps in the Simulator:"
echo "  1. Switch back to the etLLM app"
echo "  2. Tap 'Load Model'"
echo "  3. Navigate to Files → On My iPhone → $FOLDER_NAME"
echo "  4. Select qwen3_model.pte"
echo "  5. Select tokenizer.json"
echo "  6. Start chatting! 🎉"
echo ""
echo -e "  ${YELLOW}For physical iPhone:${RESET} Use Finder → select your iPhone → Files tab → etLLM folder"
echo "  Drag and drop your .pte and tokenizer.json into it."
echo ""
