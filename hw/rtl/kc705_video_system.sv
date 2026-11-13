`timescale 1ns/1ps
// Original KC705 video path: 720p timing, DDR frame DMA, a two-line ping-pong
// buffer across the memory/pixel clock boundary, 3x integer mapping, color bars,
// and ADV7511 style-1 YCbCr 4:2:2 formatting. framebuffer_enable (software
// controlled) selects framebuffer scanout; bars remain the bring-up default.
// INDEXED=1 (DOOM build): 8-bit palette indices, four pixels per little-endian
// 32-bit word (pixel x in byte x%4), always shown through the palette LUT, so a
// 320x200 frame is 16,000 DDR words. INDEXED=0: one 0x00RRGGBB word per pixel.
module kc705_video_system #(
    parameter [31:0] FRAME_BASE = 32'h8010_0000,
    parameter [31:0] FRAMEBUFFER_SPACING = 32'h0004_0000,
    parameter integer INDEXED = 1,
    parameter integer SOURCE_WIDTH = 320,
    parameter integer SOURCE_HEIGHT = 200,
    parameter integer SCALE = 3,
    parameter integer OUT_W = 1280,
    parameter integer OUT_H = 720,
    parameter integer H_FRONT = 110,
    parameter integer H_SYNC = 40,
    parameter integer H_BACK = 220,
    parameter integer V_FRONT = 5,
    parameter integer V_SYNC = 5,
    parameter integer V_BACK = 20
) (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 mem_clk CLK" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME mem_clk, ASSOCIATED_BUSIF M_AXI, ASSOCIATED_RESET mem_reset, FREQ_HZ 100000000" *)
    input wire mem_clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 mem_reset RST" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME mem_reset, POLARITY ACTIVE_HIGH" *)
    input wire mem_reset,
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 pix_clk CLK" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME pix_clk, ASSOCIATED_RESET pix_reset, FREQ_HZ 74250000" *)
    input wire pix_clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 pix_reset RST" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME pix_reset, POLARITY ACTIVE_HIGH" *)
    input wire pix_reset,
    input wire framebuffer_enable,
    input wire frame_swap_request,
    output wire frame_swap_busy,
    output wire display_bank,
    output wire [31:0] render_base_addr,
    input wire palette_enable,
    input wire palette_we,
    input wire [7:0] palette_addr,
    input wire [23:0] palette_rgb,
    input wire palette_commit,
    output wire palette_busy,

    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARID" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME M_AXI, PROTOCOL AXI4, READ_WRITE_MODE READ_ONLY, ADDR_WIDTH 32, DATA_WIDTH 32, ID_WIDTH 4, FREQ_HZ 100000000" *)
    output wire [3:0] m_axi_arid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR" *) output wire [31:0] m_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLEN" *) output wire [7:0] m_axi_arlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARSIZE" *) output wire [2:0] m_axi_arsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARBURST" *) output wire [1:0] m_axi_arburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLOCK" *) output wire m_axi_arlock,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARCACHE" *) output wire [3:0] m_axi_arcache,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARPROT" *) output wire [2:0] m_axi_arprot,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARQOS" *) output wire [3:0] m_axi_arqos,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *) output wire m_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *) input wire m_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RID" *) input wire [3:0] m_axi_rid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *) input wire [31:0] m_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *) input wire [1:0] m_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RLAST" *) input wire m_axi_rlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *) input wire m_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *) output wire m_axi_rready,

    output wire [15:0] HDMI_R_D,
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 HDMI_R_CLK CLK" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME HDMI_R_CLK, FREQ_HZ 74250000" *)
    output wire HDMI_R_CLK,
    output wire HDMI_R_HSYNC,
    output wire HDMI_R_VSYNC,
    output wire HDMI_R_DE,
    output wire dma_error,
    output wire fifo_error
);
    assign m_axi_arid = 4'd0;
    assign m_axi_arlock = 1'b0;
    assign m_axi_arcache = 4'b0011;
    assign m_axi_arprot = 3'b000;
    assign m_axi_arqos = 4'b0000;

    wire dma_busy, dma_done, dma_fault;
    wire [31:0] words_read;
    wire fifo_wr_valid, fifo_wr_ready;
    wire [31:0] fifo_wr_data;
    wire fifo_rd_valid, fifo_rd_ready;
    wire [31:0] fifo_rd_data;
    wire fifo_wr_overflow, fifo_rd_underflow;
    wire [31:0] scanout_base_addr;
    localparam integer PIXELS_PER_WORD = INDEXED ? 4 : 1;
    localparam integer LINE_WORDS = SOURCE_WIDTH / PIXELS_PER_WORD;
    localparam integer FRAME_WORDS = LINE_WORDS * SOURCE_HEIGHT;
    localparam integer WORD_IDX_W = (LINE_WORDS > 1) ? $clog2(LINE_WORDS) : 1;

    axi_frame_reader #(.MAX_BURST_WORDS(16)) u_frame_reader (
        .clk(mem_clk), .reset(mem_reset), .start(!dma_busy),
        .base_addr(scanout_base_addr), .total_words(FRAME_WORDS),
        .busy(dma_busy), .done(dma_done), .error(dma_fault), .words_read(words_read),
        .m_axi_araddr(m_axi_araddr), .m_axi_arlen(m_axi_arlen),
        .m_axi_arsize(m_axi_arsize), .m_axi_arburst(m_axi_arburst),
        .m_axi_arvalid(m_axi_arvalid), .m_axi_arready(m_axi_arready),
        .m_axi_rdata(m_axi_rdata), .m_axi_rresp(m_axi_rresp),
        .m_axi_rlast(m_axi_rlast), .m_axi_rvalid(m_axi_rvalid), .m_axi_rready(m_axi_rready),
        .fifo_wr_valid(fifo_wr_valid), .fifo_wr_ready(fifo_wr_ready), .fifo_wr_data(fifo_wr_data)
    );

    async_fifo #(.DATA_W(32), .ADDR_W(11)) u_crossing_fifo (
        .wr_clk(mem_clk), .wr_reset(mem_reset), .wr_valid(fifo_wr_valid),
        .wr_ready(fifo_wr_ready), .wr_data(fifo_wr_data), .wr_overflow(fifo_wr_overflow),
        .rd_clk(pix_clk), .rd_reset(pix_reset), .rd_valid(fifo_rd_valid),
        .rd_ready(fifo_rd_ready), .rd_data(fifo_rd_data), .rd_underflow(fifo_rd_underflow)
    );

    wire hsync_n, vsync_n, de, frame_start, vblank_start;
    wire [11:0] x, y, src_x, src_y;
    wire source_visible, map_visible;
    video_timing #(
        .H_ACTIVE(OUT_W), .H_FRONT(H_FRONT), .H_SYNC(H_SYNC), .H_BACK(H_BACK),
        .V_ACTIVE(OUT_H), .V_FRONT(V_FRONT), .V_SYNC(V_SYNC), .V_BACK(V_BACK)
    ) u_timing (
        .pix_clk(pix_clk), .reset(pix_reset), .hsync_n(hsync_n), .vsync_n(vsync_n),
        .de(de), .x(x), .y(y), .frame_start(frame_start), .vblank_start(vblank_start)
    );
    nearest_neighbor_map #(
        .SRC_W(SOURCE_WIDTH), .SRC_H(SOURCE_HEIGHT), .SCALE(SCALE), .OUT_W(OUT_W), .OUT_H(OUT_H)
    ) u_map (.out_x(x), .out_y(y), .visible(map_visible), .src_x(src_x), .src_y(src_y));
    assign source_visible = de && map_visible;

    wire swap_bank_pix;
    wire palette_active_bank;
    (* ASYNC_REG = "TRUE" *) reg display_bank_mem1, display_bank_mem2;
    framebuffer_swap u_frame_swap (
        .mem_clk(mem_clk), .mem_reset(mem_reset), .request_swap(frame_swap_request),
        .swap_busy(frame_swap_busy), .display_bank(swap_bank_pix),
        .pix_clk(pix_clk), .pix_reset(pix_reset), .vblank_start(vblank_start)
    );
    always @(posedge mem_clk) begin
        if (mem_reset) begin display_bank_mem1 <= 1'b0; display_bank_mem2 <= 1'b0; end
        else begin display_bank_mem1 <= swap_bank_pix; display_bank_mem2 <= display_bank_mem1; end
    end
    assign display_bank = display_bank_mem2;
    assign scanout_base_addr = FRAME_BASE +
                              (display_bank_mem2 ? FRAMEBUFFER_SPACING : 32'd0);
    assign render_base_addr = FRAME_BASE +
                              (display_bank_mem2 ? 32'd0 : FRAMEBUFFER_SPACING);

    reg [31:0] line0 [0:LINE_WORDS-1];
    reg [31:0] line1 [0:LINE_WORDS-1];
    reg line0_valid, line1_valid;
    reg [7:0] line0_row, line1_row;
    reg [7:0] next_fill_row;
    reg fill_active, fill_bank;
    reg [WORD_IDX_W-1:0] fill_index;
    reg [7:0] display_row;
    reg line_display_bank;
    reg display_row_valid;
    wire bank_free = !line0_valid ? 1'b1 : (!line1_valid ? 1'b1 : 1'b0);
    wire free_bank = !line0_valid ? 1'b0 : 1'b1;
    assign fifo_rd_ready = fill_active && fifo_rd_valid;

    always @(posedge pix_clk) begin
        if (pix_reset) begin
            line0_valid <= 1'b0; line1_valid <= 1'b0;
            line0_row <= 0; line1_row <= 0; next_fill_row <= 0;
            fill_active <= 1'b0; fill_bank <= 1'b0; fill_index <= 0;
            display_row <= 8'hff; line_display_bank <= 1'b0; display_row_valid <= 1'b0;
        end else begin
            if (source_visible && (!display_row_valid || src_y[7:0] != display_row)) begin
                if (display_row_valid) begin
                    if (line_display_bank) line1_valid <= 1'b0;
                    else line0_valid <= 1'b0;
                end
                display_row <= src_y[7:0];
                display_row_valid <= 1'b1;
                if (line0_valid && line0_row == src_y[7:0]) begin line_display_bank <= 1'b0; end
                else if (line1_valid && line1_row == src_y[7:0]) begin line_display_bank <= 1'b1; end
                else display_row_valid <= 1'b0;
            end

            if (!fill_active && bank_free) begin
                fill_active <= 1'b1;
                fill_bank <= free_bank;
                fill_index <= 0;
            end
            if (fill_active && fifo_rd_valid && fifo_rd_ready) begin
                if (fill_bank) line1[fill_index] <= fifo_rd_data;
                else line0[fill_index] <= fifo_rd_data;
                if (fill_index == LINE_WORDS-1) begin
                    if (fill_bank) begin line1_row <= next_fill_row; line1_valid <= 1'b1; end
                    else begin line0_row <= next_fill_row; line0_valid <= 1'b1; end
                    fill_index <= 0;
                    fill_active <= 1'b0;
                    if (next_fill_row == SOURCE_HEIGHT-1) next_fill_row <= 0;
                    else next_fill_row <= next_fill_row + 1'b1;
                end else fill_index <= fill_index + 1'b1;
            end
        end
    end

    reg [31:0] fb_pixel;
    wire [11:0] src_word_x = INDEXED ? (src_x >> 2) : src_x;
    wire [WORD_IDX_W-1:0] src_word = src_word_x[WORD_IDX_W-1:0];
    always @* begin
        // Select by the current scan coordinate, not the registered display
        // bank. The latter changes on a row boundary and would make the first
        // pixel of every newly selected row come from the previous bank.
        if (!source_visible) fb_pixel = 32'h00000000;
        else if (line0_valid && line0_row == src_y[7:0])
            fb_pixel = line0[src_word];
        else if (line1_valid && line1_row == src_y[7:0])
            fb_pixel = line1[src_word];
        else fb_pixel = 32'h00000000;
    end

    // Little-endian byte lane of the current pixel within its word.
    wire [7:0] fb_index = INDEXED ? (fb_pixel >> {src_x[1:0], 3'b000}) : fb_pixel[7:0];
    wire [23:0] palette_rd_rgb;
    palette_lut u_palette (
        .cfg_clk(mem_clk), .cfg_reset(mem_reset), .cfg_we(palette_we),
        .cfg_addr(palette_addr), .cfg_rgb(palette_rgb), .cfg_commit(palette_commit),
        .cfg_busy(palette_busy), .pix_clk(pix_clk), .pix_reset(pix_reset),
        .vblank_start(vblank_start), .rd_index(fb_index),
        .rd_rgb(palette_rd_rgb), .active_bank(palette_active_bank)
    );
    wire [23:0] bars_rgb;
    colorbar_rgb #(.H_ACTIVE(OUT_W)) u_bars (.x(x), .rgb(bars_rgb));
    reg [23:0] fb_rgb_d, bars_rgb_d;
    reg de_d, hsync_d, vsync_d;
    reg [11:0] x_d;
    always @(posedge pix_clk) begin
        if (pix_reset) begin
            fb_rgb_d <= 0; bars_rgb_d <= 0; de_d <= 0;
            hsync_d <= 1; vsync_d <= 1; x_d <= 0;
        end else begin
            fb_rgb_d <= fb_pixel[23:0];
            bars_rgb_d <= bars_rgb;
            de_d <= de; hsync_d <= hsync_n; vsync_d <= vsync_n; x_d <= x;
        end
    end
    wire [23:0] rgb = framebuffer_enable ?
                      ((INDEXED || palette_enable) ? palette_rd_rgb : fb_rgb_d) : bars_rgb_d;
    wire out_de, out_hsync_n, out_vsync_n, out_valid;
    wire [15:0] ycbcr;
    rgb_to_ycbcr422 u_converter (
        .pix_clk(pix_clk), .reset(pix_reset), .in_de(de_d), .in_hsync_n(hsync_d), .in_vsync_n(vsync_d),
        .in_x(x_d), .in_rgb(rgb), .out_de(out_de), .out_hsync_n(out_hsync_n),
        .out_vsync_n(out_vsync_n), .out_ycbcr(ycbcr), .out_valid(out_valid)
    );
    assign HDMI_R_D = ycbcr;
    assign HDMI_R_CLK = pix_clk;
    assign HDMI_R_HSYNC = out_hsync_n;
    assign HDMI_R_VSYNC = out_vsync_n;
    assign HDMI_R_DE = out_de;
    assign dma_error = dma_fault;
    assign fifo_error = fifo_wr_overflow | fifo_rd_underflow;
endmodule
