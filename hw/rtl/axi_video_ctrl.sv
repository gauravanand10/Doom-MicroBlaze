`timescale 1ns/1ps
// Original AXI4-Lite register block for vblank-safe framebuffer swaps and the
// inactive-bank palette writer. All control signals are in the memory clock
// domain; multi-clock palette and swap handshakes live in kc705_video_system.
// CTRL bit 2 (scanout_enable) switches the output from color bars to the
// framebuffer; it resets to 0 so the board shows bars until software is ready.
module axi_video_ctrl (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 aclk CLK" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aclk, ASSOCIATED_BUSIF S_AXI, ASSOCIATED_RESET aresetn, FREQ_HZ 100000000" *)
    input wire aclk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 aresetn RST" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME aresetn, POLARITY ACTIVE_LOW" *)
    input wire aresetn,

    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWADDR" *)
    (* X_INTERFACE_PARAMETER = "XIL_INTERFACENAME S_AXI, PROTOCOL AXI4LITE, READ_WRITE_MODE READ_WRITE, ADDR_WIDTH 8, DATA_WIDTH 32" *)
    input wire [7:0] s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWVALID" *) input wire s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI AWREADY" *) output wire s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WDATA" *) input wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WSTRB" *) input wire [3:0] s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WVALID" *) input wire s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI WREADY" *) output wire s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BRESP" *) output reg [1:0] s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BVALID" *) output reg s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI BREADY" *) input wire s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARADDR" *) input wire [7:0] s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARVALID" *) input wire s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI ARREADY" *) output wire s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RDATA" *) output reg [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RRESP" *) output reg [1:0] s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RVALID" *) output reg s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 S_AXI RREADY" *) input wire s_axi_rready,

    output reg swap_request,
    input wire swap_busy,
    input wire display_bank,
    input wire [31:0] render_base_addr,
    output reg palette_enable,
    output reg scanout_enable,
    output reg palette_we,
    output reg [7:0] palette_addr,
    output reg [23:0] palette_rgb,
    output reg palette_commit,
    input wire palette_busy
);
    reg aw_held, w_held;
    reg [7:0] awaddr_hold;
    reg [31:0] wdata_hold;
    reg [3:0] wstrb_hold;
    reg [31:0] palette_rgb_reg;
    reg [7:0] palette_addr_reg;
    reg [2:0] ctrl_reg;
    wire have_aw = aw_held || (s_axi_awvalid && s_axi_awready);
    wire have_w = w_held || (s_axi_wvalid && s_axi_wready);
    wire [7:0] wr_addr = aw_held ? awaddr_hold : s_axi_awaddr;
    wire [31:0] wr_data = w_held ? wdata_hold : s_axi_wdata;
    wire [3:0] wr_strb = w_held ? wstrb_hold : s_axi_wstrb;

    assign s_axi_awready = !aw_held && !s_axi_bvalid;
    assign s_axi_wready = !w_held && !s_axi_bvalid;
    assign s_axi_arready = !s_axi_rvalid;

    function automatic [31:0] merge_bytes(input [31:0] old_value,
                                           input [31:0] new_value,
                                           input [3:0] strobe);
        integer i;
        begin
            merge_bytes = old_value;
            for (i=0; i<4; i=i+1)
                if (strobe[i]) merge_bytes[i*8 +: 8] = new_value[i*8 +: 8];
        end
    endfunction

    always @(posedge aclk) begin
        if (!aresetn) begin
            aw_held <= 0; w_held <= 0; awaddr_hold <= 0;
            wdata_hold <= 0; wstrb_hold <= 0;
            s_axi_bresp <= 0; s_axi_bvalid <= 0;
            s_axi_rdata <= 0; s_axi_rresp <= 0; s_axi_rvalid <= 0;
            swap_request <= 0; palette_enable <= 0; scanout_enable <= 0;
            palette_we <= 0; palette_addr <= 0; palette_rgb <= 0;
            palette_commit <= 0; palette_addr_reg <= 0;
            palette_rgb_reg <= 0; ctrl_reg <= 0;
        end else begin
            swap_request <= 0;
            palette_we <= 0;
            palette_commit <= 0;
            if (s_axi_awvalid && s_axi_awready) begin
                aw_held <= 1;
                awaddr_hold <= s_axi_awaddr;
            end
            if (s_axi_wvalid && s_axi_wready) begin
                w_held <= 1;
                wdata_hold <= s_axi_wdata;
                wstrb_hold <= s_axi_wstrb;
            end
            if (s_axi_bvalid && s_axi_bready) s_axi_bvalid <= 0;
            if (s_axi_rvalid && s_axi_rready) s_axi_rvalid <= 0;

            if (!s_axi_bvalid && have_aw && have_w) begin
                aw_held <= 0; w_held <= 0;
                s_axi_bresp <= 2'b00; s_axi_bvalid <= 1;
                case (wr_addr[7:2])
                    6'h00: if (wr_strb[0]) begin
                        ctrl_reg <= merge_bytes({29'd0,ctrl_reg},wr_data,wr_strb);
                        palette_enable <= wr_data[1];
                        scanout_enable <= wr_data[2];
                        if (wr_data[0] && !swap_busy) swap_request <= 1;
                    end
                    6'h04: begin end
                    6'h05: if (|wr_strb) palette_addr_reg <= merge_bytes({24'd0,palette_addr_reg},wr_data,wr_strb);
                    6'h06: if (|wr_strb) palette_rgb_reg <= merge_bytes({8'd0,palette_rgb_reg},wr_data,wr_strb);
                    6'h03: if (wr_strb[0] && wr_data[0] && !palette_busy) palette_commit <= 1;
                    6'h08: if (wr_strb[0] && wr_data[0]) begin
                        palette_addr <= palette_addr_reg;
                        palette_rgb <= palette_rgb_reg[23:0];
                        palette_we <= 1;
                    end
                    default: begin end
                endcase
            end

            if (s_axi_arvalid && s_axi_arready) begin
                s_axi_rvalid <= 1;
                s_axi_rresp <= 2'b00;
                case (s_axi_araddr[7:2])
                    6'h00: s_axi_rdata <= {29'd0,scanout_enable,palette_enable,1'b0};
                    6'h01: s_axi_rdata <= {29'd0,palette_busy,display_bank,swap_busy};
                    6'h02: s_axi_rdata <= render_base_addr;
                    6'h03: s_axi_rdata <= 0;
                    6'h05: s_axi_rdata <= {24'd0,palette_addr_reg};
                    6'h06: s_axi_rdata <= {8'd0,palette_rgb_reg};
                    6'h08: s_axi_rdata <= 0;
                    default: s_axi_rdata <= 0;
                endcase
            end
        end
    end
endmodule
