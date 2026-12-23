# LoongArch64 guest in the browser

This example uses QEMU's `loongarch64-softmmu` target, the `virt` machine,
and the `la464` CPU on the existing WebAssembly TCG backend. QEMU 8.2's
LoongArch virt requires **at least 1 GiB** guest RAM; the example uses 1 GiB,
one vCPU and a 64 MiB translation cache inside the 2300 MB Wasm heap.
Do not copy the RISC-V example's 512 MiB RAM configuration.

## Build and run the firmware-free self-test

Install a LoongArch64 GNU assembler and linker (e.g.
`binutils-loongarch64-linux-gnu` on Ubuntu 24.04/Debian 13). Run from the
repository root:

```sh
docker build -t buildqemu .
docker run --rm -d --name build-qemu-wasm -v "$PWD:/qemu:ro" buildqemu
sh examples/loongarch64/build-browser.sh build-qemu-wasm

mkdir -p /tmp/loongarch-pack
sh examples/loongarch64/smoke/build.sh /tmp/loongarch-pack/smoke.elf
sh examples/loongarch64/package-browser.sh build-qemu-wasm /tmp/loongarch-pack /tmp/loongarch-browser
python3 examples/loongarch64/serve.py /tmp/loongarch-browser
```

Open **http://127.0.0.1:8088/** in a browser with WebAssembly threads enabled.
The output directory must not already exist. All application and terminal
assets are served locally: no CDN is needed at runtime. The server supplies
COOP and COEP, required for `SharedArrayBuffer` and the threaded Emscripten
runtime. Do not open `index.html` using a `file://` URL.

A healthy run prints `LOONGARCH64_WASM_SMOKE_OK` from the real guest UART.
The small, source-built ELF checks low and high guest RAM, 64-bit
multiply-high, signed division overflow, atomic memory operations, EXTIOI
MSI routing at bit 31, and a 4096-iteration hot translation block (beyond the
backend's interpreter-to-JIT threshold). A failure emits
`LOONGARCH64_WASM_SMOKE_FAIL`, or is detected as a timeout/trap.
The guest then idles; it is not a Linux distribution.

The same guest can run on a native build of the repository:

```sh
python3 examples/loongarch64/tests/native-smoke.py \
  /path/to/build/qemu-system-loongarch64 /tmp/loongarch-pack/smoke.elf
```

When a browser bundle is built and served, the test can be run on Chromium:

```sh
cd examples/loongarch64/tests
npm install --no-save playwright@1.51.1
npx playwright install chromium
node browser-smoke.mjs http://127.0.0.1:8088/
```

## Boot Linux with your own compatible images

QEMU 8.2's bare-metal direct ELF loading only sets PC; it does not construct
the Linux EFI boot parameters. Use the legacy QEMU-compatible UEFI firmware
(`QEMU_EFI.fd`, **at most 4 MiB**), a Linux LoongArch64 EFI stub
(`vmlinuz.efi`), and a LoongArch64 initramfs (`initrd`, containing a usable
`/sbin/init` and console device). Follow
[the LoongArch virt machine documentation](../../docs/system/loongarch/virt.rst)
for sources and build procedures. Modern 16 MiB pflash firmware layouts for
newer QEMU versions are not the same as this older `-bios` interface.

Place the three files in a directory and package them:

```sh
sh examples/loongarch64/package-browser.sh build-qemu-wasm /path/to/linux-pack /tmp/loongarch-linux linux
python3 examples/loongarch64/serve.py /tmp/loongarch-linux
```

The Linux bundle defaults to `mode=linux` and connects the UART to the browser
terminal using `console=ttyS0,115200 rdinit=/sbin/init`. The packager rejects
wrong-architecture EFI stubs and firmware larger than the legacy BIOS
region. Kernel and initrd versions must match the intended firmware.
The smoke test validates the emulator, not a Linux boot. No OS or external
firmware binary is committed or redistributed by this example.

## Limits

The example targets a single vCPU and serial console; it does not claim a
validated SMP, GPU/display, firmware migration, or full Linux distribution
compatibility matrix. The browser test checks real UART output and fails
on an absent marker or runtime error.
