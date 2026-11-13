`timescale 1ns/1ps
module colorbar_rgb #(
    parameter integer H_ACTIVE = 1280
) (
    input  wire [11:0] x,
    output reg  [23:0] rgb
);
    wire [31:0] scaled = x * 7;
    wire [2:0] bar = scaled / H_ACTIVE;
    always @* begin
        case (bar)
            3'd0: rgb = 24'hffffff;
            3'd1: rgb = 24'hffff00;
            3'd2: rgb = 24'h00ffff;
            3'd3: rgb = 24'h00ff00;
            3'd4: rgb = 24'hff00ff;
            3'd5: rgb = 24'hff0000;
            default: rgb = 24'h0000ff;
        endcase
    end
endmodule
