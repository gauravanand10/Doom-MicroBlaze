`timescale 1ns/1ps
module tb_video_timing;
    reg clk=0, reset=1;
    wire hs,vs,de,frame_start,vblank_start;
    wire [11:0] x,y;
    integer active_count=0, frame_count=0, vblank_count=0, hlow_count=0, vlow_count=0;
    always #5 clk=~clk;
    video_timing #(.H_ACTIVE(4),.H_FRONT(1),.H_SYNC(1),.H_BACK(1),
                   .V_ACTIVE(3),.V_FRONT(1),.V_SYNC(1),.V_BACK(1)) dut
      (.pix_clk(clk),.reset(reset),.hsync_n(hs),.vsync_n(vs),.de(de),.x(x),.y(y),
       .frame_start(frame_start),.vblank_start(vblank_start));
    initial begin
        repeat(3) @(posedge clk); #1 reset=0;
        repeat(84) begin
            @(posedge clk); #1;
            if(de) begin
                if(x>3 || y>2) $fatal(1,"active coordinate out of range x=%0d y=%0d",x,y);
                active_count=active_count+1;
            end
            if(frame_start) frame_count=frame_count+1;
            if(vblank_start) vblank_count=vblank_count+1;
            if(!hs) hlow_count=hlow_count+1;
            if(!vs) vlow_count=vlow_count+1;
        end
        if(active_count!=24) $fatal(1,"expected 24 active pixels over two frames, got %0d",active_count);
        if(frame_count!=2) $fatal(1,"expected 2 frame markers, got %0d",frame_count);
        if(vblank_count!=2) $fatal(1,"expected 2 vblank markers, got %0d",vblank_count);
        if(hlow_count!=12 || vlow_count!=14) $fatal(1,"sync pulse widths mismatch H=%0d V=%0d",hlow_count,vlow_count);
        $display("PASS tb_video_timing active=%0d frame=%0d vblank=%0d sync=%0d/%0d",active_count,frame_count,vblank_count,hlow_count,vlow_count);
        $finish;
    end
endmodule




