#!/bin/bash
#
# Headless release export for Nebulon Strike (Godot 4.6.3).
# Uses export_presets.cfg — no editor UI required.
#
# Usage:
#   ./export.sh              # → build/windows/NebulonStrike.exe + build/linux/NebulonStrike.x86_64
#   ./export.sh windows      # Windows .exe only
#   ./export.sh linux        # Linux binary only
#   ./export.sh --debug      # debug export (keeps debug menu)
#   ./export.sh --help
#
# Override binary: GODOT_PATH=/path/to/Godot ./export.sh

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -f "$PROJECT_DIR/local.env" ] && . "$PROJECT_DIR/local.env"
GODOT_PATH="${GODOT_PATH:-$PROJECT_DIR/../godot/Godot_v4.6.3-stable_linux.x86_64}"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates/4.6.3.stable"
TEMPLATE_VERSION="4.6.3.stable"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() { echo -e "${YELLOW}[export]${NC} $1"; }
print_success() { echo -e "${GREEN}[export]${NC} $1"; }
print_error() { echo -e "${RED}[export]${NC} $1"; }

DEBUG=false
EXPORT_FLAG="--export-release"

usage() {
	cat <<'EOF'
Usage: ./export.sh [target] [--debug] [--help]

  Targets:
    (none)    Windows + Linux  (default)
    windows   Windows Desktop → build/windows/NebulonStrike.exe
    linux     Linux           → build/linux/NebulonStrike.x86_64
    all       Same as default

  --debug   Use --export-debug (debug menu / OS.is_debug_build true)
  --help    This help

Environment:
  GODOT_PATH   Godot 4.6.3 binary (default: ../godot/… — see local.env.example)

Templates must be installed for 4.6.3.stable — see docs/EXPORT.md
  Editor → Manage Export Templates…  or  unpack .tpz under:
  ~/.local/share/godot/export_templates/4.6.3.stable/
EOF
}

TARGETS=()

while [[ $# -gt 0 ]]; do
	case "$1" in
		--debug)
			DEBUG=true
			EXPORT_FLAG="--export-debug"
			shift
			;;
		--help|-h)
			usage
			exit 0
			;;
		web|html|html5)
			print_error "Web export was removed. Ship Windows .exe / Linux binary only (./export.sh)."
			exit 1
			;;
		windows)
			TARGETS+=("windows")
			shift
			;;
		linux)
			TARGETS+=("linux")
			shift
			;;
		all)
			TARGETS=("windows" "linux")
			shift
			;;
		*)
			print_error "Unknown argument: $1"
			usage
			exit 1
			;;
	esac
done

