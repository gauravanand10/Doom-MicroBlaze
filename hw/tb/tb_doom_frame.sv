`timescale 1ns/1ps
// Full-size frame test: a real DOOM frame (8-bit indices + palette, dumped by
// the MicroBlaze build) is scanned out of a DDR model through the production
// 1280x720p60 INDEXED pipeline at 100 MHz / 74.25 MHz. One complete active
// frame of HDMI_R_D (YCbCr 4:2:2) is written to hdmi_capture.hex, and
// tools/hdmi_frame_check.py compares it word by word with a bit-exact model
// and renders what the monitor would show.
module tb_doom_frame;
    localparam [31:0] FRAME_BASE = 32'h8010_0000;
    reg mem_clk = 0, pix_clk = 0, mem_reset = 1, pix_reset = 1;
    reg framebuffer_enable = 0, frame_swap_request = 0, palette_enable = 0;
    reg palette_we = 0, palette_commit = 0;
    reg [7:0] palette_addr = 0;
    reg [23:0] palette_rgb = 0;
    always #5 mem_clk = ~mem_clk;          // 100 MHz
    always #6.734 pix_clk = ~pix_clk;      // 74.25 MHz

    reg [31:0] fb_words [0:15999];
    reg [23:0] palette [0:255];
    initial begin
        $readmemh("doom_frame_words.hex", fb_words);
        $readmemh("doom_frame_pal.hex", palette);
    end

    wire [3:0] arid; wire [31:0] araddr; wire [7:0] arlen; wire [2:0] arsize;
    wire [1:0] arburst; wire arlock; wire [3:0] arcache; wire [2:0] arprot; wire [3:0] arqos;
    wire arvalid; wire arready = 1'b1;
    reg [3:0] rid = 0; reg [31:0] rdata = 0; wire [1:0] rresp = 2'b00;
    reg rlast = 0, rvalid = 0; wire rready;
    reg [7:0] beats_left = 0; reg [31:0] burst_addr = 0;
    wire [15:0] HDMI_R_D; wire HDMI_R_CLK, HDMI_R_HSYNC, HDMI_R_VSYNC, HDMI_R_DE;
    wire dma_error, fifo_error, frame_swap_busy, display_bank, palette_busy;
    wire [31:0] render_base_addr;

    kc705_video_system #(.FRAME_BASE(FRAME_BASE), .INDEXED(1)) dut (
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

    // Both scanout banks alias the same frame image.
    function [31:0] mem_word(input [31:0] address);
        mem_word = fb_words[((address - FRAME_BASE) & 32'h3FFFF) >> 2];
    endfunction
    always @(posedge mem_clk) begin
        if (mem_reset) begin
            rvalid <= 0; rlast <= 0; beats_left <= 0; burst_addr <= 0; rdata <= 0;
        end else if (arvalid && arready) begin
            rvalid <= 1; beats_left <= arlen; burst_addr <= araddr;
            rdata <= mem_word(araddr); rlast <= (arlen == 0);
        end else if (rvalid && rready) begin
            if (beats_left == 0) begin rvalid <= 0; rlast <= 0; end
            else begin
                beats_left <= beats_left - 1'b1;
                burst_addr <= burst_addr + 4;
                rdata <= mem_word(burst_addr + 4);
                rlast <= (beats_left == 1);
            end
        end
    end

    integer i, fd, captured, hs_pulses;
    initial begin
        repeat (10) @(posedge mem_clk);
        mem_reset <= 0; pix_reset <= 0;
        repeat (10) @(posedge mem_clk);
        for (i = 0; i < 256; i = i + 1) begin
            @(posedge mem_clk);
            palette_we <= 1; palette_addr <= i[7:0]; palette_rgb <= palette[i];
        end
        @(posedge mem_clk); palette_we <= 0;
        repeat (4) @(posedge mem_clk);
        palette_commit <= 1; @(posedge mem_clk); palette_commit <= 0;
        repeat (4) @(posedge mem_clk);
        while (palette_busy) @(posedge mem_clk);
        framebuffer_enable <= 1;
        repeat (2) @(negedge HDMI_R_VSYNC);
        fd = $fopen("hdmi_capture.hex", "w");
        while (HDMI_R_DE !== 1'b1) begin @(posedge pix_clk); #0.1; end
        captured = 0;
        while (captured < 1280*720) begin
            if (HDMI_R_DE) begin
                $fdisplay(fd, "%04h", HDMI_R_D);
                captured = captured + 1;
            end
            @(posedge pix_clk); #0.1;
        end
        $fclose(fd);
        if (dma_error || fifo_error) $fatal(1, "DMA/FIFO diagnostic asserted during the frame");
        $display("PASS tb_doom_frame captured %0d active pixels (1280x720) without DMA/FIFO errors", captured);
        $finish;
    end
endmodule
