#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
VERSION="4.7.2"
RELEASE="${VERSION}-stable"
TMP="$(mktemp -d)"
CONFIG_FILE="$ROOT/config/api_config.cfg"

cleanup() {
  rm -f "$CONFIG_FILE"
  rm -rf "$TMP"
}
trap cleanup EXIT

API_ORIGIN="${GAME_API_BASE_URL:-https://banana-zombie-dash.pages.dev}"
case "$API_ORIGIN" in
  https://*) ;;
  *) echo "GAME_API_BASE_URL must start with https://" >&2; exit 1 ;;
esac

mkdir -p "$ROOT/config" "$ROOT/web"
cat > "$CONFIG_FILE" <<EOF
[api]
base_url="${API_ORIGIN%/}"
EOF

BASE="https://github.com/godotengine/godot/releases/download/$RELEASE"
GODOT_ZIP="Godot_v${VERSION}-stable_linux.x86_64.zip"
TEMPLATE_TPZ="Godot_v${VERSION}-stable_export_templates.tpz"

echo "Downloading Godot $VERSION and Web export templates..."
curl --fail --location --silent --show-error "$BASE/$GODOT_ZIP" -o "$TMP/godot.zip"
curl --fail --location --silent --show-error "$BASE/$TEMPLATE_TPZ" -o "$TMP/templates.tpz"

mkdir -p "$TMP/editor" "$TMP/template-files" "$HOME/.local/share/godot/export_templates"
unzip -q "$TMP/godot.zip" -d "$TMP/editor"
GODOT_BIN="$TMP/editor/Godot_v${VERSION}-stable_linux.x86_64"
if [[ ! -f "$GODOT_BIN" ]]; then
  echo "Godot editor binary was not found in the downloaded archive." >&2
  exit 1
fi
chmod +x "$GODOT_BIN"

unzip -q "$TMP/templates.tpz" -d "$TMP/template-files"
TEMPLATE_DIR="$TMP/template-files/templates/${VERSION}.stable"
if [[ ! -d "$TEMPLATE_DIR" ]]; then
  TEMPLATE_DIR="$TMP/template-files/${VERSION}.stable"
fi
if [[ ! -d "$TEMPLATE_DIR" ]]; then
  echo "Godot $VERSION export templates were not found in the downloaded archive." >&2
  find "$TMP/template-files" -maxdepth 3 -type d -print
  exit 1
fi
cp -a "$TEMPLATE_DIR" "$HOME/.local/share/godot/export_templates/"

rm -rf "$ROOT/web"
mkdir -p "$ROOT/web"
cd "$ROOT"

echo "Importing Godot project resources..."
"$GODOT_BIN" --headless --path "$ROOT" --editor --import

echo "Exporting the Web preset..."
"$GODOT_BIN" --headless --path "$ROOT" --export-release "Web" "$ROOT/web/index.html"

if [[ ! -s "$ROOT/web/index.html" ]]; then
  echo "Godot did not create web/index.html. Check export_presets.cfg and the import/export logs." >&2
  exit 1
fi

echo "Godot Web export complete."
