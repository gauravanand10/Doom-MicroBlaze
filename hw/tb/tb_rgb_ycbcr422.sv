`timescale 1ns/1ps
module tb_rgb_ycbcr422;
    reg clk=0,reset=1,in_de=0,in_hs=1,in_vs=1;
    reg [11:0] in_x=0;
    reg [23:0] in_rgb=0;
    wire out_de,out_hs,out_vs,out_valid;
    wire [15:0] out_ycbcr;
    integer fd,rc,rr0,gg0,bb0,rr1,gg1,bb1,exp0,exp1,case_id=0;
    reg [23:0] p0,p1;
    always #5 clk=~clk;
    rgb_to_ycbcr422 dut(.pix_clk(clk),.reset(reset),.in_de(in_de),.in_hsync_n(in_hs),.in_vsync_n(in_vs),
       .in_x(in_x),.in_rgb(in_rgb),.out_de(out_de),.out_hsync_n(out_hs),.out_vsync_n(out_vs),
       .out_ycbcr(out_ycbcr),.out_valid(out_valid));
    initial begin
        repeat(3) @(posedge clk); #1 reset=0;
        fd=$fopen("rgb_vectors.txt","r"); if(!fd) $fatal(1,"cannot open C reference vectors");
        while(!$feof(fd)) begin
            rc=$fscanf(fd,"%d %d %d %d %d %d %d %d\n",rr0,gg0,bb0,rr1,gg1,bb1,exp0,exp1);
            if(rc==8) begin
                p0={rr0[7:0],gg0[7:0],bb0[7:0]}; p1={rr1[7:0],gg1[7:0],bb1[7:0]};
                @(negedge clk); in_de=1; in_x=0; in_rgb=p0;
                @(negedge clk); in_x=1; in_rgb=p1;
                @(posedge clk); #1;
                if(!out_de || !out_valid || out_ycbcr!==exp0[15:0]) $fatal(1,"pair %0d first mismatch got=%h expected=%h",case_id,out_ycbcr,exp0[15:0]);
                @(negedge clk); in_x=2; in_rgb=24'h112233;
                @(posedge clk); #1;
                if(!out_de || !out_valid || out_ycbcr!==exp1[15:0]) $fatal(1,"pair %0d second mismatch got=%h expected=%h",case_id,out_ycbcr,exp1[15:0]);
                case_id=case_id+1;
            end
        end
        $fclose(fd); in_de=0;
        if(case_id!=8) $fatal(1,"expected 8 C reference cases, got %0d",case_id);
        $display("PASS tb_rgb_ycbcr422 C vectors=%0d",case_id); $finish;
    end
endmodule

