`timescale 1ns/1ps
// Dual-clock first-word-fall-through FIFO. DEPTH must be a power of two >= 4.
// The registered read output permits block-RAM inference; rd_valid is held
// until rd_ready. Overflow/underflow are sticky diagnostics for simulation.
module async_fifo #(
    parameter integer DATA_W = 32,
    parameter integer ADDR_W = 11
) (
    input  wire              wr_clk,
    input  wire              wr_reset,
    input  wire              wr_valid,
    output wire              wr_ready,
    input  wire [DATA_W-1:0] wr_data,
    output reg               wr_overflow,
    input  wire              rd_clk,
    input  wire              rd_reset,
    output reg               rd_valid,
    input  wire              rd_ready,
    output reg  [DATA_W-1:0] rd_data,
    output reg               rd_underflow
);
    localparam integer PTR_W = ADDR_W + 1;
    reg [DATA_W-1:0] mem [0:(1<<ADDR_W)-1];
    reg [PTR_W-1:0] wbin, wgray, rbin, rgray;
    (* ASYNC_REG = "TRUE" *) reg [PTR_W-1:0] rgray_w1, rgray_w2;
    (* ASYNC_REG = "TRUE" *) reg [PTR_W-1:0] wgray_r1, wgray_r2;
    reg full, empty;
    wire wr_take = wr_valid && wr_ready;
    wire rd_fetch = (!rd_valid || rd_ready) && !empty;
    wire [PTR_W-1:0] wbin_next = wbin + wr_take;
    wire [PTR_W-1:0] wgray_next = (wbin_next >> 1) ^ wbin_next;
    wire [PTR_W-1:0] rbin_next = rbin + rd_fetch;
    wire [PTR_W-1:0] rgray_next = (rbin_next >> 1) ^ rbin_next;
    wire full_next = (wgray_next == {~rgray_w2[PTR_W-1:PTR_W-2],rgray_w2[PTR_W-3:0]});
    wire empty_next = (rgray_next == wgray_r2);
    assign wr_ready = !full;

    always @(posedge wr_clk) begin
        if (wr_reset) begin
            wbin <= 0; wgray <= 0; full <= 1'b0;
            rgray_w1 <= 0; rgray_w2 <= 0; wr_overflow <= 1'b0;
        end else begin
            rgray_w1 <= rgray;
            rgray_w2 <= rgray_w1;
            if (wr_take) mem[wbin[ADDR_W-1:0]] <= wr_data;
            if (wr_valid && !wr_ready) wr_overflow <= 1'b1;
            wbin <= wbin_next;
            wgray <= wgray_next;
            full <= full_next;
        end
    end

    always @(posedge rd_clk) begin
        if (rd_reset) begin
            rbin <= 0; rgray <= 0; empty <= 1'b1;
            wgray_r1 <= 0; wgray_r2 <= 0;
            rd_valid <= 1'b0; rd_data <= 0; rd_underflow <= 1'b0;
        end else begin
            wgray_r1 <= wgray;
            wgray_r2 <= wgray_r1;
            if (rd_ready && !rd_valid) rd_underflow <= 1'b1;
            if (!rd_valid || rd_ready) begin
                if (!empty) begin
                    rd_data <= mem[rbin[ADDR_W-1:0]];
                    rd_valid <= 1'b1;
                end else begin
                    rd_valid <= 1'b0;
                end
            end
            rbin <= rbin_next;
            rgray <= rgray_next;
            empty <= empty_next;
        end
    end
endmodule
