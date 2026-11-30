#!/usr/bin/env bash
set -euo pipefail

# Cloudflare Pages runs this script from the repository root to build the Godot Web export.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_DIR="$REPO_ROOT"
GODOT_VERSION="4.7.2"
GODOT_RELEASE="4.7.2-stable"
GODOT_ZIP="Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
TEMPLATE_TPZ="Godot_v${GODOT_VERSION}-stable_export_templates.tpz"
TMP_DIR="$(mktemp -d)"
CONFIG_FILE="$PROJECT_DIR/config/api_config.cfg"

cleanup() {
  rm -f "$CONFIG_FILE"
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

if [[ -z "${GAME_API_BASE_URL:-}" ]]; then
  echo "ERROR: Set GAME_API_BASE_URL to the public HTTPS URL of the Banana Zombie Dash API."
  exit 1
fi
case "$GAME_API_BASE_URL" in
  https://*) ;;
  *) echo "ERROR: GAME_API_BASE_URL must start with https://"; exit 1 ;;
esac

mkdir -p "$PROJECT_DIR/config" "$PROJECT_DIR/web"
printf '[api]\nbase_url="%s"\n' "${GAME_API_BASE_URL%/}" > "$CONFIG_FILE"

GODOT_BASE="https://github.com/godotengine/godot/releases/download/${GODOT_RELEASE}"
echo "Downloading Godot ${GODOT_VERSION} editor and Web export templates..."
curl --fail --location --silent --show-error "$GODOT_BASE/$GODOT_ZIP" -o "$TMP_DIR/godot.zip"
curl --fail --location --silent --show-error "$GODOT_BASE/$TEMPLATE_TPZ" -o "$TMP_DIR/templates.tpz"

unzip -q "$TMP_DIR/godot.zip" -d "$TMP_DIR/editor"
GODOT_BIN="$TMP_DIR/editor/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
if [[ ! -x "$GODOT_BIN" ]]; then
  echo "ERROR: Godot editor executable was not found in the downloaded archive."
  exit 1
fi
chmod +x "$GODOT_BIN"

TEMPLATE_EXTRACT="$TMP_DIR/template-files"
TEMPLATE_ROOT="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.stable"
mkdir -p "$TEMPLATE_EXTRACT" "$TEMPLATE_ROOT"
unzip -q "$TMP_DIR/templates.tpz" -d "$TEMPLATE_EXTRACT"
if [[ ! -d "$TEMPLATE_EXTRACT/templates" ]]; then
  echo "ERROR: The Godot TPZ archive does not contain its expected templates/ folder."
  find "$TEMPLATE_EXTRACT" -maxdepth 3 -print
  exit 1
fi
# A TPZ archive's inner templates/ files belong directly inside the versioned
# export_templates/<version>.stable directory expected by Godot.
cp -a "$TEMPLATE_EXTRACT/templates/." "$TEMPLATE_ROOT/"
if ! find "$TEMPLATE_ROOT" -maxdepth 1 -type f -print -quit | grep -q .; then
  echo "ERROR: No export template files were installed in $TEMPLATE_ROOT."
  exit 1
fi

rm -rf "$PROJECT_DIR/web"
mkdir -p "$PROJECT_DIR/web"
cd "$PROJECT_DIR"
echo "Importing Godot project resources..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --editor --import
echo "Exporting Web preset to web/index.html..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$PROJECT_DIR/web/index.html"

if [[ ! -s "$PROJECT_DIR/web/index.html" ]]; then
  echo "ERROR: Godot did not create web/index.html. Check export_presets.cfg and export logs."
  exit 1
fi
echo "Godot Web export completed successfully."
