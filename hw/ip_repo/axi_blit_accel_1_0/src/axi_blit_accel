`timescale 1ns/1ps
// AXI-Lite programmed 2-D 32-bit framebuffer blitter. Each pixel is copied as
// one AXI4 INCR beat. The conservative one-beat transaction engine prioritizes
// correctness; burst coalescing is an optimization for a later measured phase.
module axi_blit_accel (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aclk, ASSOCIATED_BUSIF S_AXI:M_AXI, ASSOCIATED_RESET aresetn, FREQ_HZ 100000000" *)
    input  wire        aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aresetn, POLARITY ACTIVE_LOW" *)
    input  wire        aresetn,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWADDR" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME S_AXI, PROTOCOL AXI4LITE, READ_WRITE_MODE READ_WRITE, ADDR_WIDTH 6, DATA_WIDTH 32" *)
    input  wire [5:0]  s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWVALID" *)
    input  wire        s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWREADY" *)
    output wire        s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WDATA" *)
    input  wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WSTRB" *)
    input  wire [3:0]  s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WVALID" *)
    input  wire        s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WREADY" *)
    output wire        s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BRESP" *)
    output reg  [1:0]  s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BVALID" *)
    output reg         s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BREADY" *)
    input  wire        s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARADDR" *)
    input  wire [5:0]  s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARVALID" *)
    input  wire        s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARREADY" *)
    output wire        s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RDATA" *)
    output reg  [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RRESP" *)
    output reg  [1:0]  s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RVALID" *)
    output reg         s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RREADY" *)
    input  wire        s_axi_rready,
    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 irq INTERRUPT" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME irq, SENSITIVITY LEVEL_HIGH" *)
    output wire        irq,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME M_AXI, PROTOCOL AXI4, READ_WRITE_MODE READ_WRITE, ADDR_WIDTH 32, DATA_WIDTH 32, ID_WIDTH 0" *)
    output wire [31:0] m_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLEN" *)
    output wire [7:0]  m_axi_arlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARSIZE" *)
    output wire [2:0]  m_axi_arsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARBURST" *)
    output wire [1:0]  m_axi_arburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *)
    output wire        m_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *)
    input  wire        m_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *)
    input  wire [31:0] m_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *)
    input  wire [1:0]  m_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RLAST" *)
    input  wire        m_axi_rlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *)
    input  wire        m_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *)
    output wire        m_axi_rready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWADDR" *)
    output wire [31:0] m_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWLEN" *)
    output wire [7:0]  m_axi_awlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWSIZE" *)
    output wire [2:0]  m_axi_awsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWBURST" *)
    output wire [1:0]  m_axi_awburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWVALID" *)
    output wire        m_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWREADY" *)
    input  wire        m_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WDATA" *)
    output wire [31:0] m_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WSTRB" *)
    output wire [3:0]  m_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WLAST" *)
    output wire        m_axi_wlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WVALID" *)
    output wire        m_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WREADY" *)
    input  wire        m_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BRESP" *)
    input  wire [1:0]  m_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BVALID" *)
    input  wire        m_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BREADY" *)
    output wire        m_axi_bready
);
    localparam [2:0] E_IDLE=3'd0, E_AR=3'd1, E_R=3'd2,
                     E_AW=3'd3, E_W=3'd4, E_B=3'd5;
    reg [2:0] engine_state;
    reg [31:0] src_reg, dst_reg, width_reg, height_reg;
    reg [31:0] src_stride_reg, dst_stride_reg, irq_enable_reg;
    reg [31:0] src_row_base, dst_row_base, src_cur, dst_cur;
    reg [31:0] x_count, y_count, pixel_hold;
    reg aw_captured, w_captured;
    reg [5:0] awaddr_hold;
    reg [31:0] wdata_hold;
    reg [3:0] wstrb_hold;
    reg done_sticky, error_sticky;
    wire engine_busy = (engine_state != E_IDLE);
    assign irq = done_sticky && irq_enable_reg[0];

    assign s_axi_awready = !aw_captured && !s_axi_bvalid;
    assign s_axi_wready  = !w_captured && !s_axi_bvalid;
    assign s_axi_arready = !s_axi_rvalid;
    wire have_aw = aw_captured || (s_axi_awvalid && s_axi_awready);
    wire have_w  = w_captured || (s_axi_wvalid && s_axi_wready);
    wire [5:0]  wr_addr = aw_captured ? awaddr_hold : s_axi_awaddr;
    wire [31:0] wr_data = w_captured ? wdata_hold : s_axi_wdata;
    wire [3:0]  wr_strb = w_captured ? wstrb_hold : s_axi_wstrb;

    assign m_axi_araddr = src_cur;
    assign m_axi_awaddr = dst_cur;
    assign m_axi_wdata = pixel_hold;
    assign m_axi_arlen = 8'd0;
    assign m_axi_arsize = 3'b010;
    assign m_axi_arburst = 2'b01;
    assign m_axi_arvalid = (engine_state == E_AR);
    assign m_axi_rready = (engine_state == E_R);
    assign m_axi_awlen = 8'd0;
    assign m_axi_awsize = 3'b010;
    assign m_axi_awburst = 2'b01;
    assign m_axi_awvalid = (engine_state == E_AW);
    assign m_axi_wstrb = 4'hf;
    assign m_axi_wlast = 1'b1;
    assign m_axi_wvalid = (engine_state == E_W);
    assign m_axi_bready = (engine_state == E_B);

    function automatic [31:0] merge_bytes(input [31:0] old_value, input [31:0] new_value, input [3:0] strobe);
        integer i;
        begin
            merge_bytes = old_value;
            for (i=0; i<4; i=i+1)
                if (strobe[i]) merge_bytes[i*8 +: 8] = new_value[i*8 +: 8];
        end
    endfunction

    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_captured<=0; w_captured<=0; awaddr_hold<=0; wdata_hold<=0; wstrb_hold<=0;
            s_axi_bresp<=0; s_axi_bvalid<=0; s_axi_rdata<=0; s_axi_rresp<=0; s_axi_rvalid<=0;
            src_reg<=0; dst_reg<=0; width_reg<=0; height_reg<=0;
            src_stride_reg<=0; dst_stride_reg<=0; irq_enable_reg<=0;
            engine_state<=E_IDLE; src_row_base<=0; dst_row_base<=0;
            src_cur<=0; dst_cur<=0; x_count<=0; y_count<=0; pixel_hold<=0;
            done_sticky<=0; error_sticky<=0;
        end else begin
            if (s_axi_awvalid && s_axi_awready) begin aw_captured<=1; awaddr_hold<=s_axi_awaddr; end
            if (s_axi_wvalid && s_axi_wready) begin w_captured<=1; wdata_hold<=s_axi_wdata; wstrb_hold<=s_axi_wstrb; end
            if (s_axi_bvalid && s_axi_bready) s_axi_bvalid<=0;
            if (s_axi_rvalid && s_axi_rready) s_axi_rvalid<=0;

            if (!s_axi_bvalid && have_aw && have_w) begin
                aw_captured<=0; w_captured<=0; s_axi_bresp<=2'b00; s_axi_bvalid<=1;
                case (wr_addr[5:2])
                    4'h0: if (wr_strb[0] && wr_data[0]) begin
                        done_sticky<=0; error_sticky<=0;
                        if (engine_busy || src_reg[1:0]!=0 || dst_reg[1:0]!=0 ||
                            src_stride_reg[1:0]!=0 || dst_stride_reg[1:0]!=0 ||
                            width_reg==0 || height_reg==0 || width_reg>32'h3fffffff ||
                            src_stride_reg < (width_reg << 2) || dst_stride_reg < (width_reg << 2)) begin
                            error_sticky<=1; done_sticky<=1;
                        end else begin
                            src_cur<=src_reg; dst_cur<=dst_reg;
                            src_row_base<=src_reg; dst_row_base<=dst_reg;
                            x_count<=0; y_count<=0; engine_state<=E_AR;
                        end
                    end
                    4'h2: if (|wr_strb) src_reg<=merge_bytes(src_reg,wr_data,wr_strb);
                    4'h3: if (|wr_strb) dst_reg<=merge_bytes(dst_reg,wr_data,wr_strb);
                    4'h4: if (|wr_strb) width_reg<=merge_bytes(width_reg,wr_data,wr_strb);
                    4'h5: if (|wr_strb) height_reg<=merge_bytes(height_reg,wr_data,wr_strb);
                    4'h6: if (|wr_strb) src_stride_reg<=merge_bytes(src_stride_reg,wr_data,wr_strb);
                    4'h7: if (|wr_strb) dst_stride_reg<=merge_bytes(dst_stride_reg,wr_data,wr_strb);
                    4'h8: if (|wr_strb) irq_enable_reg<=merge_bytes(irq_enable_reg,wr_data,wr_strb);
                    default: begin end
                endcase
            end

            if (s_axi_arvalid && s_axi_arready) begin
                s_axi_rvalid<=1; s_axi_rresp<=2'b00;
                case (s_axi_araddr[5:2])
                    4'h0: s_axi_rdata<=0;
                    4'h1: s_axi_rdata<={29'd0,error_sticky,done_sticky,engine_busy};
                    4'h2: s_axi_rdata<=src_reg;
                    4'h3: s_axi_rdata<=dst_reg;
                    4'h4: s_axi_rdata<=width_reg;
                    4'h5: s_axi_rdata<=height_reg;
                    4'h6: s_axi_rdata<=src_stride_reg;
                    4'h7: s_axi_rdata<=dst_stride_reg;
                    4'h8: s_axi_rdata<=irq_enable_reg;
                    default: s_axi_rdata<=0;
                endcase
            end

            case (engine_state)
                E_IDLE: begin end
                E_AR: if (m_axi_arready) engine_state<=E_R;
                E_R: if (m_axi_rvalid && m_axi_rready) begin
                    if (m_axi_rresp!=2'b00 || !m_axi_rlast) begin
                        error_sticky<=1; done_sticky<=1; engine_state<=E_IDLE;
                    end else begin pixel_hold<=m_axi_rdata; engine_state<=E_AW; end
                end
                E_AW: if (m_axi_awready) engine_state<=E_W;
                E_W: if (m_axi_wready) engine_state<=E_B;
                E_B: if (m_axi_bvalid && m_axi_bready) begin
                    if (m_axi_bresp!=2'b00) begin error_sticky<=1; done_sticky<=1; engine_state<=E_IDLE; end
                    else if (x_count + 1 < width_reg) begin
                        x_count<=x_count+1; src_cur<=src_cur+4; dst_cur<=dst_cur+4; engine_state<=E_AR;
                    end else if (y_count + 1 < height_reg) begin
                        x_count<=0; y_count<=y_count+1;
                        src_row_base<=src_row_base+src_stride_reg; dst_row_base<=dst_row_base+dst_stride_reg;
                        src_cur<=src_row_base+src_stride_reg; dst_cur<=dst_row_base+dst_stride_reg;
                        engine_state<=E_AR;
                    end else begin done_sticky<=1; engine_state<=E_IDLE; end
                end
                default: begin error_sticky<=1; done_sticky<=1; engine_state<=E_IDLE; end
            endcase
        end
    end
endmodule


