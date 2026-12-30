/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : Constant value of up to 32 bits built from tie cells: one tie-high cell for each
 *                1 bit and one tie-low cell for each 0 bit. The cells keep each constant bit as a
 *                physical cell that a late design change can modify.
 */
`timescale 1ns/1ps

module m_vlsit_tie #(
  // Parameter Description: Number of constant output bits.
  // Parameter values: 1 to 32; default is 32.
  // Parameter unit: bit
  parameter logic [31:0] PARA_WIDTH = 32'd32,
  // Parameter Description: Constant value; bit N drives o_tie[N], higher bits are unused.
  // Parameter values: 0 to 32'hFFFF_FFFF; default is 0.
  // Parameter unit: none
  parameter logic [31:0] PARA_VALUE = 32'd0
) (
  // Constant output, never changes
  output logic [PARA_WIDTH-1:0] o_tie
);

  // One tie cell for each output bit, selected by the matching bit of the constant.
  generate
    for (genvar gen_idx = 0; gen_idx < PARA_WIDTH; gen_idx = gen_idx + 1) begin : gen_tie
      if (PARA_VALUE[gen_idx]) begin : gen_high
        VLSIT_CELL_TIEH u_dont_touch_tie (
          .Z (o_tie[gen_idx])
        );
      end else begin : gen_low
        VLSIT_CELL_TIEL u_dont_touch_tie (
          .Z (o_tie[gen_idx])
        );
      end
    end
  endgenerate

endmodule
