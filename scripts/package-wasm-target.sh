#!/bin/sh
# SPDX-License-Identifier: MIT
# usage: package-wasm-target.sh TARGET CONTAINER OUTPUT_DIR SOURCE_SHA
set -eu
target=${1:?target required}
container=${2:?container required}
out=${3:?output directory required (must not exist)}
sha=${4:?exact source commit required}
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
python3 "$root/scripts/wasm-targets.py" "$target" >/dev/null
test "$target" != all || exit 2
# Prevent an unrelated or malformed revision from being presented as a build.
test "$(git -C "$root" rev-parse HEAD)" = "$sha"
mkdir "$out"
exe="qemu-system-$target"
docker cp "$container:/build/$target/$exe" "$out/$exe.js"
docker cp "$container:/build/$target/$exe.wasm" "$out/$exe.wasm"
docker cp "$container:/build/$target/$exe.worker.js" "$out/$exe.worker.js"
for f in COPYING COPYING.LIB LICENSE; do cp "$root/$f" "$out/"; done
cp "$root/examples/wasm-targets.md" "$out/README.md"
for f in "$out/$exe.js" "$out/$exe.wasm" "$out/$exe.worker.js"; do
    test -s "$f" || { echo "empty artifact: $f" >&2; exit 1; }
done
# This verifies the format, not guest execution.
python3 - "$out/$exe.wasm" <<'PY'
from pathlib import Path
import sys
with Path(sys.argv[1]).open('rb') as f:
    if f.read(8) != b'\x00asm\x01\x00\x00\x00':
        raise SystemExit('artifact is not WebAssembly v1')
PY
{
    printf 'target=%s\ncommit=%s\nverification=compiler+wasm-header-only\n' "$target" "$sha"
    docker exec "$container" emcc --version
} > "$out/build-info.txt"
(cd "$out" && sha256sum "$exe.js" "$exe.wasm" "$exe.worker.js" > SHA256SUMS)
