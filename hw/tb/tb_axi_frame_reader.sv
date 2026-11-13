`timescale 1ns/1ps
module tb_axi_frame_reader;
    reg clk=0,reset=1,start=0,arready=1,rvalid=0,rlast=0,fifo_ready=1;
    reg [31:0] rdata=0; reg [1:0] rresp=0;
    reg [31:0] base=32'h00000ffc,total=20;
    wire busy,done,error; wire [31:0] words_read,araddr,fifo_data;
    wire [7:0] arlen; wire [2:0] arsize; wire [1:0] arburst; wire arvalid,rready,fifo_valid;
    integer observed=0,burst=0; reg [31:0] captured_addr; reg [7:0] captured_len;
    always #5 clk=~clk;
    axi_frame_reader dut(.clk(clk),.reset(reset),.start(start),.base_addr(base),.total_words(total),.busy(busy),
      .done(done),.error(error),.words_read(words_read),.m_axi_araddr(araddr),.m_axi_arlen(arlen),.m_axi_arsize(arsize),
      .m_axi_arburst(arburst),.m_axi_arvalid(arvalid),.m_axi_arready(arready),.m_axi_rdata(rdata),.m_axi_rresp(rresp),
      .m_axi_rlast(rlast),.m_axi_rvalid(rvalid),.m_axi_rready(rready),.fifo_wr_valid(fifo_valid),
      .fifo_wr_ready(fifo_ready),.fifo_wr_data(fifo_data));
    always @(posedge clk) if(fifo_valid) begin
      if(fifo_data !== (32'h5a000000 | observed)) $fatal(1,"DMA data order mismatch %0d got=%h",observed,fifo_data);
      observed=observed+1;
    end
    task send_burst(input [31:0] expected_addr,input [7:0] expected_len);
      integer j; begin
        wait(arvalid===1'b1); @(negedge clk); captured_addr=araddr; captured_len=arlen;
        if(captured_addr!==expected_addr || captured_len!==expected_len) $fatal(1,"burst %0d addr/len %h/%0d expected %h/%0d",burst,captured_addr,captured_len,expected_addr,expected_len);
        @(posedge clk); // AR handshake
        for(j=0;j<=captured_len;j=j+1) begin
          @(negedge clk); rdata=32'h5a000000 | observed; rresp=0; rlast=(j==captured_len); rvalid=1;
          @(posedge clk); while(!rready) @(posedge clk);
          @(negedge clk); rvalid=0; rlast=0;
        end
        burst=burst+1;
      end endtask
    initial begin
      repeat(3) @(posedge clk); #1 reset=0;
      @(negedge clk); start=1; @(negedge clk); start=0;
      send_burst(32'h00000ffc,0);
      send_burst(32'h00001000,15);
      send_burst(32'h00001040,2);
      wait(done); #1;
      if(error || busy || words_read!=20 || observed!=20 || burst!=3) $fatal(1,"DMA did not complete cleanly");
      $display("PASS tb_axi_frame_reader bursts=%0d words=%0d 4KiB split verified",burst,observed); $finish;
    end
endmodule
