`timescale 1ns/1ps
module tb_colorbar_rgb;
 reg [11:0] x; wire [23:0] rgb;
 colorbar_rgb dut(.x(x),.rgb(rgb));
 task check(input [11:0] pos,input [23:0] color);
   begin x=pos;#1;if(rgb!==color)$fatal(1,"bar at x=%0d got=%h expected=%h",pos,rgb,color);end
 endtask
 initial begin
  check(0,24'hffffff);check(183,24'hffff00);check(366,24'h00ffff);
  check(549,24'h00ff00);check(732,24'hff00ff);check(915,24'hff0000);check(1098,24'h0000ff);
  $display("PASS tb_colorbar_rgb seven bars");$finish;
 end
endmodule
