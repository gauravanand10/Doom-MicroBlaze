`timescale 1ns/1ps
module tb_nearest_neighbor_map;
    reg [11:0] x=0,y=0; wire visible; wire [11:0] sx,sy;
    nearest_neighbor_map dut(.out_x(x),.out_y(y),.visible(visible),.src_x(sx),.src_y(sy));
    initial begin
      x=0;y=0;#1;if(visible)$fatal(1,"pillarbox should be blank");
      x=160;y=60;#1;if(!visible||sx!=0||sy!=0)$fatal(1,"top-left source mapping");
      x=162;y=62;#1;if(!visible||sx!=0||sy!=0)$fatal(1,"3x scale mapping");
      x=163;y=63;#1;if(!visible||sx!=1||sy!=1)$fatal(1,"source step mapping");
      x=1119;y=659;#1;if(!visible||sx!=319||sy!=199)$fatal(1,"bottom-right source mapping");
      x=1120;y=660;#1;if(visible)$fatal(1,"letterbox boundary should be blank");
      $display("PASS tb_nearest_neighbor_map 320x200 x3 centered in 1280x720");$finish;
    end
endmodule
