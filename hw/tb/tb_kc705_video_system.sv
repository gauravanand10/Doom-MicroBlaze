`timescale 1ns/1ps
module tb_kc705_video_system;
    localparam integer OUT_W = 8;
    localparam integer OUT_H = 4;
    localparam integer SOURCE_W = 4;
    localparam integer SOURCE_H = 2;
    localparam integer FRAME_PIXELS = OUT_W*OUT_H;
    reg mem_clk = 0;
    reg pix_clk = 0;
    reg mem_reset = 1;
    reg pix_reset = 1;
    reg framebuffer_enable = 0;
    reg frame_swap_request = 0;
    reg palette_enable = 0;
    reg palette_we = 0;
    reg [7:0] palette_addr = 0;
    reg [23:0] palette_rgb = 0;
    reg palette_commit = 0;
    always #5 mem_clk = ~mem_clk;
    always #7 pix_clk = ~pix_clk;

    wire [3:0] arid;
    wire [31:0] araddr;
    wire [7:0] arlen;
    wire [2:0] arsize;
    wire [1:0] arburst;
    wire arlock;
    wire [3:0] arcache;
    wire [2:0] arprot;
    wire [3:0] arqos;
    wire arvalid;
    wire arready = 1'b1;
    reg [3:0] rid = 0;
    reg [31:0] rdata = 0;
    wire [1:0] rresp = 2'b00;
    reg rlast = 0;
    reg rvalid = 0;
    wire rready;
    reg [7:0] beats_left = 0;
    reg [31:0] burst_addr = 0;
    wire [15:0] HDMI_R_D;
    wire HDMI_R_CLK, HDMI_R_HSYNC, HDMI_R_VSYNC, HDMI_R_DE;
    wire dma_error, fifo_error;
    wire frame_swap_busy, display_bank, palette_busy;
    wire [31:0] render_base_addr;

    kc705_video_system #(
        .FRAME_BASE(32'h80000000), .INDEXED(0),
        .SOURCE_WIDTH(SOURCE_W), .SOURCE_HEIGHT(SOURCE_H), .SCALE(2),
        .OUT_W(OUT_W), .OUT_H(OUT_H), .H_FRONT(1), .H_SYNC(1), .H_BACK(1),
        .V_FRONT(1), .V_SYNC(1), .V_BACK(1)
    ) dut (
        .mem_clk(mem_clk), .mem_reset(mem_reset), .pix_clk(pix_clk), .pix_reset(pix_reset),
        .framebuffer_enable(framebuffer_enable), .frame_swap_request(frame_swap_request),
        .frame_swap_busy(frame_swap_busy), .display_bank(display_bank),
        .render_base_addr(render_base_addr), .palette_enable(palette_enable),
        .palette_we(palette_we), .palette_addr(palette_addr), .palette_rgb(palette_rgb),
        .palette_commit(palette_commit), .palette_busy(palette_busy),
        .m_axi_arid(arid), .m_axi_araddr(araddr),
        .m_axi_arlen(arlen), .m_axi_arsize(arsize), .m_axi_arburst(arburst),
        .m_axi_arlock(arlock), .m_axi_arcache(arcache), .m_axi_arprot(arprot),
        .m_axi_arqos(arqos), .m_axi_arvalid(arvalid), .m_axi_arready(arready),
        .m_axi_rid(rid), .m_axi_rdata(rdata), .m_axi_rresp(rresp), .m_axi_rlast(rlast),
        .m_axi_rvalid(rvalid), .m_axi_rready(rready), .HDMI_R_D(HDMI_R_D),
        .HDMI_R_CLK(HDMI_R_CLK), .HDMI_R_HSYNC(HDMI_R_HSYNC),
        .HDMI_R_VSYNC(HDMI_R_VSYNC), .HDMI_R_DE(HDMI_R_DE),
        .dma_error(dma_error), .fifo_error(fifo_error)
    );

    function [31:0] memory_pixel(input [31:0] address);
        integer pixel_index;
        integer gray;
        begin
            pixel_index = (address - 32'h80000000) >> 2;
            gray = 20 + pixel_index * 20;
            memory_pixel = {8'h00, gray[7:0], gray[7:0], gray[7:0]};
        end
    endfunction

    // AXI read memory model: return a distinct grayscale value for every source
    // pixel so scanout order and 2x nearest-neighbor replication are observable.
    always @(posedge mem_clk) begin
        if (mem_reset) begin
            rvalid <= 0;
            rlast <= 0;
            beats_left <= 0;
            burst_addr <= 0;
            rdata <= 0;
        end else if (arvalid && arready) begin
            rvalid <= 1;
            beats_left <= arlen;
            burst_addr <= araddr;
            rdata <= memory_pixel(araddr);
            rlast <= (arlen == 0);
        end else if (rvalid && rready) begin
            if (beats_left == 0) begin
                rvalid <= 0;
                rlast <= 0;
            end else begin
                beats_left <= beats_left - 1'b1;
                burst_addr <= burst_addr + 4;
                rdata <= memory_pixel(burst_addr + 4);
                rlast <= (beats_left == 1);
            end
        end
    end

    integer active_pixels;
    integer bad_pixels;
    integer frame_sample;
    integer source_index;
    integer source_gray;
    integer expected_y;
    initial begin
        repeat (8) @(posedge mem_clk);
        mem_reset <= 0;
        pix_reset <= 0;
        repeat (500) @(posedge pix_clk);

        // The tiny mode has 8x4 active pixels and a 3-pixel/line, 3-line/frame
        // blanking region. Over exactly two raster periods the count must match.
        framebuffer_enable <= 0;
        active_pixels = 0;
        repeat (2*(OUT_W+3)*(OUT_H+3)) begin
            @(posedge pix_clk); #1;
            if (HDMI_R_DE) active_pixels = active_pixels + 1;
        end
        if (active_pixels != 2*FRAME_PIXELS)
            $fatal(1,"color-bar active pixel count %0d expected %0d",active_pixels,2*FRAME_PIXELS);

        framebuffer_enable <= 1;
        @(negedge HDMI_R_VSYNC);
        while (HDMI_R_DE !== 1'b1) begin @(posedge pix_clk); #1; end
        active_pixels = 0;
        bad_pixels = 0;
        while (active_pixels < 2*FRAME_PIXELS) begin
            if (HDMI_R_DE) begin
                frame_sample = active_pixels % FRAME_PIXELS;
                source_index = ((frame_sample / OUT_W) / 2) * SOURCE_W +
                               ((frame_sample % OUT_W) / 2);
                source_gray = 20 + source_index * 20;
                expected_y = ((220 * source_gray + 128) >> 8) + 16;
                if (HDMI_R_D[7:0] !== expected_y[7:0] ||
                    HDMI_R_D[15:8] !== 8'd128) begin
                    $display("PIXEL mismatch sample=%0d source=%0d got=%h expected={80,%02x}",
                             frame_sample,source_index,HDMI_R_D,expected_y[7:0]);
                    bad_pixels = bad_pixels + 1;
                end
                active_pixels = active_pixels + 1;
            end
            @(posedge pix_clk); #1;
        end
        if (bad_pixels != 0)
            $fatal(1,"%0d pixels disagree with the scaled row-major reference",bad_pixels);
        if (dma_error || fifo_error)
            $fatal(1,"DMA/FIFO diagnostic asserted dma=%0b fifo=%0b",dma_error,fifo_error);
        $display("PASS: integrated scanout row order, 2x scaling, pixel data, bars and DMA/FIFO diagnostics");
        $finish;
    end
endmodule
