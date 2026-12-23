#!/bin/sh
# SPDX-License-Identifier: MIT
# The container must be built from the root Dockerfile and the checkout mounted
# read-only at /qemu as documented in README.md.
set -eu
container=${1:-build-qemu-wasm}
# Meson downloads pinned dtc/keycodemapdb into its *source* tree, so
# the read-only /qemu mount must not be configured directly.
docker exec "$container" sh -eu -c '
    test ! -e /build/loongarch-src || {
        echo "Use a fresh build container to avoid stale sources." >&2
        exit 2
    }
    mkdir /build/loongarch-src /build/loongarch64
    cp -R /qemu/. /build/loongarch-src/
'
flags="-O3 -g -Wno-error=unused-command-line-argument -matomics -mbulk-memory -DNDEBUG -DG_DISABLE_ASSERT -D_GNU_SOURCE -sASYNCIFY=1 -pthread -sPROXY_TO_PTHREAD=1 -sFORCE_FILESYSTEM -sALLOW_TABLE_GROWTH -sTOTAL_MEMORY=2300MB -sWASM_BIGINT -sMALLOC=mimalloc --js-library=/build/node_modules/xterm-pty/emscripten-pty.js -sEXPORT_ES6=1 -sASYNCIFY_IMPORTS=ffi_call_js"
docker exec -w /build/loongarch64 "$container" emconfigure /build/loongarch-src/configure \
    --static --target-list=loongarch64-softmmu --cpu=wasm32 --cross-prefix= \
    --without-default-features --enable-system --with-coroutine=fiber \
    --enable-virtfs --enable-fdt=internal \
    --extra-cflags="$flags" --extra-cxxflags="$flags" \
    --extra-ldflags="-sEXPORTED_RUNTIME_METHODS=getTempRet0,setTempRet0,addFunction,removeFunction,TTY,FS"
docker exec -w /build/loongarch64 "$container" sh -c \
    'emmake make -j"$(nproc)" qemu-system-loongarch64'
