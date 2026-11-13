`timescale 1ns/1ps
module tb_axi_blit_accel;
  reg clk=0,aresetn=0;
  reg [5:0] s_awaddr=0,s_araddr=0; reg s_awvalid=0,s_wvalid=0,s_bready=0,s_arvalid=0,s_rready=0;
  reg [31:0] s_wdata=0; reg [3:0] s_wstrb=4'hf;
  wire s_awready,s_wready,s_bvalid,s_arready,s_rvalid; wire [1:0] s_bresp,s_rresp; wire [31:0] s_rdata,ma,wa,wd;
  wire [7:0] arlen,awlen; wire [2:0] arsize,awsize; wire [1:0] arburst,awburst; wire arvalid,rready,awvalid,wlast,wvalid,bready,irq; wire [3:0] wstrb;
  reg arready=1,awready=1,wready=1; reg [31:0] rdata=0; reg [1:0] rresp=0,bresp=0; reg rlast=1,rvalid=0,bvalid=0;
  reg [31:0] mem[0:255]; reg [31:0] pending_waddr=0; reg force_read_error=0,force_write_error=0;
  integer i;
  always #5 clk=~clk;
  axi_blit_accel dut(.aclk(clk),.aresetn(aresetn),.s_axi_awaddr(s_awaddr),.s_axi_awvalid(s_awvalid),.s_axi_awready(s_awready),
    .s_axi_wdata(s_wdata),.s_axi_wstrb(s_wstrb),.s_axi_wvalid(s_wvalid),.s_axi_wready(s_wready),.s_axi_bresp(s_bresp),.s_axi_bvalid(s_bvalid),.s_axi_bready(s_bready),
    .s_axi_araddr(s_araddr),.s_axi_arvalid(s_arvalid),.s_axi_arready(s_arready),.s_axi_rdata(s_rdata),.s_axi_rresp(s_rresp),.s_axi_rvalid(s_rvalid),.s_axi_rready(s_rready),.irq(irq),
    .m_axi_araddr(ma),.m_axi_arlen(arlen),.m_axi_arsize(arsize),.m_axi_arburst(arburst),.m_axi_arvalid(arvalid),.m_axi_arready(arready),
    .m_axi_rdata(rdata),.m_axi_rresp(rresp),.m_axi_rlast(rlast),.m_axi_rvalid(rvalid),.m_axi_rready(rready),
    .m_axi_awaddr(wa),.m_axi_awlen(awlen),.m_axi_awsize(awsize),.m_axi_awburst(awburst),.m_axi_awvalid(awvalid),.m_axi_awready(awready),
    .m_axi_wdata(wd),.m_axi_wstrb(wstrb),.m_axi_wlast(wlast),.m_axi_wvalid(wvalid),.m_axi_wready(wready),
    .m_axi_bresp(bresp),.m_axi_bvalid(bvalid),.m_axi_bready(bready));
  always @(posedge clk) begin
    if(!aresetn) begin rvalid<=0;bvalid<=0;pending_waddr<=0; end
    else begin
      if(arvalid&&arready) begin
        rdata<=mem[ma[9:2]]; rresp<=force_read_error?2'b10:2'b00; rlast<=1; rvalid<=1;
      end else if(rvalid&&rready) rvalid<=0;
      if(awvalid&&awready) pending_waddr<=wa;
      if(wvalid&&wready) begin
        mem[pending_waddr[9:2]]<=wd; bresp<=force_write_error?2'b10:2'b00; bvalid<=1;
      end else if(bvalid&&bready) bvalid<=0;
    end
  end
  task axi_write(input [5:0] a,input [31:0] d);
    begin
      @(negedge clk); s_awaddr=a;s_awvalid=1;
      do @(posedge clk); while(!s_awready);
      @(negedge clk);s_awvalid=0;s_wdata=d;s_wvalid=1;
      do @(posedge clk); while(!s_wready);
      @(negedge clk);s_wvalid=0;
      while(!s_bvalid) @(negedge clk);
      s_bready=1;@(posedge clk);@(negedge clk);s_bready=0;
    end
  endtask
  task axi_read(input [5:0] a,output [31:0] d);
    begin
      @(negedge clk);s_araddr=a;s_arvalid=1;
      do @(posedge clk); while(!s_arready);
      @(negedge clk);s_arvalid=0;
      while(!s_rvalid) @(negedge clk);
      d=s_rdata;s_rready=1;@(posedge clk);@(negedge clk);s_rready=0;
    end
  endtask
  task wait_done(output [31:0] st);
    integer n; begin n=0;st=0;
      while(!st[1] && n<400) begin axi_read(6'h04,st);n=n+1;end
      if(!st[1])$fatal(1,"blit completion timeout status=%h",st);
    end endtask
  reg [31:0] status;
  initial begin
    for(i=0;i<256;i=i+1)mem[i]=32'hdead0000+i;
    mem[64]=32'h11112222;mem[65]=32'h33334444;mem[66]=32'h55556666;
    mem[68]=32'h77778888;mem[69]=32'h9999aaaa;mem[70]=32'hbbbbcccc;
    repeat(4)@(posedge clk);#1 aresetn=1;
    axi_write(6'h08,32'h100);axi_write(6'h0c,32'h200);
    axi_write(6'h10,3);axi_write(6'h14,2);axi_write(6'h18,16);axi_write(6'h1c,20);axi_write(6'h20,1);
    axi_write(6'h00,1);wait_done(status);
    if(status[2:0]!==3'b010 || !irq)$fatal(1,"successful transfer status/IRQ %h irq=%b",status,irq);
    if(mem[128]!==32'h11112222||mem[129]!==32'h33334444||mem[130]!==32'h55556666||
       mem[133]!==32'h77778888||mem[134]!==32'h9999aaaa||mem[135]!==32'hbbbbcccc)$fatal(1,"2D blit pixels mismatch");
    if(mem[131]!==32'hdead0000+131||mem[132]!==32'hdead0000+132||mem[136]!==32'hdead0000+136)$fatal(1,"2D stride padding overwritten");
    axi_write(6'h00,1);wait_done(status);if(status[2])$fatal(1,"back-to-back transfer unexpectedly errored");
    axi_write(6'h08,32'h101);axi_write(6'h00,1);wait_done(status);if(!status[2])$fatal(1,"unaligned transfer not rejected");
    axi_write(6'h08,32'h100);force_read_error=1;axi_write(6'h00,1);wait_done(status);force_read_error=0;if(!status[2])$fatal(1,"AXI RRESP error not reported");
    force_write_error=1;axi_write(6'h00,1);wait_done(status);force_write_error=0;if(!status[2])$fatal(1,"AXI BRESP error not reported");
    $display("PASS tb_axi_blit_accel 2D transfer, padding, back-to-back, alignment and bus errors");$finish;
  end
endmodule
