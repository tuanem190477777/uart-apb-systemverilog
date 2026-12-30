/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : Structural top of the UART IP: register block, UART core and the tie cells for the
 *                version number and the bus check settings. It holds connections only.
 *                Specification: VLSIT_UART_HDS.md, sections 6.2, 11.3 and 14.2; DEC-004.
 */
`timescale 1ns/1ps

module m_uart_top #(
  localparam logic [31:0] LPARA_VERSION_W = 32'd32,
  localparam logic [31:0] LPARA_IP_VERSION = 32'h0001_0000,
  localparam logic [31:0] LPARA_BUS_CHECK_W = 32'd2,
  localparam logic [31:0] LPARA_BUS_CHECK = 32'd2
) (
  // Clock and reset
  input  wire         i_clk_apb,
  input  wire         i_rst_n_apb,

  // APB slave interface
  input  wire         i_apb_psel,
  input  wire         i_apb_penable,
  input  wire         i_apb_pwrite,
  input  wire  [15:0] i_apb_paddr,
  input  wire  [31:0] i_apb_pwdata,
  input  wire  [3:0]  i_apb_pstrb,
  input  wire  [2:0]  i_apb_pprot,
  output logic        o_apb_pready,
  output logic [31:0] o_apb_prdata,
  output logic        o_apb_pslverr,

  // Serial pins
  input  wire         i_pad_uart_rx,
  output logic        o_pad_uart_tx,

  // Interrupt request, active high
  output logic        o_int_uart
);

  // Internal signal declarations: connections between the register block and the core
  logic        w_reg_rd_en;
  logic        w_reg_wr_en;
  logic        w_ctrl_tx_en;
  logic        w_ctrl_rx_en;
  logic        w_ctrl_loopback_en;
  logic        w_tx_clear;
  logic        w_rx_clear;
  logic        w_tx_clear_done;
  logic        w_rx_clear_done;
  logic        w_tx_empty;
  logic        w_tx_full;
  logic        w_rx_empty;
  logic        w_rx_full;
  logic        w_tx_busy;
  logic        w_rx_busy;
  logic        w_rx_valid;
  logic [15:0] w_reg_rd_addr;
  logic [15:0] w_reg_wr_addr;
  logic [15:0] w_baud_div;
  logic [4:0]  w_tx_thr;
  logic [4:0]  w_rx_thr;
  logic [4:0]  w_tx_level;
  logic [4:0]  w_rx_level;
  logic [4:0]  w_irq_raw;
  logic [4:0]  w_irq_en;
  logic [4:0]  w_irq_inj;
  logic [4:0]  w_irq_event;
  logic [4:0]  w_irq_sts;
  logic [7:0]  w_tx_data;
  logic [7:0]  w_rx_data;
  logic [31:0] w_version;
  logic [1:0]  w_bus_check;

  // Version number 1.0: major version in the upper half, minor version in the lower half.
  m_vlsit_tie #(
    .PARA_WIDTH (LPARA_VERSION_W),
    .PARA_VALUE (LPARA_IP_VERSION)
  ) u_vlsit_tie_0 (
    .o_tie (w_version)
  );

  // Bus check settings: protection check off (bit 0), error response on (bit 1).
  m_vlsit_tie #(
    .PARA_WIDTH (LPARA_BUS_CHECK_W),
    .PARA_VALUE (LPARA_BUS_CHECK)
  ) u_vlsit_tie_1 (
    .o_tie (w_bus_check)
  );

  // Register block, generated from VLSIT_UART_CSR.xlsx.
  m_vlsit_csr_uart #(
    .PARA_ASYNCHRONOUS (32'd0)
  ) u_vlsit_csr_uart (
    // Clocks and resets: one clock, so the register clock is the APB clock
    .i_clk_apb                      (i_clk_apb),
    .i_rst_n_apb                    (i_rst_n_apb),
    .i_clk_reg                      (i_clk_apb),
    .i_rst_n_reg                    (i_rst_n_apb),
    // APB slave interface
    .i_apb_psel                     (i_apb_psel),
    .i_apb_penable                  (i_apb_penable),
    .i_apb_pwrite                   (i_apb_pwrite),
    .i_apb_paddr                    (i_apb_paddr),
    .i_apb_pwdata                   (i_apb_pwdata),
    .i_apb_pstrb                    (i_apb_pstrb),
    .i_apb_pprot                    (i_apb_pprot),
    .o_apb_pready                   (o_apb_pready),
    .o_apb_pslverr                  (o_apb_pslverr),
    .o_apb_prdata                   (o_apb_prdata),
    // Access checks: bit 0 protection check off, bit 1 error response on
    .i_protect_en                   (w_bus_check[0]),
    .i_slverr_en                    (w_bus_check[1]),
    // Register events
    .o_reg_rd_en                    (w_reg_rd_en),
    .o_reg_rd_addr                  (w_reg_rd_addr),
    .o_reg_wr_en                    (w_reg_wr_en),
    .o_reg_wr_addr                  (w_reg_wr_addr),
    // Version, driven by tie cells
    .i_uart_version_ver_major       (w_version[31:16]),
    .i_uart_version_ver_minor       (w_version[15:0]),
    // Configuration
    .o_uart_ctrl_loopback_en        (w_ctrl_loopback_en),
    .o_uart_ctrl_rx_en              (w_ctrl_rx_en),
    .o_uart_ctrl_tx_en              (w_ctrl_tx_en),
    .o_uart_baud_div                (w_baud_div),
    .o_uart_fifo_thr_tx_thr         (w_tx_thr),
    .o_uart_fifo_thr_rx_thr         (w_rx_thr),
    // Clear commands: the acknowledge loads 0
    .o_uart_cmd_rx_clear            (w_rx_clear),
    .i_hw_wdata_uart_cmd_rx_clear   (1'b0),
    .i_hw_we_uart_cmd_rx_clear      (w_rx_clear_done),
    .o_uart_cmd_tx_clear            (w_tx_clear),
    .i_hw_wdata_uart_cmd_tx_clear   (1'b0),
    .i_hw_we_uart_cmd_tx_clear      (w_tx_clear_done),
    // Status and data
    .i_uart_sts_rx_full             (w_rx_full),
    .i_uart_sts_rx_empty            (w_rx_empty),
    .i_uart_sts_tx_full             (w_tx_full),
    .i_uart_sts_tx_empty            (w_tx_empty),
    .i_uart_sts_rx_busy             (w_rx_busy),
    .i_uart_sts_tx_busy             (w_tx_busy),
    .i_uart_sts_rx_level            (w_rx_level),
    .i_uart_sts_tx_level            (w_tx_level),
    .o_uart_txdata_data             (w_tx_data),
    .i_uart_rxdata_valid            (w_rx_valid),
    .i_uart_rxdata_data             (w_rx_data),
    // Event flags: each event bit is the load value and the load enable of its flag
    .o_uart_irq_raw_frmerr          (w_irq_raw[4]),
    .i_hw_wdata_uart_irq_raw_frmerr (w_irq_event[4]),
    .i_hw_we_uart_irq_raw_frmerr    (w_irq_event[4]),
    .o_uart_irq_raw_rxlost          (w_irq_raw[3]),
    .i_hw_wdata_uart_irq_raw_rxlost (w_irq_event[3]),
    .i_hw_we_uart_irq_raw_rxlost    (w_irq_event[3]),
    .o_uart_irq_raw_tx_thr          (w_irq_raw[2]),
    .i_hw_wdata_uart_irq_raw_tx_thr (w_irq_event[2]),
    .i_hw_we_uart_irq_raw_tx_thr    (w_irq_event[2]),
    .o_uart_irq_raw_rxidle          (w_irq_raw[1]),
    .i_hw_wdata_uart_irq_raw_rxidle (w_irq_event[1]),
    .i_hw_we_uart_irq_raw_rxidle    (w_irq_event[1]),
    .o_uart_irq_raw_rx_thr          (w_irq_raw[0]),
    .i_hw_wdata_uart_irq_raw_rx_thr (w_irq_event[0]),
    .i_hw_we_uart_irq_raw_rx_thr    (w_irq_event[0]),
    // Interrupt enable, injection and masked status
    .o_uart_irq_en_frmerr           (w_irq_en[4]),
    .o_uart_irq_en_rxlost           (w_irq_en[3]),
    .o_uart_irq_en_tx_thr           (w_irq_en[2]),
    .o_uart_irq_en_rxidle           (w_irq_en[1]),
    .o_uart_irq_en_rx_thr           (w_irq_en[0]),
    .o_uart_irq_inj_frmerr          (w_irq_inj[4]),
    .o_uart_irq_inj_rxlost          (w_irq_inj[3]),
    .o_uart_irq_inj_tx_thr          (w_irq_inj[2]),
    .o_uart_irq_inj_rxidle          (w_irq_inj[1]),
    .o_uart_irq_inj_rx_thr          (w_irq_inj[0]),
    .i_uart_irq_sts_frmerr          (w_irq_sts[4]),
    .i_uart_irq_sts_rxlost          (w_irq_sts[3]),
    .i_uart_irq_sts_tx_thr          (w_irq_sts[2]),
    .i_uart_irq_sts_rxidle          (w_irq_sts[1]),
    .i_uart_irq_sts_rx_thr          (w_irq_sts[0])
  );

  // UART core: baud tick, transmitter, receiver, FIFOs, timeout and interrupt.
  m_uart_core u_uart_core (
    .i_clk_apb          (i_clk_apb),
    .i_rst_n_apb        (i_rst_n_apb),
    .i_ctrl_tx_en       (w_ctrl_tx_en),
    .i_ctrl_rx_en       (w_ctrl_rx_en),
    .i_ctrl_loopback_en (w_ctrl_loopback_en),
    .i_baud_div         (w_baud_div),
    .i_tx_thr           (w_tx_thr),
    .i_rx_thr           (w_rx_thr),
    .i_tx_clear         (w_tx_clear),
    .i_rx_clear         (w_rx_clear),
    .o_tx_clear_done    (w_tx_clear_done),
    .o_rx_clear_done    (w_rx_clear_done),
    .i_tx_data          (w_tx_data),
    .i_reg_rd_en        (w_reg_rd_en),
    .i_reg_rd_addr      (w_reg_rd_addr),
    .i_reg_wr_en        (w_reg_wr_en),
    .i_reg_wr_addr      (w_reg_wr_addr),
    .o_rx_data          (w_rx_data),
    .o_rx_valid         (w_rx_valid),
    .o_tx_level         (w_tx_level),
    .o_rx_level         (w_rx_level),
    .o_tx_empty         (w_tx_empty),
    .o_tx_full          (w_tx_full),
    .o_rx_empty         (w_rx_empty),
    .o_rx_full          (w_rx_full),
    .o_tx_busy          (w_tx_busy),
    .o_rx_busy          (w_rx_busy),
    .i_irq_raw          (w_irq_raw),
    .i_irq_en           (w_irq_en),
    .i_irq_inj          (w_irq_inj),
    .o_irq_event        (w_irq_event),
    .o_irq_sts          (w_irq_sts),
    .o_int_uart         (o_int_uart),
    .i_pad_uart_rx      (i_pad_uart_rx),
    .o_pad_uart_tx      (o_pad_uart_tx)
  );

endmodule
