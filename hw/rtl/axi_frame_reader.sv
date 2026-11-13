`timescale 1ns/1ps
// AXI4 read-only frame DMA. Issues aligned INCR bursts of at most 16 words,
// splits at 4 KiB boundaries, and back-pressures RREADY from the async FIFO.
module axi_frame_reader #(
    parameter integer MAX_BURST_WORDS = 16
) (
    input  wire         clk,
    input  wire         reset,
    input  wire         start,
    input  wire [31:0]  base_addr,
    input  wire [31:0]  total_words,
    output wire         busy,
    output reg          done,
    output reg          error,
    output reg  [31:0]  words_read,
    output reg  [31:0]  m_axi_araddr,
    output reg  [7:0]   m_axi_arlen,
    output wire [2:0]   m_axi_arsize,
    output wire [1:0]   m_axi_arburst,
    output reg          m_axi_arvalid,
    input  wire         m_axi_arready,
    input  wire [31:0]  m_axi_rdata,
    input  wire [1:0]   m_axi_rresp,
    input  wire         m_axi_rlast,
    input  wire         m_axi_rvalid,
    output wire         m_axi_rready,
    output wire         fifo_wr_valid,
    input  wire         fifo_wr_ready,
    output wire [31:0]  fifo_wr_data
);
    localparam [1:0] S_IDLE=2'd0, S_ADDR=2'd1, S_DATA=2'd2;
    reg [1:0] state;
    reg [31:0] address;
    reg [31:0] remaining;
    reg [4:0] burst_words;
    reg [4:0] beat_index;
    wire [12:0] bytes_to_4k = 13'd4096 - {1'b0,address[11:0]};
    wire [10:0] words_to_4k = bytes_to_4k[12:2];
    reg [4:0] next_burst_words;

    always @* begin
        if (remaining >= MAX_BURST_WORDS)
            next_burst_words = MAX_BURST_WORDS;
        else
            next_burst_words = remaining[4:0];
        if (words_to_4k < next_burst_words)
            next_burst_words = words_to_4k[4:0];
    end

    assign busy = (state != S_IDLE);
    assign m_axi_arsize = 3'b010;
    assign m_axi_arburst = 2'b01;
    assign m_axi_rready = (state == S_DATA) && fifo_wr_ready;
    assign fifo_wr_valid = m_axi_rvalid && m_axi_rready;
    assign fifo_wr_data = m_axi_rdata;

    always @(posedge clk) begin
        if (reset) begin
            state <= S_IDLE; address <= 0; remaining <= 0;
            burst_words <= 0; beat_index <= 0; m_axi_araddr <= 0;
            m_axi_arlen <= 0; m_axi_arvalid <= 0;
            done <= 0; error <= 0; words_read <= 0;
        end else begin
            done <= 1'b0;
            case (state)
                S_IDLE: if (start) begin
                    error <= 1'b0;
                    words_read <= 0;
                    if (base_addr[1:0] != 0 || total_words == 0) begin
                        error <= 1'b1;
                        done <= 1'b1;
                    end else begin
                        address <= base_addr;
                        remaining <= total_words;
                        state <= S_ADDR;
                    end
                end
                S_ADDR: begin
                    if (next_burst_words == 0) begin
                        error <= 1'b1; done <= 1'b1; state <= S_IDLE;
                    end else if (!m_axi_arvalid) begin
                        burst_words <= next_burst_words;
                        beat_index <= 0;
                        m_axi_araddr <= address;
                        m_axi_arlen <= next_burst_words - 1'b1;
                        m_axi_arvalid <= 1'b1;
                    end else if (m_axi_arready) begin
                        m_axi_arvalid <= 1'b0;
                        state <= S_DATA;
                    end
                end
                S_DATA: if (m_axi_rvalid && m_axi_rready) begin
                    words_read <= words_read + 1'b1;
                    if (m_axi_rresp != 2'b00) error <= 1'b1;
                    if (m_axi_rlast) begin
                        if (beat_index + 1'b1 != burst_words) error <= 1'b1;
                        remaining <= remaining - burst_words;
                        address <= address + ({27'd0,burst_words} << 2);
                        if (remaining <= burst_words || m_axi_rresp != 2'b00 || beat_index + 1'b1 != burst_words) begin
                            done <= 1'b1;
                            state <= S_IDLE;
                        end else begin
                            state <= S_ADDR;
                        end
                    end else if (beat_index + 1'b1 >= burst_words) begin
                        error <= 1'b1; done <= 1'b1; state <= S_IDLE;
                    end else begin
                        beat_index <= beat_index + 1'b1;
                    end
                end
                default: begin state <= S_IDLE; error <= 1'b1; done <= 1'b1; end
            endcase
        end
    end
endmodule

