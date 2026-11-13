`timescale 1ns/1ps
module video_timing #(
    parameter integer H_ACTIVE = 1280,
    parameter integer H_FRONT  = 110,
    parameter integer H_SYNC   = 40,
    parameter integer H_BACK   = 220,
    parameter integer V_ACTIVE = 720,
    parameter integer V_FRONT  = 5,
    parameter integer V_SYNC   = 5,
    parameter integer V_BACK   = 20
) (
    input  wire       pix_clk,
    input  wire       reset,
    output reg        hsync_n,
    output reg        vsync_n,
    output wire       de,
    output wire [11:0] x,
    output wire [11:0] y,
    output reg        frame_start,
    output reg        vblank_start
);
    localparam integer H_TOTAL = H_SYNC + H_BACK + H_ACTIVE + H_FRONT;
    localparam integer V_TOTAL = V_SYNC + V_BACK + V_ACTIVE + V_FRONT;
    localparam integer H_BITS = (H_TOTAL < 2) ? 1 : $clog2(H_TOTAL);
    localparam integer V_BITS = (V_TOTAL < 2) ? 1 : $clog2(V_TOTAL);
    localparam integer H_ACTIVE_START = H_SYNC + H_BACK;
    localparam integer V_ACTIVE_START = V_SYNC + V_BACK;
    reg [H_BITS-1:0] h_count;
    reg [V_BITS-1:0] v_count;

    assign de = (h_count >= H_ACTIVE_START) && (h_count < H_ACTIVE_START + H_ACTIVE) &&
                (v_count >= V_ACTIVE_START) && (v_count < V_ACTIVE_START + V_ACTIVE);
    assign x = de ? h_count - H_ACTIVE_START : 12'd0;
    assign y = de ? v_count - V_ACTIVE_START : 12'd0;

    always @(posedge pix_clk) begin
        if (reset) begin
            h_count <= 0;
            v_count <= 0;
            hsync_n <= 1'b0;
            vsync_n <= 1'b0;
            frame_start <= 1'b0;
            vblank_start <= 1'b0;
        end else begin
            frame_start <= (h_count == 0) && (v_count == 0);
            vblank_start <= (h_count == 0) && (v_count == V_ACTIVE_START + V_ACTIVE);
            hsync_n <= !(h_count < H_SYNC);
            vsync_n <= !(v_count < V_SYNC);
            if (h_count == H_TOTAL-1) begin
                h_count <= 0;
                if (v_count == V_TOTAL-1)
                    v_count <= 0;
                else
                    v_count <= v_count + 1'b1;
            end else begin
                h_count <= h_count + 1'b1;
            end
        end
    end
endmodule
