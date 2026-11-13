`timescale 1ns/1ps
module tb_axi_video_ctrl;
    reg aclk = 0, aresetn = 0;
    reg [7:0] awaddr = 0, araddr = 0;
    reg awvalid = 0, wvalid = 0, bready = 0, arvalid = 0, rready = 0;
    reg [31:0] wdata = 0;
    reg [3:0] wstrb = 4'hf;
    wire awready, wready, bvalid, arready, rvalid;
    wire [1:0] bresp, rresp;
    wire [31:0] rdata;
    wire swap_request, palette_enable, scanout_enable, palette_we, palette_commit;
    wire [7:0] palette_addr;
    wire [23:0] palette_rgb;
    reg swap_busy = 0, display_bank = 0, palette_busy = 0;
    reg [31:0] render_base_addr = 32'h80140000;
    integer swap_pulses = 0, palette_write_pulses = 0, commit_pulses = 0;

    always #5 aclk = ~aclk;
    always @(posedge aclk) if (aresetn) begin
        if (swap_request) swap_pulses = swap_pulses + 1;
        if (palette_we) palette_write_pulses = palette_write_pulses + 1;
        if (palette_commit) commit_pulses = commit_pulses + 1;
    end

    axi_video_ctrl dut (
        .aclk(aclk), .aresetn(aresetn),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
        .s_axi_bresp(bresp), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
        .s_axi_araddr(araddr), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
        .s_axi_rdata(rdata), .s_axi_rresp(rresp), .s_axi_rvalid(rvalid), .s_axi_rready(rready),
        .swap_request(swap_request), .swap_busy(swap_busy), .display_bank(display_bank),
        .render_base_addr(render_base_addr), .palette_enable(palette_enable),
        .scanout_enable(scanout_enable),
        .palette_we(palette_we), .palette_addr(palette_addr), .palette_rgb(palette_rgb),
        .palette_commit(palette_commit), .palette_busy(palette_busy)
    );

    task write_reg(input [7:0] address, input [31:0] value, input [3:0] strobe);
        begin
            @(negedge aclk); awaddr=address; awvalid=1; wdata=value; wstrb=strobe; wvalid=1;
            while (!(awready && wready)) @(negedge aclk);
            @(posedge aclk); #1;
            @(negedge aclk); awvalid=0; wvalid=0;
            while (!bvalid) @(negedge aclk);
            bready=1; @(posedge aclk); #1;
            if (bresp !== 2'b00) $fatal(1,"write response error at %h",address);
            @(negedge aclk); bready=0;
        end
    endtask

    task read_reg(input [7:0] address, output [31:0] value);
        begin
            @(negedge aclk); araddr=address; arvalid=1;
            while (!arready) @(negedge aclk);
            @(posedge aclk); #1;
            @(negedge aclk); arvalid=0;
            while (!rvalid) @(negedge aclk);
            value=rdata;
            if (rresp !== 2'b00) $fatal(1,"read response error at %h",address);
            rready=1; @(posedge aclk); #1;
            @(negedge aclk); rready=0;
        end
    endtask

    reg [31:0] value;
    initial begin
        repeat (4) @(posedge aclk); #1 aresetn=1;
        write_reg(8'h00,32'h00000002,4'h1);
        if (palette_enable !== 1'b1) $fatal(1,"palette enable did not latch");
        read_reg(8'h00,value);
        if (value !== 32'h2) $fatal(1,"CTRL readback %h",value);
        if (scanout_enable !== 1'b0) $fatal(1,"scanout must stay disabled (bars) until enabled");
        write_reg(8'h00,32'h00000006,4'h1);
        if (scanout_enable !== 1'b1 || palette_enable !== 1'b1) $fatal(1,"scanout enable did not latch");
        read_reg(8'h00,value);
        if (value !== 32'h6) $fatal(1,"CTRL readback with scanout %h",value);

        write_reg(8'h14,32'h0000005a,4'hf);
        write_reg(8'h18,32'h0012abcd,4'hf);
        if (palette_addr !== 8'h00 || palette_rgb !== 24'h000000)
            $fatal(1,"palette values should be staged until the write pulse");
        write_reg(8'h20,32'h1,4'h1);
        if (palette_write_pulses != 1 || palette_addr !== 8'h5a || palette_rgb !== 24'h12abcd)
            $fatal(1,"palette write pulse or payload incorrect");
        read_reg(8'h14,value); if (value !== 32'h5a) $fatal(1,"palette address readback %h",value);
        read_reg(8'h18,value); if (value !== 32'h0012abcd) $fatal(1,"palette RGB readback %h",value);

        write_reg(8'h0c,32'h1,4'h1);
        if (commit_pulses != 1) $fatal(1,"palette commit was not pulsed");
        palette_busy=1;
        write_reg(8'h0c,32'h1,4'h1);
        if (commit_pulses != 1) $fatal(1,"busy palette accepted another commit");
        read_reg(8'h04,value);
        if (value[2:0] !== 3'b100) $fatal(1,"STATUS palette busy field incorrect: %h",value);
        palette_busy=0;

        read_reg(8'h08,value);
        if (value !== 32'h80140000) $fatal(1,"render base readback %h",value);
        display_bank=1; swap_busy=1;
        read_reg(8'h04,value);
        if (value[1:0] !== 2'b11) $fatal(1,"STATUS bank/busy incorrect: %h",value);
        write_reg(8'h00,32'h1,4'h1);
        if (swap_pulses != 0) $fatal(1,"swap request accepted while busy");
        swap_busy=0;
        write_reg(8'h00,32'h1,4'h1);
        if (swap_pulses != 1) $fatal(1,"swap request pulse missing");

        $display("PASS tb_axi_video_ctrl AXI-Lite swap, status, scanout enable, palette write and vblank commit control");
        $finish;
    end
endmodule
