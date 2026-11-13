`timescale 1ns/1ps
// Coordinate-only integer scaler with centered letterbox/pillarbox.
module nearest_neighbor_map #(
    parameter integer SRC_W = 320,
    parameter integer SRC_H = 200,
    parameter integer SCALE = 3,
    parameter integer OUT_W = 1280,
    parameter integer OUT_H = 720
) (
    input  wire [11:0] out_x,
    input  wire [11:0] out_y,
    output wire        visible,
    output wire [11:0] src_x,
    output wire [11:0] src_y
);
    localparam integer VIEW_W = SRC_W * SCALE;
    localparam integer VIEW_H = SRC_H * SCALE;
    localparam integer X_OFF = (OUT_W - VIEW_W) / 2;
    localparam integer Y_OFF = (OUT_H - VIEW_H) / 2;
    assign visible = (out_x >= X_OFF) && (out_x < X_OFF + VIEW_W) &&
                     (out_y >= Y_OFF) && (out_y < Y_OFF + VIEW_H);
    assign src_x = visible ? (out_x - X_OFF) / SCALE : 12'd0;
    assign src_y = visible ? (out_y - Y_OFF) / SCALE : 12'd0;
endmodule
