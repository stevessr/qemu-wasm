/* SPDX-License-Identifier: MIT */
ENTRY(_start)
PHDRS { text PT_LOAD FLAGS(5); }
SECTIONS
{
    /* Avoid the FDT at 1 MiB and test RAM at 2 MiB. */
    . = 0x400000;
    .text : { *(.text*) *(.rodata*) } :text
    /DISCARD/ : { *(.note*) *(.comment*) }
}
