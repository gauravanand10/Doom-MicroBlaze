`timescale 1ns/1ps
module tb_async_fifo;
    reg wr_clk=0,rd_clk=0,wr_reset=1,rd_reset=1,wr_valid=0,rd_ready=0;
    reg [31:0] wr_data=0; wire wr_ready,wr_overflow,rd_valid,rd_underflow; wire [31:0] rd_data;
    integer sent=0,received=0;
    always #5 wr_clk=~wr_clk; always #7 rd_clk=~rd_clk;
    async_fifo #(.DATA_W(32),.ADDR_W(4)) dut(.wr_clk(wr_clk),.wr_reset(wr_reset),.wr_valid(wr_valid),
      .wr_ready(wr_ready),.wr_data(wr_data),.wr_overflow(wr_overflow),.rd_clk(rd_clk),.rd_reset(rd_reset),
      .rd_valid(rd_valid),.rd_ready(rd_ready),.rd_data(rd_data),.rd_underflow(rd_underflow));
    initial begin
      repeat(4) @(posedge wr_clk); #1 wr_reset=0; rd_reset=0;
      fork
        begin
          for(integer i=0;i<12;i=i+1) begin
            @(negedge wr_clk); wr_valid=1; wr_data=32'hcafe0000+i;
            do @(posedge wr_clk); while(!wr_ready);
            sent=sent+1;
          end
          @(negedge wr_clk); wr_valid=0;
        end
        begin
          for(integer j=0;j<12;j=j+1) begin
            wait(rd_valid===1'b1); #1;
            if(rd_data !== 32'hcafe0000+j) $fatal(1,"fifo order mismatch j=%0d data=%h",j,rd_data);
            @(negedge rd_clk); rd_ready=1; @(posedge rd_clk); #1; rd_ready=0;
            received=received+1;
          end
        end
      join
      repeat(4) @(posedge rd_clk);
      if(wr_overflow || rd_underflow) $fatal(1,"fifo reported overflow/underflow");
      if(sent!=12 || received!=12) $fatal(1,"fifo count mismatch");
      $display("PASS tb_async_fifo words=%0d",received); $finish;
    end
endmodule
