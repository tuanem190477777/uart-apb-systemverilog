/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : Tie-low cell model. This model is synthesizable RTL; a real design uses the
 *                cell of the synthesis library instead.
 */
`timescale 1ns/1ps

module VLSIT_CELL_TIEL (
  // Constant 0
  output logic Z
);

  // The output is always 0.
  assign Z = 1'b0;

endmodule
