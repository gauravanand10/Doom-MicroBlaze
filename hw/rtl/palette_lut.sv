`timescale 1ns/1ps
// 2-bank palette store with configuration writes to the inactive bank.
// Software must wait for cfg_busy to clear before writing another bank or
// issuing another commit. The visible bank changes only at vblank_start.
module palette_lut (
    input  wire        cfg_clk,
    input  wire        cfg_reset,
    input  wire        cfg_we,
    input  wire [7:0]  cfg_addr,
    input  wire [23:0] cfg_rgb,
    input  wire        cfg_commit,
    output wire        cfg_busy,
    input  wire        pix_clk,
    input  wire        pix_reset,
    input  wire        vblank_start,
    input  wire [7:0]  rd_index,
    output reg  [23:0] rd_rgb,
    output reg         active_bank
);
    reg [23:0] bank0 [0:255];
    reg [23:0] bank1 [0:255];
    reg req_toggle;
    reg ack_toggle;
    (* ASYNC_REG = "TRUE" *) reg active_cfg1, active_cfg2;
    (* ASYNC_REG = "TRUE" *) reg req_pix1, req_pix2;
    (* ASYNC_REG = "TRUE" *) reg ack_cfg1, ack_cfg2;
    (* ASYNC_REG = "TRUE" *) reg active_rd1, active_rd2;
    reg active_rd;
    integer i;
    initial begin
        for (i=0;i<256;i=i+1) begin bank0[i]=24'd0; bank1[i]=24'd0; end
    end
    assign cfg_busy = req_toggle != ack_cfg2;

    always @(posedge cfg_clk) begin
        if (cfg_reset) begin
            req_toggle<=0; active_cfg1<=0; active_cfg2<=0; ack_cfg1<=0; ack_cfg2<=0;
        end else begin
            active_cfg1<=active_bank; active_cfg2<=active_cfg1;
            ack_cfg1<=ack_toggle; ack_cfg2<=ack_cfg1;
            if (cfg_we) begin
                if (active_cfg2) bank0[cfg_addr]<=cfg_rgb;
                else bank1[cfg_addr]<=cfg_rgb;
            end
            if (cfg_commit && !cfg_busy) req_toggle<=~req_toggle;
        end
    end

    always @(posedge pix_clk) begin
        if (pix_reset) begin
            req_pix1<=0; req_pix2<=0; ack_toggle<=0; active_bank<=0;
        end else begin
            req_pix1<=req_toggle; req_pix2<=req_pix1;
            if (vblank_start && req_pix2!=ack_toggle) begin
                active_bank<=~active_bank;
                ack_toggle<=req_pix2;
            end
        end
    end

    always @(posedge pix_clk) begin
        if (pix_reset) begin active_rd1<=0; active_rd2<=0; active_rd<=0; rd_rgb<=0; end
        else begin
            active_rd1<=active_bank; active_rd2<=active_rd1; active_rd<=active_rd2;
            if (active_rd) rd_rgb<=bank1[rd_index];
            else rd_rgb<=bank0[rd_index];
        end
    end
endmodule
