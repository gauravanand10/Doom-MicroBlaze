`timescale 1ns/1ps
// Pixel-domain display buffer selection. A swap requested in memory/control
// domain is acknowledged only at vertical blank, avoiding mid-frame tearing.
module framebuffer_swap (
    input  wire mem_clk,
    input  wire mem_reset,
    input  wire request_swap,
    output wire swap_busy,
    output reg  display_bank,
    input  wire pix_clk,
    input  wire pix_reset,
    input  wire vblank_start
);
    reg req_toggle;
    reg ack_toggle;
    reg req_sync1, req_sync2;
    reg ack_sync1, ack_sync2;
    assign swap_busy = req_toggle != ack_sync2;
    always @(posedge mem_clk) begin
        if (mem_reset) begin
            req_toggle <= 1'b0;
            ack_sync1 <= 1'b0;
            ack_sync2 <= 1'b0;
        end else begin
            ack_sync1 <= ack_toggle;
            ack_sync2 <= ack_sync1;
            if (request_swap && !swap_busy)
                req_toggle <= ~req_toggle;
        end
    end
    always @(posedge pix_clk) begin
        if (pix_reset) begin
            req_sync1 <= 1'b0;
            req_sync2 <= 1'b0;
            ack_toggle <= 1'b0;
            display_bank <= 1'b0;
        end else begin
            req_sync1 <= req_toggle;
            req_sync2 <= req_sync1;
            if (vblank_start && (req_sync2 != ack_toggle)) begin
                display_bank <= ~display_bank;
                ack_toggle <= req_sync2;
            end
        end
    end
endmodule
