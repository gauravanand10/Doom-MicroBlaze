`timescale 1ns/1ps
// RGB888 -> 8-bit studio-range BT.601 YCbCr, 4:2:2, style 1, right-justified.
// For each pair, chroma is averaged. The words are {Cb,Y0}, then {Cr,Y1},
// matching ADV7511 Input ID=1 style 2: D[15:8]=Cb/Cr and D[7:0]=Y.
module rgb_to_ycbcr422 (
    input  wire        pix_clk,
    input  wire        reset,
    input  wire        in_de,
    input  wire        in_hsync_n,
    input  wire        in_vsync_n,
    input  wire [11:0] in_x,
    input  wire [23:0] in_rgb,
    output reg         out_de,
    output reg         out_hsync_n,
    output reg         out_vsync_n,
    output reg  [15:0] out_ycbcr,
    output reg         out_valid
);
    function automatic [7:0] clamp8(input integer value);
        begin
            if (value < 0) clamp8 = 8'd0;
            else if (value > 255) clamp8 = 8'd255;
            else clamp8 = value[7:0];
        end
    endfunction
    function automatic [7:0] y601(input [7:0] r, input [7:0] g, input [7:0] b);
        integer v;
        begin v = ((66*r + 129*g + 25*b + 128) >>> 8) + 16; y601 = clamp8(v); end
    endfunction
    function automatic [7:0] cb601(input [7:0] r, input [7:0] g, input [7:0] b);
        integer v;
        begin v = ((-38*$signed({1'b0,r}) - 74*$signed({1'b0,g}) + 112*$signed({1'b0,b}) + 128) >>> 8) + 128; cb601 = clamp8(v); end
    endfunction
    function automatic [7:0] cr601(input [7:0] r, input [7:0] g, input [7:0] b);
        integer v;
        begin v = ((112*$signed({1'b0,r}) - 94*$signed({1'b0,g}) - 18*$signed({1'b0,b}) + 128) >>> 8) + 128; cr601 = clamp8(v); end
    endfunction

    reg [7:0] even_y, even_cb, even_cr;
    reg [7:0] pending_odd_y, pending_odd_cr;
    reg        pending_odd;
    reg        de_d, hs_d, vs_d;
    reg [7:0] r, g, b;
    reg [8:0] cb_sum, cr_sum;
    reg [7:0] cb_now, cr_now;
    reg [7:0] cb_avg, cr_avg;
    always @* begin
        r = in_rgb[23:16]; g = in_rgb[15:8]; b = in_rgb[7:0];
        cb_now = cb601(r,g,b); cr_now = cr601(r,g,b);
        cb_sum = {1'b0,even_cb} + {1'b0,cb_now};
        cr_sum = {1'b0,even_cr} + {1'b0,cr_now};
        cb_avg = cb_sum[8:1] + cb_sum[0];
        cr_avg = cr_sum[8:1] + cr_sum[0];
    end

    always @(posedge pix_clk) begin
        if (reset) begin
            even_y <= 8'd16; even_cb <= 8'd128; even_cr <= 8'd128;
            pending_odd_y <= 0; pending_odd_cr <= 8'd128; pending_odd <= 1'b0;
            de_d <= 1'b0; hs_d <= 1'b1; vs_d <= 1'b1;
            out_de <= 1'b0; out_hsync_n <= 1'b1; out_vsync_n <= 1'b1;
            out_ycbcr <= 16'h8010; out_valid <= 1'b0;
        end else begin
            // One-pixel delay aligns data and syncs. A pending odd word takes
            // priority while the next even pixel is captured for continuous rate.
            out_de <= de_d; out_hsync_n <= hs_d; out_vsync_n <= vs_d;
            out_valid <= de_d;
            if (pending_odd) begin
                out_ycbcr <= {pending_odd_cr,pending_odd_y};
                pending_odd <= 1'b0;
            end
            if (in_de && !in_x[0]) begin
                even_y <= y601(r,g,b);
                even_cb <= cb_now;
                even_cr <= cr_now;
            end else if (in_de && in_x[0]) begin
                out_ycbcr <= {cb_avg,even_y};
                pending_odd_y <= y601(r,g,b);
                pending_odd_cr <= cr_avg;
                pending_odd <= 1'b1;
            end
            de_d <= in_de; hs_d <= in_hsync_n; vs_d <= in_vsync_n;
        end
    end
endmodule