if [[ ${#TARGETS[@]} -eq 0 ]]; then
	TARGETS=("windows" "linux")
fi

if [[ ! -f "$GODOT_PATH" ]]; then
	print_error "Godot binary not found: $GODOT_PATH"
	echo "Set GODOT_PATH or edit the default at the top of export.sh"
	exit 1
fi
chmod +x "$GODOT_PATH" 2>/dev/null || true

if [[ ! -f "$PROJECT_DIR/export_presets.cfg" ]]; then
	print_error "export_presets.cfg missing — open Project → Export once in the editor to create presets."
	exit 1
fi

templates_ok() {
	local platform="$1"
	case "$platform" in
		windows)
			[[ -f "$TEMPLATE_DIR/windows_release_x86_64.exe" || -f "$TEMPLATE_DIR/windows_debug_x86_64.exe" ]]
			;;
		linux)
			[[ -f "$TEMPLATE_DIR/linux_release.x86_64" || -f "$TEMPLATE_DIR/linux_debug.x86_64" ]]
			;;
	esac
}

install_templates() {
	local tpz_url="https://github.com/godotengine/godot/releases/download/4.6.3-stable/Godot_v4.6.3-stable_export_templates.tpz"
	local tpz="/tmp/Godot_v4.6.3-stable_export_templates.tpz"
	local extract="/tmp/godot_templates_extract_$$"
	print_info "Export templates missing — downloading 4.6.3.stable (~1.2 GB)…"
	print_info "  $tpz_url"
	if ! command -v curl >/dev/null 2>&1; then
		print_error "curl not found; install curl or download templates manually (docs/EXPORT.md)."
		return 1
	fi
	if ! curl -fL --continue-at - --retry 5 --retry-delay 3 -o "$tpz" "$tpz_url"; then
		print_error "Template download failed."
		return 1
	fi
	if ! command -v unzip >/dev/null 2>&1; then
		print_error "unzip not found; install unzip or use Editor → Manage Export Templates."
		return 1
	fi
	rm -rf "$extract"
	mkdir -p "$extract"
	print_info "Unpacking templates…"
	if ! unzip -q -o "$tpz" -d "$extract"; then
		print_error "Failed to unzip $tpz"
		rm -rf "$extract"
		return 1
	fi
	if [[ ! -d "$extract/templates" ]]; then
		print_error "TPZ layout unexpected (no templates/ folder)."
		rm -rf "$extract"
		return 1
	fi
	mkdir -p "$(dirname "$TEMPLATE_DIR")"
	rm -rf "$TEMPLATE_DIR"
	mv "$extract/templates" "$TEMPLATE_DIR"
	rm -rf "$extract"
	print_success "Templates installed → $TEMPLATE_DIR"
}

for target in "${TARGETS[@]}"; do
	if ! templates_ok "$target"; then
		if ! install_templates; then
			print_error "Could not install templates at:"
			echo "  $TEMPLATE_DIR"
			echo "See docs/EXPORT.md"
			exit 1
		fi
		break # full tpz carries every platform — one install covers all targets
	fi
done
for target in "${TARGETS[@]}"; do
	if ! templates_ok "$target"; then
		print_error "Templates for $target incomplete under $TEMPLATE_DIR"
		exit 1
	fi
done

MODE_LABEL="release"
if $DEBUG; then
	MODE_LABEL="debug"
fi

print_info "Godot: $GODOT_PATH"
print_info "Project: $PROJECT_DIR"
print_info "Templates: $TEMPLATE_DIR ($TEMPLATE_VERSION)"
print_info "Targets: ${TARGETS[*]} ($MODE_LABEL)"
echo ""

FAILED=0
for target in "${TARGETS[@]}"; do
	case "$target" in
		windows)
			PRESET="Windows Desktop"
			OUT_PATH="build/windows/NebulonStrike.exe"
			;;
		linux)
			PRESET="Linux Desktop"
			OUT_PATH="build/linux/NebulonStrike.x86_64"
			;;
	esac

	mkdir -p "$PROJECT_DIR/$(dirname "$OUT_PATH")"
	print_info "Exporting [$MODE_LABEL] preset \"$PRESET\" → $OUT_PATH"
	set +e
	"$GODOT_PATH" --headless --path "$PROJECT_DIR" \
		$EXPORT_FLAG "$PRESET" "$PROJECT_DIR/$OUT_PATH"
	code=$?
	set -e

	if [[ $code -ne 0 ]]; then
		print_error "Export failed for $target (exit $code)"
		echo "Common causes: missing templates for this Godot build, broken preset path,"
		echo "or first-time import still needed (open project once in the editor)."
		FAILED=$code
		continue
	fi

	if [[ ! -e "$PROJECT_DIR/$OUT_PATH" ]]; then
		print_error "Export reported success but output missing: $OUT_PATH"
		FAILED=1
		continue
	fi

	if [[ "$target" == "linux" ]]; then
		chmod +x "$PROJECT_DIR/$OUT_PATH"
	fi

	print_success "OK → $PROJECT_DIR/$OUT_PATH"
done

if [[ $FAILED -ne 0 ]]; then
	exit $FAILED
fi

echo ""
print_success "Done."
for target in "${TARGETS[@]}"; do
	case "$target" in
		windows) echo "  Windows:    $PROJECT_DIR/build/windows/NebulonStrike.exe" ;;
		linux)   echo "  Linux:      $PROJECT_DIR/build/linux/NebulonStrike.x86_64" ;;
	esac
done
