#!/bin/sh
# SPDX-License-Identifier: MIT
set -eu
src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out=${1:?usage: build.sh OUTPUT_ELF}
mkdir -p "$(dirname -- "$out")"
cross=${CROSS_COMPILE:-loongarch64-linux-gnu-}
"${cross}as" "$src/guest.S" -o "$out.o"
"${cross}ld" -m elf64loongarch -T "$src/link.ld" "$out.o" -o "$out"
rm "$out.o"
