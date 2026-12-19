#!/bin/sh
# Copy the QuickJS half of qpm into an APExp checkout, as sys/lib/qpm.
#
#	scripts/export-to-apexp.sh /path/to/APExp
#
# What goes: the QuickJS entry points, src/ without its two Node-only
# files (host-node.js, tar.js -- they import node:* and are never loaded
# by qjs), the Node layer, shim/node (`node' inside `qpm run' scripts --
# cp keeps its execute bit, which git records), the tests and the ladder.  What does not:
# bin/qpm.mjs and the Node host.  sys/lib/qpm/SOURCE records the commit,
# so the copy can always be traced back; edit qpm, never the copy, and
# run this again.
set -eu
apexp=${1:?usage: $0 /path/to/APExp}
src=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$apexp/apexp-sh" ] || { echo "$0: $apexp is not an APExp checkout" >&2; exit 1; }
[ -f "$src/bin/qpm-qjs.js" ] || { echo "$0: $src is not a qpm checkout" >&2; exit 1; }
dst=$apexp/sys/lib/qpm

rm -rf "$dst"
mkdir -p "$dst/bin" "$dst/src" "$dst/scripts"
cp "$src/bin/qpm" "$src/bin/qpm-qjs.js" "$src/bin/node-qjs.js" "$dst/bin/"
for f in "$src"/src/*.js; do
	case $(basename "$f") in host-node.js|tar.js) continue ;; esac
	cp "$f" "$dst/src/"
done
cp -R "$src/node" "$src/tests" "$src/shim" "$dst/"
cp "$src/scripts/qpm-ladder" "$dst/scripts/"
cp "$src/README.md" "$src/DESIGN.md" "$dst/"
[ -f "$src/LICENSE" ] && cp "$src/LICENSE" "$dst/"

# Nothing copied may import a Node built-in: qjs cannot load it.
if grep -rln 'from "node:' "$dst/src" "$dst/bin" "$dst/node" >/dev/null 2>&1; then
	echo "$0: a copied file imports node:* --" >&2
	grep -rln 'from "node:' "$dst/src" "$dst/bin" "$dst/node" >&2
	exit 1
fi

rev=$(git -C "$src" rev-parse HEAD 2>/dev/null || echo unknown)
branch=$(git -C "$src" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)
dirty=$(git -C "$src" status --porcelain 2>/dev/null | grep -v '^??' | head -1 || true)
cat >"$dst/SOURCE" <<EOT
This directory is GENERATED from qpm (https://github.com/staalmannen/qpm)
by scripts/export-to-apexp.sh. Do not edit it here: change qpm and export
again.

commit: $rev${dirty:+ (with uncommitted changes)}
branch: $branch
EOT
echo "exported qpm $rev to $dst ($(find "$dst" -type f | wc -l | tr -d ' ') files)"
