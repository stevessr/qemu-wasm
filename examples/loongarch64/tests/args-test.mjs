// SPDX-License-Identifier: MIT
import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
// Import the browser ES module independently of Node's package.json settings.
const source = await readFile(new URL('../src/args.js', import.meta.url), 'utf8');
const { guestArgs } = await import('data:text/javascript,' + encodeURIComponent(source));
const val = (args, flag) => args[args.indexOf(flag) + 1];
for (const mode of ['smoke', 'linux']) {
    const args = guestArgs(mode);
    assert.equal(val(args, '-machine'), 'virt');
    assert.equal(val(args, '-cpu'), 'la464');
    assert.equal(val(args, '-m'), '1G');
    assert.equal(val(args, '-smp'), '1');
    assert.equal(val(args, '-monitor'), 'none');
    assert.equal(val(args, '-nic'), 'none');
}
const smoke = guestArgs('smoke');
assert.equal(val(smoke, '-kernel'), '/pack/smoke.elf');
assert.ok(!smoke.includes('-bios') && !smoke.includes('-initrd'));
const linux = guestArgs('linux');
assert.equal(val(linux, '-bios'), '/pack/QEMU_EFI.fd');
assert.equal(val(linux, '-kernel'), '/pack/vmlinuz.efi');
assert.equal(val(linux, '-initrd'), '/pack/initrd');
assert.match(val(linux, '-append'), /console=ttyS0,115200/);
assert.throws(() => guestArgs('unsupported'));
console.log('LoongArch64 browser argument tests passed');
