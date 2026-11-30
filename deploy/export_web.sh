#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "\${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="4.7.2"
RELEASE="\${VERSION}-stable"
TMP="$(mktemp -d)"
cleanup() { rm -f "$ROOT/config/api_config.cfg"; rm -rf "$TMP"; }
trap cleanup EXIT
mkdir -p "$ROOT/config" "$ROOT/web"
API_ORIGIN="${GAME_API_BASE_URL:-https://banana-zombie-dash.pages.dev}"
case "$API_ORIGIN" in
  https://*) ;;
  *) echo "GAME_API_BASE_URL must start with https://" >&2; exit 1 ;;
esac
cat > "$ROOT/config/api_config.cfg" <<EOF
[api]
base_url="${API_ORIGIN%/}"
EOF
BASE="https://github.com/godotengine/godot/releases/download/\${RELEASE}"
curl --fail --location --silent --show-error "$BASE/Godot_v\${VERSION}-stable_linux.x86_64.zip" -o "$TMP/godot.zip"
curl --fail --location --silent --show-error "$BASE/Godot_v\${VERSION}-stable_export_templates.tpz" -o "$TMP/templates.tpz"
unzip -q "$TMP/godot.zip" -d "$TMP/editor"
BIN="$TMP/editor/Godot_v\${VERSION}-stable_linux.x86_64"
chmod +x "$BIN"
mkdir -p "$TMP/template-files" "$HOME/.local/share/godot/export_templates"
unzip -q "$TMP/templates.tpz" -d "$TMP/template-files"
if [[ -d "$TMP/template-files/templates/\${VERSION}.stable" ]]; then
  cp -a "$TMP/template-files/templates/\${VERSION}.stable" "$HOME/.local/share/godot/export_templates/"
elif [[ -d "$TMP/template-files/\${VERSION}.stable" ]]; then
  cp -a "$TMP/template-files/\${VERSION}.stable" "$HOME/.local/share/godot/export_templates/"
else
  echo "Godot \${VERSION} export templates not found." >&2
  exit 1
fi
rm -rf "$ROOT/web"
mkdir -p "$ROOT/web"
cd "$ROOT"
"$BIN" --headless --path "$ROOT" --editor --import
"$BIN" --headless --path "$ROOT" --export-release "Web" "$ROOT/web/index.html"
test -s "$ROOT/web/index.html"
echo "Godot Web export complete."
