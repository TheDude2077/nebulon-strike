#!/bin/bash
#
# Fast Godot validation script for the runner-game project.
# This script is designed to always exit cleanly after validation.
#
# Usage:
#   ./check.sh                 # Normal validation
#   ./check.sh --clean         # Clean cache first, then validate
#   ./check.sh --help
#
# It will never leave a hanging process. Uses timeout for safety.

set -e

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$PROJECT_DIR/local.env" ] && . "$PROJECT_DIR/local.env"
GODOT_PATH="${GODOT_PATH:-$PROJECT_DIR/../godot/Godot_v4.6.3-stable_linux.x86_64}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() { echo -e "${YELLOW}[check]${NC} $1"; }
print_success() { echo -e "${GREEN}[check]${NC} $1"; }
print_error() { echo -e "${RED}[check]${NC} $1"; }

CLEAN_CACHE=false
TIMEOUT=25

# Parse arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --clean)
            CLEAN_CACHE=true
            shift
            ;;
        --timeout)
            TIMEOUT="$2"
            shift 2
            ;;
        --help|-h)
            echo "Usage: ./check.sh [--clean] [--timeout <seconds>]"
            echo "  --clean           Delete .godot cache before checking"
            echo "  --timeout <sec>   Max time to wait for Godot (default 25s)"
            exit 0
            ;;
        *)
            # Allow first non-flag as custom godot path
            if [[ -z "$CUSTOM_GODOT" ]]; then
                GODOT_PATH="$1"
                CUSTOM_GODOT=1
            fi
            shift
            ;;
    esac
done

# Verify Godot binary
if [ ! -f "$GODOT_PATH" ]; then
    print_error "Godot binary not found at: $GODOT_PATH"
    echo "Edit the GODOT_PATH at the top of this script."
    exit 1
fi

chmod +x "$GODOT_PATH" 2>/dev/null || true

# Clean cache if requested
if [ "$CLEAN_CACHE" = true ]; then
    print_info "Cleaning Godot cache..."
    rm -rf "$PROJECT_DIR/.godot"
    print_success "Cache cleaned"
fi

# Load main scene headless and quit. Captures parse + load errors.
# (Godot 4.6 --check-only can hang; --quit-after is reliable.)
CMD="\"$GODOT_PATH\" --headless --path \"$PROJECT_DIR\" --quit-after 2"

print_info "Running validation (timeout: ${TIMEOUT}s)..."
echo "Command: $CMD"
echo "----------------------------------------"

# Run with timeout so it always returns
set +e
OUTPUT=$(timeout --signal=SIGTERM "${TIMEOUT}s" bash -c "$CMD" 2>&1)
EXIT_CODE=$?
set -e

echo "$OUTPUT"
echo "----------------------------------------"

# Treat script/parse errors in output as failure even if exit code is weird
if echo "$OUTPUT" | grep -qE "SCRIPT ERROR|Parse Error|Failed to load script"; then
    print_error "Validation failed — script errors detected."
    exit 1
fi

if [ $EXIT_CODE -eq 0 ]; then
    print_success "Validation passed! Project loads cleanly."
elif [ $EXIT_CODE -eq 124 ]; then
    print_error "Validation timed out after ${TIMEOUT}s"
    echo "Tip: Try ./check.sh --clean or increase --timeout"
    exit 124
else
    print_error "Validation failed (exit code $EXIT_CODE)"
    echo ""
    echo "Common causes:"
    echo "  - Syntax errors in .gd files"
    echo "  - Using old Godot 3 constants (Control.PRESET_FULL, etc.)"
    echo "  - Missing nodes or broken scene references"
    echo ""
    echo "Open the project in Godot and check the Output panel for exact line numbers."
    exit $EXIT_CODE
fi
