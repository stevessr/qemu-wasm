/* SPDX-License-Identifier: MIT
 * Freestanding serial test for QEMU 8.2's LoongArch virt (no firmware).
 */
    .text
    .globl _start
    .type _start,@function
_start:
    /* CRMD.DA is reset to 1. Test low and high physical RAM. */
    li.d    $t0, 0x123456789abcdef0
    li.d    $t1, 0x200000
    st.d    $t0, $t1, 0
    ld.d    $t2, $t1, 0
    bne     $t0, $t2, fail

    li.d    $t1, 0x90000000
    st.d    $t0, $t1, 0
    ld.d    $t2, $t1, 0
    bne     $t0, $t2, fail

    /* Unsigned high multiply exercises TCG's 64-bit helper fallback. */
    li.d    $t0, -1
    li.d    $t1, 2
    mulh.du $t2, $t0, $t1
    li.d    $t3, 1
    bne     $t2, $t3, fail

    /* Signed division overflow cannot trap the WebAssembly host. */
    li.d    $t0, 0x8000000000000000
    li.d    $t1, -1
    div.d   $t2, $t0, $t1
    bne     $t2, $t0, fail
    mod.d   $t2, $t0, $t1
    bnez    $t2, fail

    /* 64-bit guest atomic read-modify-write. */
    li.d    $t0, 0x200000
    li.d    $t1, 41
    st.d    $t1, $t0, 0
    li.d    $t2, 1
    amadd.d $t3, $t2, $t0
    bne     $t3, $t1, fail
    ld.d    $t3, $t0, 0
    li.d    $t1, 42
    bne     $t3, $t1, fail

    /* MSI vector 63 is the high bit of ISR group 1. Route just this
     * vector to core 1 and back, verifying core 0's pending bits.
     * Global interrupts are disabled at reset; no guest handler needed.
     */
    li.d    $t0, 0x1604
    li.d    $t1, 0x80000000
    iocsrwr.w $t1, $t0
    li.d    $t0, 0x2ff00000
    li.d    $t2, 63
    st.w    $t2, $t0, 0
    li.d    $t0, 0x1804
    iocsrrd.w $t3, $t0
    bne     $t3, $t1, fail

    li.d    $t0, 0x1c3c
    li.d    $t2, 0x02010101
    iocsrwr.w $t2, $t0
    li.d    $t0, 0x1804
    iocsrrd.w $t3, $t0
    bnez    $t3, fail
    li.d    $t0, 0x1c3c
    li.d    $t2, 0x01010101
    iocsrwr.w $t2, $t0
    li.d    $t0, 0x1804
    iocsrrd.w $t3, $t0
    bne     $t3, $t1, fail
    iocsrwr.w $t1, $t0

    /* Run the same TB > INSTANTIATE_NUM (1500) to exercise Wasm JIT. */
    li.d    $t0, 4096
    li.d    $t1, 0
loop:
    addi.d  $t1, $t1, 3
    addi.d  $t0, $t0, -1
    bnez    $t0, loop
    li.d    $t2, 12288
    bne     $t1, $t2, fail

    la.local $a0, ok_msg
    b       print
fail:
    la.local $a0, fail_msg
print:
    li.d    $t0, 0x1fe001e0
print_next:
    ld.bu   $t1, $a0, 0
    beqz    $t1, halt
uart_wait:
    ld.bu   $t2, $t0, 5
    andi    $t2, $t2, 0x20
    beqz    $t2, uart_wait
    st.b    $t1, $t0, 0
    addi.d  $a0, $a0, 1
    b       print_next
halt:
    idle    0
    b       halt

    .section .rodata
ok_msg:
    .asciz "LOONGARCH64_WASM_SMOKE_OK\n"
fail_msg:
    .asciz "LOONGARCH64_WASM_SMOKE_FAIL\n"
