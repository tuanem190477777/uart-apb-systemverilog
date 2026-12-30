/*
 * Project      : VLSIT_UART
 * Date         : 2026-12-30
 * Description  : Tie-high cell model. This model is synthesizable RTL; a real design uses the
 *                cell of the synthesis library instead.
 */
`timescale 1ns/1ps

module VLSIT_CELL_TIEH (
  // Constant 1
  output logic Z
);

  // The output is always 1.
  assign Z = 1'b1;

endmodule
