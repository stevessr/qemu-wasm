#!/bin/sh
# SPDX-License-Identifier: MIT
# Build one QEMU system target using the repository's Emscripten image.
set -eu
target=${1:?usage: build-wasm-target.sh TARGET [CONTAINER]}
container=${2:-build-qemu-wasm}
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
python3 "$root/scripts/wasm-targets.py" "$target" >/dev/null
test "$target" != all || { echo "select one target per build container" >&2; exit 2; }
# Meson downloads pinned subprojects into the source tree. A read-only /qemu
# mount is safe to copy; never configure it directly or overwrite an old build.
docker exec "$container" sh -eu -c '
    target=$1
    test ! -e "/build/$target-src" && test ! -e "/build/$target" || {
        echo "Use a fresh container to avoid stale sources or build artifacts." >&2
        exit 2
    }
    mkdir "/build/$target-src" "/build/$target"
    cp -R /qemu/. "/build/$target-src/"
' sh "$target"
flags="-O3 -g -Wno-error=unused-command-line-argument -matomics -mbulk-memory -DNDEBUG -DG_DISABLE_ASSERT -D_GNU_SOURCE -sASYNCIFY=1 -pthread -sPROXY_TO_PTHREAD=1 -sFORCE_FILESYSTEM -sALLOW_TABLE_GROWTH -sTOTAL_MEMORY=2300MB -sWASM_BIGINT -sMALLOC=mimalloc --js-library=/build/node_modules/xterm-pty/emscripten-pty.js -sEXPORT_ES6=1 -sASYNCIFY_IMPORTS=ffi_call_js"
if grep -qx 'TARGET_NEED_FDT=y' "$root/configs/targets/$target-softmmu.mak"; then
    set -- --enable-fdt=internal
else
    set --
fi
docker exec -w "/build/$target" "$container" emconfigure "/build/$target-src/configure" \
    --static --target-list="$target-softmmu" --cpu=wasm32 --cross-prefix= \
    --without-default-features --enable-system --with-coroutine=fiber \
    --enable-virtfs "$@" --extra-cflags="$flags" --extra-cxxflags="$flags" \
    --extra-ldflags="-sEXPORTED_RUNTIME_METHODS=getTempRet0,setTempRet0,addFunction,removeFunction,TTY,FS"
docker exec -w "/build/$target" "$container" sh -eu -c \
    'emmake make -j"$(nproc)" "qemu-system-$1"' sh "$target"
