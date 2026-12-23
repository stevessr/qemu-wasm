# Manually build a QEMU WebAssembly system target

Use the **Build QEMU WASM targets** workflow in GitHub Actions (`workflow_dispatch`).
Select a single target, or explicitly select `all` to compile each system
target declared by this QEMU checkout. The matrix is derived from
`configs/targets/*-softmmu.mak`; each job configures its own target, uses the
same pinned Emscripten environment, and produces an independently downloadable
artifact. Additional architectures are **experimental**: a successful compile
does not establish that that guest boots in the browser.

For the workflow to appear as a manual button on GitHub, the workflow file
must exist on the repository's default branch and Actions must be enabled.
When developing on a feature branch, the validation job can run on pushes;
the full dispatch is available after that workflow has been accepted into the
default branch. Use the desired branch in the GitHub Actions run selector.

## Artifacts

Each successful target produces:

- `qemu-system-<target>.js`: ES module / Emscripten loader
- `qemu-system-<target>.wasm`: WebAssembly v1 module
- `qemu-system-<target>.worker.js`: Emscripten pthread worker
- `build-info.txt`, `SHA256SUMS`, and QEMU licensing files

No guest OS, firmware, disk image, credentials or redistributable third-party
binary is included. Read the exact source commit from `build-info.txt`.
The artifact verifies a build and Wasm header, not end-to-end emulation.

You can obtain the same three runtime files locally:

```sh
docker build -t buildqemu .
docker run --rm -d --name build-qemu-wasm -v "$PWD:/qemu:ro" buildqemu
sh scripts/build-wasm-target.sh riscv64 build-qemu-wasm
sh scripts/package-wasm-target.sh riscv64 build-qemu-wasm /tmp/qemu-riscv64-wasm "$(git rev-parse HEAD)"
```

The output directory must not exist. A browser page must load the ES module
and supply its selected machine parameters and guest files. The loader's
`mainScriptUrlOrBlob` and `locateFile` should point to the matching target's
module, Wasm and worker. Use HTTPS or localhost and COOP `same-origin` /
COEP `require-corp` headers for WebAssembly threads and SharedArrayBuffer.

## Guest boot files are target-specific

- **x86_64 / i386:** select compatible PC BIOS/UEFI and ROMs permitted by
  the selected machine. See the x86_64 example; its SeaBIOS, VGA ROM,
  kvmvapic and Linux DMA boot ROMs are not appropriate for other ISAs.
- **aarch64 / arm:** select an ARM machine (e.g. virt or raspi3ap);
  provide its matching UEFI or direct kernel, DTB where applicable, and
  ARM root filesystem.
- **riscv64 / riscv32:** use matching RISC-V firmware (OpenSBI), kernel,
  machine and architecture-compatible root filesystem. For riscv64 virt,
  see the RISC-V example and its OpenSBI dynamic firmware.
- **loongarch64:** use virt/la464 with at least 1 GiB RAM. The firmware-free
  ELF test and legacy 4 MiB-compatible LoongArch EFI Linux path are documented
  in the LoongArch64 example.
- **Other targets:** use the board-specific documentation in `docs/system`
  of the exact checkout; QEMU may require a specific firmware/ROM or kernel
  even after the target compiles.

Do not copy another target's ROM or guest image into an artifact expecting
it to work. Separate native and browser smoke tests validate real guest
execution for the LoongArch64 example; inspect their latest conclusion.
