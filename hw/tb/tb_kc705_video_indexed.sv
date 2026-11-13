`timescale 1ns/1ps
// INDEXED=1 scanout: DDR bytes are 8-bit palette indices packed four per
// little-endian word. Loads a palette through the vblank-committed LUT, then
// checks every active output pixel of two frames against the scaled,
// palette-mapped reference (grey palette -> exact BT.601 limited-range Y).
module tb_kc705_video_indexed;
    localparam integer SOURCE_W = 8;      // two words per line
    localparam integer SOURCE_H = 3;
    localparam integer SCALE = 2;
    localparam integer OUT_W = 16;
    localparam integer OUT_H = 6;
    localparam integer FRAME_PIXELS = OUT_W*OUT_H;
    reg mem_clk = 0, pix_clk = 0, mem_reset = 1, pix_reset = 1;
    reg framebuffer_enable = 0, frame_swap_request = 0, palette_enable = 0;
    reg palette_we = 0, palette_commit = 0;
    reg [7:0] palette_addr = 0;
    reg [23:0] palette_rgb = 0;
    always #5 mem_clk = ~mem_clk;
    always #7 pix_clk = ~pix_clk;

    wire [3:0] arid; wire [31:0] araddr; wire [7:0] arlen; wire [2:0] arsize;
    wire [1:0] arburst; wire arlock; wire [3:0] arcache; wire [2:0] arprot; wire [3:0] arqos;
    wire arvalid; wire arready = 1'b1;
    reg [3:0] rid = 0; reg [31:0] rdata = 0; wire [1:0] rresp = 2'b00;
    reg rlast = 0, rvalid = 0; wire rready;
    reg [7:0] beats_left = 0; reg [31:0] burst_addr = 0;
    wire [15:0] HDMI_R_D; wire HDMI_R_CLK, HDMI_R_HSYNC, HDMI_R_VSYNC, HDMI_R_DE;
    wire dma_error, fifo_error, frame_swap_busy, display_bank, palette_busy;
    wire [31:0] render_base_addr;

    kc705_video_system #(
        .FRAME_BASE(32'h80000000), .INDEXED(1),
        .SOURCE_WIDTH(SOURCE_W), .SOURCE_HEIGHT(SOURCE_H), .SCALE(SCALE),
        .OUT_W(OUT_W), .OUT_H(OUT_H), .H_FRONT(1), .H_SYNC(1), .H_BACK(1),
        .V_FRONT(1), .V_SYNC(1), .V_BACK(1)
    ) dut (
        .mem_clk(mem_clk), .mem_reset(mem_reset), .pix_clk(pix_clk), .pix_reset(pix_reset),
        .framebuffer_enable(framebuffer_enable), .frame_swap_request(frame_swap_request),
        .frame_swap_busy(frame_swap_busy), .display_bank(display_bank),
        .render_base_addr(render_base_addr), .palette_enable(palette_enable),
        .palette_we(palette_we), .palette_addr(palette_addr), .palette_rgb(palette_rgb),
        .palette_commit(palette_commit), .palette_busy(palette_busy),
        .m_axi_arid(arid), .m_axi_araddr(araddr), .m_axi_arlen(arlen), .m_axi_arsize(arsize),
        .m_axi_arburst(arburst), .m_axi_arlock(arlock), .m_axi_arcache(arcache),
        .m_axi_arprot(arprot), .m_axi_arqos(arqos), .m_axi_arvalid(arvalid),
        .m_axi_arready(arready), .m_axi_rid(rid), .m_axi_rdata(rdata), .m_axi_rresp(rresp),
        .m_axi_rlast(rlast), .m_axi_rvalid(rvalid), .m_axi_rready(rready),
        .HDMI_R_D(HDMI_R_D), .HDMI_R_CLK(HDMI_R_CLK), .HDMI_R_HSYNC(HDMI_R_HSYNC),
        .HDMI_R_VSYNC(HDMI_R_VSYNC), .HDMI_R_DE(HDMI_R_DE),
        .dma_error(dma_error), .fifo_error(fifo_error)
    );

    // Pixel n of the frame holds index (37*n + 11) mod 256: distinct per pixel.
    function [7:0] pixel_index(input integer n);
        pixel_index = (37*n + 11) % 256;
    endfunction
    function [31:0] memory_word(input [31:0] address);
        integer n;
        begin
            n = (address - 32'h80000000);    // byte offset of byte lane 0
            memory_word = {pixel_index(n+3), pixel_index(n+2), pixel_index(n+1), pixel_index(n)};
        end
    endfunction
    // Grey palette with a twist: entry i -> grey (255 - i).
    function [7:0] palette_grey(input [7:0] i);
        palette_grey = 8'd255 - i;
    endfunction

    always @(posedge mem_clk) begin
        if (mem_reset) begin
            rvalid <= 0; rlast <= 0; beats_left <= 0; burst_addr <= 0; rdata <= 0;
        end else if (arvalid && arready) begin
            rvalid <= 1; beats_left <= arlen; burst_addr <= araddr;
            rdata <= memory_word(araddr); rlast <= (arlen == 0);
        end else if (rvalid && rready) begin
            if (beats_left == 0) begin rvalid <= 0; rlast <= 0; end
            else begin
                beats_left <= beats_left - 1'b1;
                burst_addr <= burst_addr + 4;
                rdata <= memory_word(burst_addr + 4);
                rlast <= (beats_left == 1);
            end
        end
    end

    integer i, active, bad, sample, src_index, grey, expected_y;
    initial begin
        repeat (8) @(posedge mem_clk);
        mem_reset <= 0; pix_reset <= 0;
        repeat (20) @(posedge mem_clk);
        // Write all 256 entries into the inactive bank, then commit at vblank.
        for (i = 0; i < 256; i = i + 1) begin
            @(posedge mem_clk);
            palette_we <= 1; palette_addr <= i[7:0];
            palette_rgb <= {3{palette_grey(i[7:0])}};
        end
        @(posedge mem_clk); palette_we <= 0;
        repeat (4) @(posedge mem_clk);
        palette_commit <= 1; @(posedge mem_clk); palette_commit <= 0;
        repeat (4) @(posedge mem_clk);
        while (palette_busy) @(posedge mem_clk);

        framebuffer_enable <= 1;
        repeat (3) @(negedge HDMI_R_VSYNC);   // settle: line buffers primed from frame start
        while (HDMI_R_DE !== 1'b1) begin @(posedge pix_clk); #1; end
        active = 0; bad = 0;
        while (active < 2*FRAME_PIXELS) begin
            if (HDMI_R_DE) begin
                sample = active % FRAME_PIXELS;
                src_index = ((sample / OUT_W) / SCALE) * SOURCE_W + ((sample % OUT_W) / SCALE);
                grey = palette_grey(pixel_index(src_index));
                expected_y = ((220 * grey + 128) >> 8) + 16;
                if (HDMI_R_D[7:0] !== expected_y[7:0] || HDMI_R_D[15:8] !== 8'd128) begin
                    if (bad < 10)
                        $display("PIXEL mismatch sample=%0d src=%0d idx=%0d got=%h expected={80,%02x}",
                                 sample, src_index, pixel_index(src_index), HDMI_R_D, expected_y[7:0]);
                    bad = bad + 1;
                end
                active = active + 1;
            end
            @(posedge pix_clk); #1;
        end
        if (bad != 0) $fatal(1, "%0d indexed pixels disagree with the palette reference", bad);
        if (dma_error || fifo_error) $fatal(1, "DMA/FIFO diagnostic asserted");
        $display("PASS tb_kc705_video_indexed 8-bit packed indices, byte order, palette LUT, %0dx scaling, %0d pixels",
                 SCALE, active);
        $finish;
    end
endmodule
