`timescale 1ns/1ps
module tb_palette_lut;
    reg cfg_clk=0,pix_clk=0,cfg_reset=1,pix_reset=1,cfg_we=0,cfg_commit=0,vblank_start=0;
    reg [7:0] cfg_addr=0,rd_index=8'd5; reg [23:0] cfg_rgb=0;
    wire busy; wire [23:0] rd_rgb; wire active_bank;
    always #5 cfg_clk=~cfg_clk; always #7 pix_clk=~pix_clk;
    palette_lut dut(.cfg_clk(cfg_clk),.cfg_reset(cfg_reset),.cfg_we(cfg_we),.cfg_addr(cfg_addr),.cfg_rgb(cfg_rgb),
       .cfg_commit(cfg_commit),.cfg_busy(busy),.pix_clk(pix_clk),.pix_reset(pix_reset),
       .vblank_start(vblank_start),.rd_index(rd_index),.rd_rgb(rd_rgb),.active_bank(active_bank));
    task write_palette(input [23:0] color);
      begin @(negedge cfg_clk); cfg_addr=8'd5; cfg_rgb=color; cfg_we=1; @(negedge cfg_clk); cfg_we=0; end
    endtask
    task request_commit;
      begin @(negedge cfg_clk); cfg_commit=1; @(negedge cfg_clk); cfg_commit=0; wait(busy==1); end
    endtask
    task pulse_vblank;
      begin @(negedge pix_clk); vblank_start=1; @(negedge pix_clk); vblank_start=0; end
    endtask
    initial begin
      repeat(3) @(posedge cfg_clk); #1 cfg_reset=0; pix_reset=0;
      repeat(5) @(posedge pix_clk);
      if(rd_rgb!==24'h000000 || active_bank!==0) $fatal(1,"palette reset state invalid");
      write_palette(24'h12abef); request_commit();
      repeat(6) @(posedge pix_clk);
      if(active_bank!==0 || rd_rgb!==24'h000000) $fatal(1,"palette changed before vblank");
      pulse_vblank(); wait(busy==0); repeat(4) @(posedge pix_clk);
      if(active_bank!==1 || rd_rgb!==24'h12abef) $fatal(1,"first palette commit failed rgb=%h",rd_rgb);
      write_palette(24'hd04020); request_commit();
      repeat(3) @(posedge pix_clk);
      if(active_bank!==1 || rd_rgb!==24'h12abef) $fatal(1,"active palette tore before blank");
      pulse_vblank(); wait(busy==0); repeat(4) @(posedge pix_clk);
      if(active_bank!==0 || rd_rgb!==24'hd04020) $fatal(1,"second palette commit failed rgb=%h",rd_rgb);
      $display("PASS tb_palette_lut vblank-safe commits"); $finish;
    end
endmodule
