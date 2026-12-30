/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : Two-flop synchronizer for a one-bit asynchronous level. A change of i_async is
 *                visible on o_sync after two rising edges of i_clk_dst (one more when the change
 *                meets the first edge). The reset value of both stages is a parameter, so that an
 *                idle-high line such as a UART receive pin stays at 1 during and after reset.
 *                The first stage shall be replaced or constrained as a synchronizer cell when the
 *                technology is chosen. The module has no metastability model.
 */
`timescale 1ns/1ps

module m_vlsit_sync #(
  // Parameter Description: Value of both stages and of o_sync while reset is active.
  // Parameter values: 0 or 1; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_RST_VALUE = 32'd0
) (
  // Clock and reset of the receiving domain
  input  wire  i_clk_dst,
  input  wire  i_rst_n_dst,

  // Asynchronous input level and synchronized output level
  input  wire  i_async,
  output logic o_sync
);

  // Internal signal declarations
  logic reg_sync_0;
  logic reg_sync_1;

  // Two synchronizer stages with no logic before or between them. Reset has priority and loads
  // the parameter value; otherwise both stages shift on every clock edge.
  always_ff @(posedge i_clk_dst, negedge i_rst_n_dst) begin : p_ff_sync
    if (!i_rst_n_dst) begin
      reg_sync_0 <= PARA_RST_VALUE[0];
      reg_sync_1 <= PARA_RST_VALUE[0];
    end else begin
      reg_sync_0 <= i_async;
      reg_sync_1 <= reg_sync_0;
    end
  end

  // The output is the second stage.
  assign o_sync = reg_sync_1;

endmodule
