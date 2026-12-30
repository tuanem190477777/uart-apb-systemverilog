/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : First-in first-out buffer of 16 bytes with one clock. The head byte is visible
 *                without a read command and reads 0 when the buffer is empty. A write to a full
 *                buffer and a read of an empty buffer change nothing. A clear wins over both.
 *                Specification: M02_m_uart_fifo.md.
 */
`timescale 1ns/1ps

module m_uart_fifo #(
  localparam logic [31:0] LPARA_FIFO_DEPTH = 32'd16,
  localparam logic [31:0] LPARA_IDX_W = $clog2(LPARA_FIFO_DEPTH),
  localparam logic [31:0] LPARA_PTR_W = LPARA_IDX_W + 32'd1
) (
  // Clock and reset
  input  wire                    i_clk_apb,
  input  wire                    i_rst_n_apb,

  // Clear command, highest priority after reset
  input  wire                    i_clear,

  // Write side
  input  wire                    i_wr_en,
  input  wire  [7:0]             i_wr_data,

  // Read side
  input  wire                    i_rd_en,
  output logic [7:0]             o_rd_data,

  // Fill state
  output logic [LPARA_PTR_W-1:0] o_level,
  output logic                   o_empty,
  output logic                   o_full
);

  // Internal signal declarations
  logic [LPARA_PTR_W-1:0] reg_wr_ptr;
  logic [LPARA_PTR_W-1:0] reg_rd_ptr;
  logic [7:0]             reg_mem [LPARA_FIFO_DEPTH-1:0];
  logic [LPARA_PTR_W-1:0] w_wr_ptr_nxt;
  logic [LPARA_PTR_W-1:0] w_rd_ptr_nxt;
  logic                   w_wr_accept;
  logic                   w_rd_accept;

  // Level and flags: the level is the difference of the two pointers, which have one bit more than
  // the storage index, so that 0 and 16 bytes are different values.
  assign o_level = $bits(o_level)'(reg_wr_ptr - reg_rd_ptr);
  assign o_empty = (reg_wr_ptr == reg_rd_ptr);
  assign o_full  = (o_level == LPARA_FIFO_DEPTH[LPARA_PTR_W-1:0]);

  // Acceptance uses the level before the clock edge: a write needs a free place even when a read
  // happens in the same cycle.
  assign w_wr_accept = i_wr_en & ~o_full & ~i_clear;
  assign w_rd_accept = i_rd_en & ~o_empty;

  // Read selection: head byte, or 0 when the buffer is empty.
  assign o_rd_data = o_empty ? 8'd0 : reg_mem[reg_rd_ptr[LPARA_IDX_W-1:0]];

  // Next pointers: the clear wins, then write and read move their own pointer independently.
  always_comb begin : p_com_ptr
    w_wr_ptr_nxt = reg_wr_ptr;
    w_rd_ptr_nxt = reg_rd_ptr;
    if (i_clear) begin
      w_wr_ptr_nxt = '0;
      w_rd_ptr_nxt = '0;
    end else begin
      if (w_wr_accept)
        w_wr_ptr_nxt = $bits(w_wr_ptr_nxt)'(reg_wr_ptr + 1'b1);
      if (w_rd_accept)
        w_rd_ptr_nxt = $bits(w_rd_ptr_nxt)'(reg_rd_ptr + 1'b1);
    end
  end

  // Pointer registers: reset makes the buffer empty.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_ptr
    if (!i_rst_n_apb) begin
      reg_wr_ptr <= '0;
      reg_rd_ptr <= '0;
    end else begin
      reg_wr_ptr <= w_wr_ptr_nxt;
      reg_rd_ptr <= w_rd_ptr_nxt;
    end
  end

  // Byte storage without reset: a byte is visible only after it was written, because the read
  // selection gives 0 while the buffer is empty.
  always_ff @(posedge i_clk_apb) begin : p_ff_mem
    if (w_wr_accept)
      reg_mem[reg_wr_ptr[LPARA_IDX_W-1:0]] <= i_wr_data;
  end

endmodule
