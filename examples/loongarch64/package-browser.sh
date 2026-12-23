#!/bin/sh
# SPDX-License-Identifier: MIT
# usage: package-browser.sh CONTAINER PACK_DIR OUT_DIR [smoke|linux]
set -eu
container=${1:?container required}
pack=${2:?guest directory required}
out=${3:?output directory required (must not exist)}
mode=${4:-smoke}
src=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
case "$mode" in
    smoke) required="smoke.elf" ;;
    linux) required="QEMU_EFI.fd vmlinuz.efi initrd" ;;
    *) echo "invalid mode: $mode" >&2; exit 2 ;;
esac
for file in $required; do
    test -s "$pack/$file" || { echo "missing guest file: $pack/$file" >&2; exit 2; }
done

# Never preload an entire caller-supplied directory (could contain unrelated
# files). Validate this legacy firmware layout before packaging.
python3 - "$mode" "$pack" <<'PY'
import pathlib, struct, sys
mode, path = sys.argv[1:]
path = pathlib.Path(path)
if mode == 'smoke':
    with (path / 'smoke.elf').open('rb') as f:
        header = f.read(64)
    if (len(header) != 64 or header[:6] != b'\x7fELF\x02\x01'
            or struct.unpack_from('<H', header, 18)[0] != 258):
        raise SystemExit('smoke.elf must be a little-endian LoongArch ELF64')
else:
    if (path / 'QEMU_EFI.fd').stat().st_size > 4 * 1024 * 1024:
        raise SystemExit('QEMU 8.2 -bios image cannot exceed 4 MiB; use compatible firmware')
    with (path / 'vmlinuz.efi').open('rb') as f:
        dos = f.read(64)
        if len(dos) != 64 or dos[:2] != b'MZ':
            raise SystemExit('vmlinuz.efi must contain a LoongArch Linux EFI stub')
        f.seek(struct.unpack_from('<I', dos, 60)[0])
        if f.read(6) != b'PE\0\0\x64\x62':
            raise SystemExit('vmlinuz.efi must target LoongArch64 (PE machine 0x6264)')
PY

mkdir "$out"
cp "$src"/src/* "$out"/
printf 'globalThis.qemuGuestMode = "%s";\n' "$mode" > "$out/guest-mode.js"
mkdir "$out/vendor"
stage=$(docker exec "$container" mktemp -d /tmp/loongarch-browser.XXXXXX)
docker exec "$container" mkdir "$stage/pack"
for file in $required; do
    docker cp "$pack/$file" "$container:$stage/pack/$file"
done
docker exec -w "$stage" "$container" sh -eu -c \
    '/emsdk/upstream/emscripten/tools/file_packager.py qemu-system-loongarch64.data --preload "$1/pack@/pack" > load.js' \
    sh "$stage"
for file in load.js qemu-system-loongarch64.data; do
    docker cp "$container:$stage/$file" "$out/$file"
done
build=/build/loongarch64
docker cp "$container:$build/qemu-system-loongarch64" "$out/out.js"
for file in qemu-system-loongarch64.wasm qemu-system-loongarch64.worker.js; do
    docker cp "$container:$build/$file" "$out/$file"
done
docker cp "$container:/build/node_modules/xterm/lib/xterm.js" "$out/vendor/xterm.js"
docker cp "$container:/build/node_modules/xterm/css/xterm.css" "$out/vendor/xterm.css"
docker cp "$container:/build/node_modules/xterm-pty/index.js" "$out/vendor/xterm-pty.js"
printf '%s\n' "Created $mode bundle in $out (use ?mode=$mode)"
