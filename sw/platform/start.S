/*
 * Bare-metal MicroBlaze start-up for the KC705 DOOM port (no Xilinx BSP).
 * Vector table at address 0 (LMB BRAM), then: stack and small-data anchors,
 * C runtime set-up (BSS clear, caches) and main().
 */
    .section .vectors.reset, "ax"
    .global _vector_reset
_vector_reset:
    brai    _start

    .section .vectors.sw_exception, "ax"
    brai    _sw_exception_entry

    .section .vectors.interrupt, "ax"
    brai    _interrupt_entry

    .section .vectors.hw_exception, "ax"
    brai    _hw_exception_entry

    .text
    .global _start
    .type _start, @function
_start:
    msrclr  r0, 0xa2                /* caches and interrupts off */
    addik   r1, r0, _stack_top
    addik   r13, r0, _SDA_BASE_
    addik   r2, r0, _SDA2_BASE_
    brlid   r15, mb_runtime_init    /* clears BSS, enables caches */
    nop
    addk    r5, r0, r0
    brlid   r15, main
    addk    r6, r0, r0
    brlid   r15, exit
    addk    r5, r3, r0
1:  bri     1b

    /* Fatal traps: hand the trap address (r17 / r14) to C, never return. */
_sw_exception_entry:
    addk    r5, r17, r0
    brlid   r15, mb_fatal_trap
    addik   r6, r0, 0
_interrupt_entry:
    addk    r5, r14, r0
    brlid   r15, mb_fatal_trap
    addik   r6, r0, 1
_hw_exception_entry:
    addk    r5, r17, r0
    brlid   r15, mb_fatal_trap
    addik   r6, r0, 2
