#!/usr/bin/env bash
# Exports the web build (the "Web" preset in export_presets.cfg) to web/,
# ready to commit; pushing it to main deploys it to the website
# (.github/workflows/deploy-web.yml).
#
# Each build bumps the version's last number first (application/config/version
# in project.godot, shown on the title screen: 0.1.00, 0.1.01, ...); commit
# project.godot with the build.
#
#   tools/export_web.sh            # uses `godot` on the PATH, or $GODOT
#   tools/export_web.sh --no-bump  # rebuild the same version
#
# Needs Godot's export templates for this version (in the editor: Editor >
# Manage Export Templates; only the web ones are used). The build is
# single-threaded, so it runs on any web host with no special headers; the
# host should serve .wasm files as application/wasm (most do).
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
version=$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)
if [ -z "$version" ]; then
	echo "No application/config/version in project.godot" >&2
	exit 1
fi
if [ "${1:-}" != "--no-bump" ]; then
	build=${version##*.}
	printf -v build "%0${#build}d" $((10#$build + 1))
	version="${version%.*}.$build"
	sed -i "s/^config\/version=.*/config\/version=\"$version\"/" project.godot
fi
echo "Exporting v$version"
mkdir -p web
rm -f web/index.*
touch web/.gdignore  # Godot leaves the build alone (no importing its images)
# Caching headers for Apache hosts: browsers check for a new build each load.
cp tools/web/.htaccess web/.htaccess
"$GODOT" --headless --export-release "Web" web/index.html
# The page: a viewport that fills the whole screen (viewport-fit=cover, for
# iOS in landscape), and tools/web/head.html (iOS web app tags, keeping the
# page pinned to the screen) at the end of its <head>.
python3 - <<'PY'
import re, sys
page = open("web/index.html").read()
viewport = '<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover">'
page, n = re.subn(r'<meta name="viewport" content="[^"]*">', viewport, page)
if n != 1:
    sys.exit("export_web.sh: no viewport tag in web/index.html")
if "tools/web/head.html" not in page:
    page = page.replace("\t</head>", open("tools/web/head.html").read() + "\t</head>", 1)
open("web/index.html", "w").write(page)
PY
grep -q "viewport-fit=cover" web/index.html && grep -q "apple-mobile-web-app-capable" web/index.html \
	|| { echo "export_web.sh: the page's head wasn't updated"; exit 1; }
ls -la web/
