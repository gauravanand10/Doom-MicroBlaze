// Shared level interrupt OR for the MicroBlaze's single external IRQ input.
module irq_or4(input wire [3:0] irq_i, output wire irq_o);
    assign irq_o = |irq_i;
endmodule
