// SPDX-License-Identifier: MIT
export function guestArgs(mode) {
    // QEMU 8.2's virt machine rejects less than 1 GiB of guest RAM.
    // Keep the TCG cache bounded within the 2300 MB Wasm address space.
    const args = [
        '-machine', 'virt', '-cpu', 'la464', '-m', '1G', '-smp', '1',
        '-accel', 'tcg,tb-size=64,thread=single', '-display', 'none',
        '-serial', 'stdio', '-monitor', 'none', '-nodefaults', '-nic', 'none',
        '-L', '/pack',
    ];
    if (mode === 'smoke') {
        // The QEMU 8.2 firmwareless path can load a freestanding ELF.
        return [...args, '-kernel', '/pack/smoke.elf'];
    }
    if (mode === 'linux') {
        // The firmware path passes the EFI stub, command line and initrd
        // through fw_cfg; merely passing Image as with RISC-V is not enough.
        return [...args, '-bios', '/pack/QEMU_EFI.fd',
            '-kernel', '/pack/vmlinuz.efi', '-initrd', '/pack/initrd',
            '-append', 'console=ttyS0,115200 rdinit=/sbin/init'];
    }
    throw new Error(`Unknown guest mode: ${mode}`);
}
