#!/usr/bin/env bash
# Exports the web build (the "Web" preset in export_presets.cfg) to web/,
# ready to commit; pushing it to main deploys it to the website
# (.github/workflows/deploy-web.yml).
#
#   tools/export_web.sh            # uses `godot` on the PATH, or $GODOT
#
# Needs Godot's export templates for this version (in the editor: Editor >
# Manage Export Templates; only the web ones are used). The build is
# single-threaded, so it runs on any web host with no special headers; the
# host should serve .wasm files as application/wasm (most do).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p web
rm -f web/index.*
touch web/.gdignore  # Godot leaves the build alone (no importing its images)
"$GODOT" --headless --export-release "Web" web/index.html
ls -la web/
