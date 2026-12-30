/*
 * Project      : VLSIT_UART
 * Author       : <USER_NAME> (user)
 * AI Flow      : VLSIT RTL Generator AI Automation Flow
 * AI Flow Page : https://github.com/nguyenquanicd/VLSIT_RTL_Generator_AI_Model
 * Date         : 2026-12-30
 * Description  : All UART logic between the register block and the pins: baud tick, transmitter,
 *                receiver, access to the two FIFOs, receive timeout and interrupt. The frame is
 *                8N1 with 16 ticks for each bit. Specification: M01_m_uart_core.md; decisions
 *                DEC-001 to DEC-004 of VLSIT_UART_HDS.md.
 *                Event bit order, 4 to 0: frmerr, rxlost, tx_thr, rxidle, rx_thr.
 */
`timescale 1ns/1ps

module m_uart_core #(
  localparam logic [31:0] LPARA_ADDR_TXDATA = 32'h0000_0018,
  localparam logic [31:0] LPARA_ADDR_RXDATA = 32'h0000_001C,
  localparam logic [31:0] LPARA_IDLE_TICKS = 32'd640,
  localparam logic [31:0] LPARA_BIT_TICK_LAST = 32'd15,
  localparam logic [31:0] LPARA_START_TICK_LAST = 32'd7,
  localparam logic [31:0] LPARA_DATA_BIT_LAST = 32'd7
) (
  // Clock and reset
  input  wire         i_clk_apb,
  input  wire         i_rst_n_apb,

  // Configuration levels from the register block
  input  wire         i_ctrl_tx_en,
  input  wire         i_ctrl_rx_en,
  input  wire         i_ctrl_loopback_en,
  input  wire  [15:0] i_baud_div,
  input  wire  [4:0]  i_tx_thr,
  input  wire  [4:0]  i_rx_thr,

  // FIFO clear commands and their acknowledge
  input  wire         i_tx_clear,
  input  wire         i_rx_clear,
  output logic        o_tx_clear_done,
  output logic        o_rx_clear_done,

  // Register events and data registers
  input  wire  [7:0]  i_tx_data,
  input  wire         i_reg_rd_en,
  input  wire  [15:0] i_reg_rd_addr,
  input  wire         i_reg_wr_en,
  input  wire  [15:0] i_reg_wr_addr,
  output logic [7:0]  o_rx_data,
  output logic        o_rx_valid,

  // Status
  output logic [4:0]  o_tx_level,
  output logic [4:0]  o_rx_level,
  output logic        o_tx_empty,
  output logic        o_tx_full,
  output logic        o_rx_empty,
  output logic        o_rx_full,
  output logic        o_tx_busy,
  output logic        o_rx_busy,

  // Event flags and interrupt
  input  wire  [4:0]  i_irq_raw,
  input  wire  [4:0]  i_irq_en,
  input  wire  [4:0]  i_irq_inj,
  output logic [4:0]  o_irq_event,
  output logic [4:0]  o_irq_sts,
  output logic        o_int_uart,

  // Serial pins
  input  wire         i_pad_uart_rx,
  output logic        o_pad_uart_tx
);

  // Transmit states: IDLE waits for a byte, START, DATA and STOP send the parts of the frame. All
  // four codes are used, so there is no unused code.
  typedef enum logic [1:0] {
    ENUM_ST_TX_IDLE  = 2'b00,
    ENUM_ST_TX_START = 2'b01,
    ENUM_ST_TX_DATA  = 2'b10,
    ENUM_ST_TX_STOP  = 2'b11
  } tx_state_type_def;

  // Receive states: IDLE looks for a low line, START checks the start bit in its centre, DATA and
  // STOP take the samples, WAIT waits for a high line after a framing error. The unused codes
  // 3'b101 to 3'b111 recover to ENUM_ST_RX_IDLE.
  typedef enum logic [2:0] {
    ENUM_ST_RX_IDLE  = 3'b000,
    ENUM_ST_RX_START = 3'b001,
    ENUM_ST_RX_DATA  = 3'b010,
    ENUM_ST_RX_STOP  = 3'b011,
    ENUM_ST_RX_WAIT  = 3'b100
  } rx_state_type_def;

  // Internal signal declarations: register access
  logic             reg_tx_push;
  logic             w_tx_push_nxt;
  logic             w_rx_pop;

  // Internal signal declarations: baud tick
  logic [15:0]      reg_baud_cnt;
  logic [15:0]      w_baud_cnt_nxt;
  logic [15:0]      w_baud_reload;
  logic             w_baud_run;
  logic             w_tick;

  // Internal signal declarations: transmit engine
  tx_state_type_def reg_fsm_tx_current_state;
  tx_state_type_def w_fsm_tx_nxt_state;
  logic [3:0]       reg_tx_tick_cnt;
  logic [3:0]       w_tx_tick_cnt_nxt;
  logic [2:0]       reg_tx_bit_cnt;
  logic [2:0]       w_tx_bit_cnt_nxt;
  logic [7:0]       reg_tx_shift;
  logic [7:0]       w_tx_shift_nxt;
  logic             reg_tx_serial;
  logic             w_tx_serial_nxt;
  logic             reg_pad_uart_tx;
  logic             w_tx_ready;
  logic             w_tx_bit_end;
  logic             w_tx_pop;
  logic [7:0]       w_tx_rd_data;

  // Internal signal declarations: receive engine
  rx_state_type_def reg_fsm_rx_current_state;
  rx_state_type_def w_fsm_rx_nxt_state;
  logic [3:0]       reg_rx_tick_cnt;
  logic [3:0]       w_rx_tick_cnt_nxt;
  logic [2:0]       reg_rx_bit_cnt;
  logic [2:0]       w_rx_bit_cnt_nxt;
  logic [7:0]       reg_rx_shift;
  logic [7:0]       w_rx_shift_nxt;
  logic             w_rx_sync;
  logic             w_rx_line;
  logic             w_rx_stop_sample;
  logic             w_rx_push;
  logic             w_rx_lost;
  logic             w_rx_frmerr;

  // Internal signal declarations: interrupt and timer
  logic [9:0]       reg_rx_idle_cnt;
  logic [9:0]       w_rx_idle_cnt_nxt;
  logic             w_rx_idle_clear;
  logic [4:0]       reg_irq_inj;
  logic [4:0]       w_irq_src;
  logic             reg_int_uart;

  // Register access: the write event starts a push one cycle later, when the register block holds
  // the new byte. The read event removes the byte in the cycle in which it is sampled.
  assign w_tx_push_nxt = i_reg_wr_en & (i_reg_wr_addr == LPARA_ADDR_TXDATA[15:0]);
  assign w_rx_pop      = i_reg_rd_en & (i_reg_rd_addr == LPARA_ADDR_RXDATA[15:0]);

  // Clear acknowledge: the command is done in its own cycle, so the register returns to 0.
  assign o_tx_clear_done = i_tx_clear;
  assign o_rx_clear_done = i_rx_clear;

  // Baud tick: one tick each i_baud_div cycles while an engine is on or a frame is being sent. A
  // divisor of 0 gives no tick and keeps the counter at 0, so a new divisor works at once.
  assign w_baud_run     = i_ctrl_tx_en | i_ctrl_rx_en | o_tx_busy;
  assign w_tick         = w_baud_run & (reg_baud_cnt == 16'd0) & (i_baud_div != 16'd0);
  assign w_baud_reload  = (i_baud_div == 16'd0) ? 16'd0 : 16'(i_baud_div - 16'd1);

  // Baud counter: reloads while stopped or at 0, otherwise counts down.
  assign w_baud_cnt_nxt = (!w_baud_run || (reg_baud_cnt == 16'd0)) ? w_baud_reload
                                                                  : 16'(reg_baud_cnt - 16'd1);

  // Transmit conditions: a byte can start only while the transmitter is on; a bit ends at its
  // sixteenth tick.
  assign w_tx_ready   = i_ctrl_tx_en & ~o_tx_empty;
  assign w_tx_bit_end = w_tick & (reg_tx_tick_cnt == LPARA_BIT_TICK_LAST[3:0]);

  // Receive line: the synchronized pin, or the internal transmit line in loopback.
  assign w_rx_line = i_ctrl_loopback_en ? reg_tx_serial : w_rx_sync;

  // Stop bit sample: exactly one of push, lost and framing error follows. A disabled receiver
  // gives none of them.
  assign w_rx_stop_sample = i_ctrl_rx_en & w_tick & (reg_rx_tick_cnt == LPARA_BIT_TICK_LAST[3:0])
                            & (reg_fsm_rx_current_state == ENUM_ST_RX_STOP);

  // Result of the stop bit sample.
  assign w_rx_push        = w_rx_stop_sample & w_rx_line & ~o_rx_full;
  assign w_rx_lost        = w_rx_stop_sample & w_rx_line & o_rx_full;
  assign w_rx_frmerr      = w_rx_stop_sample & ~w_rx_line;

  // Status: direct decode of the states and of the receive FIFO.
  assign o_tx_busy  = (reg_fsm_tx_current_state != ENUM_ST_TX_IDLE);
  assign o_rx_busy  = (reg_fsm_rx_current_state != ENUM_ST_RX_IDLE);
  assign o_rx_valid = ~o_rx_empty;

  // Timeout counter clear: receiver off, nothing stored, clear command, stored byte or read byte.
  assign w_rx_idle_clear = ~i_ctrl_rx_en | o_rx_empty | i_rx_clear | w_rx_push | w_rx_pop;

  // Event sources: level conditions and error pulses.
  assign w_irq_src = {w_rx_frmerr, w_rx_lost, (o_tx_level <= i_tx_thr),
                      (reg_rx_idle_cnt == LPARA_IDLE_TICKS[9:0]), (o_rx_level >= i_rx_thr)};

  // Events add the rising edges of the injection bits; the status is the masked flags.
  assign o_irq_event  = w_irq_src | (i_irq_inj & ~reg_irq_inj);
  assign o_irq_sts    = i_irq_raw & i_irq_en;

  // Registered outputs: the pin and the interrupt come straight from flip-flops, without glitches.
  assign o_pad_uart_tx = reg_pad_uart_tx;
  assign o_int_uart    = reg_int_uart;

  // Transmit next state: IDLE and STOP go to START when a byte is ready; the bit ends move START to
  // DATA, DATA to STOP after eight bits, and STOP to IDLE without a next byte.
  always_comb begin : p_com_fsm_tx
    w_fsm_tx_nxt_state = reg_fsm_tx_current_state;
    case (reg_fsm_tx_current_state)
      ENUM_ST_TX_IDLE: begin
        if (w_tick && w_tx_ready)
          w_fsm_tx_nxt_state = ENUM_ST_TX_START;
      end
      ENUM_ST_TX_START: begin
        if (w_tx_bit_end)
          w_fsm_tx_nxt_state = ENUM_ST_TX_DATA;
      end
      ENUM_ST_TX_DATA: begin
        if (w_tx_bit_end && (reg_tx_bit_cnt == LPARA_DATA_BIT_LAST[2:0]))
          w_fsm_tx_nxt_state = ENUM_ST_TX_STOP;
      end
      ENUM_ST_TX_STOP: begin
        if (w_tx_bit_end && w_tx_ready)
          w_fsm_tx_nxt_state = ENUM_ST_TX_START;
        else if (w_tx_bit_end)
          w_fsm_tx_nxt_state = ENUM_ST_TX_IDLE;
      end
      default: w_fsm_tx_nxt_state = ENUM_ST_TX_IDLE;
    endcase
  end

  // Transmit data path: takes the FIFO byte at the start of a frame and shifts it out with the
  // least significant bit first. The line value is that of the next state. The tick counter wraps
  // from 15 to 0 at each bit end and stays at 0 in IDLE.
  always_comb begin : p_com_tx_data
    w_tx_pop          = 1'b0;
    w_tx_tick_cnt_nxt = reg_tx_tick_cnt;
    w_tx_bit_cnt_nxt  = reg_tx_bit_cnt;
    w_tx_shift_nxt    = reg_tx_shift;
    w_tx_serial_nxt   = reg_tx_serial;
    case (reg_fsm_tx_current_state)
      ENUM_ST_TX_IDLE: begin
        w_tx_tick_cnt_nxt = 4'd0;
        if (w_tick && w_tx_ready) begin
          w_tx_pop        = 1'b1;
          w_tx_shift_nxt  = w_tx_rd_data;
          w_tx_serial_nxt = 1'b0;
        end
      end
      ENUM_ST_TX_START: begin
        if (w_tick)
          w_tx_tick_cnt_nxt = 4'(reg_tx_tick_cnt + 4'd1);
        if (w_tx_bit_end) begin
          w_tx_bit_cnt_nxt = 3'd0;
          w_tx_serial_nxt  = reg_tx_shift[0];
        end
      end
      ENUM_ST_TX_DATA: begin
        if (w_tick)
          w_tx_tick_cnt_nxt = 4'(reg_tx_tick_cnt + 4'd1);
        if (w_tx_bit_end) begin
          w_tx_bit_cnt_nxt = 3'(reg_tx_bit_cnt + 3'd1);
          w_tx_shift_nxt   = {1'b1, reg_tx_shift[7:1]};
          w_tx_serial_nxt  = (reg_tx_bit_cnt == LPARA_DATA_BIT_LAST[2:0]) ? 1'b1 : reg_tx_shift[1];
        end
      end
      ENUM_ST_TX_STOP: begin
        if (w_tick)
          w_tx_tick_cnt_nxt = 4'(reg_tx_tick_cnt + 4'd1);
        if (w_tx_bit_end && w_tx_ready) begin
          w_tx_pop        = 1'b1;
          w_tx_shift_nxt  = w_tx_rd_data;
          w_tx_serial_nxt = 1'b0;
        end
      end
      default: w_tx_serial_nxt = 1'b1;
    endcase
  end

  // Receive next state: a disabled receiver goes to IDLE from every state. Otherwise the state
  // changes only on ticks, at the sample points of the start bit, the data bits and the stop bit.
  always_comb begin : p_com_fsm_rx
    w_fsm_rx_nxt_state = reg_fsm_rx_current_state;
    if (!i_ctrl_rx_en) begin
      w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;
    end else begin
      case (reg_fsm_rx_current_state)
        ENUM_ST_RX_IDLE: begin
          if (w_tick && !w_rx_line)
            w_fsm_rx_nxt_state = ENUM_ST_RX_START;
        end
        ENUM_ST_RX_START: begin
          if (w_tick && (reg_rx_tick_cnt == LPARA_START_TICK_LAST[3:0]) && w_rx_line)
            w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;
          else if (w_tick && (reg_rx_tick_cnt == LPARA_START_TICK_LAST[3:0]))
            w_fsm_rx_nxt_state = ENUM_ST_RX_DATA;
        end
        ENUM_ST_RX_DATA: begin
          if (w_tick && (reg_rx_tick_cnt == LPARA_BIT_TICK_LAST[3:0])
              && (reg_rx_bit_cnt == LPARA_DATA_BIT_LAST[2:0]))
            w_fsm_rx_nxt_state = ENUM_ST_RX_STOP;
        end
        ENUM_ST_RX_STOP: begin
          if (w_rx_stop_sample && w_rx_line)
            w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;
          else if (w_rx_stop_sample)
            w_fsm_rx_nxt_state = ENUM_ST_RX_WAIT;
        end
        ENUM_ST_RX_WAIT: begin
          if (w_tick && w_rx_line)
            w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;
        end
        default: w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;
      endcase
    end
  end

  // Receive data path: counts ticks from the start edge, restarts the count at the centre of the
  // start bit, and then takes one sample each 16 ticks into the shift register from the top.
  always_comb begin : p_com_rx_data
    w_rx_tick_cnt_nxt = reg_rx_tick_cnt;
    w_rx_bit_cnt_nxt  = reg_rx_bit_cnt;
    w_rx_shift_nxt    = reg_rx_shift;
    case (reg_fsm_rx_current_state)
      ENUM_ST_RX_START: begin
        w_rx_bit_cnt_nxt = 3'd0;
        if (w_tick)
          w_rx_tick_cnt_nxt = (reg_rx_tick_cnt == LPARA_START_TICK_LAST[3:0])
                              ? 4'd0 : 4'(reg_rx_tick_cnt + 4'd1);
      end
      ENUM_ST_RX_DATA: begin
        if (w_tick)
          w_rx_tick_cnt_nxt = 4'(reg_rx_tick_cnt + 4'd1);
        if (w_tick && (reg_rx_tick_cnt == LPARA_BIT_TICK_LAST[3:0])) begin
          w_rx_bit_cnt_nxt = 3'(reg_rx_bit_cnt + 3'd1);
          w_rx_shift_nxt   = {w_rx_line, reg_rx_shift[7:1]};
        end
      end
      ENUM_ST_RX_STOP: begin
        if (w_tick)
          w_rx_tick_cnt_nxt = 4'(reg_rx_tick_cnt + 4'd1);
      end
      default: w_rx_tick_cnt_nxt = 4'd0;
    endcase
  end

  // Timeout counter: the clear wins, then it counts ticks up to the limit and holds there.
  always_comb begin : p_com_rx_idle
    w_rx_idle_cnt_nxt = reg_rx_idle_cnt;
    if (w_rx_idle_clear)
      w_rx_idle_cnt_nxt = 10'd0;
    else if (w_tick && (reg_rx_idle_cnt != LPARA_IDLE_TICKS[9:0]))
      w_rx_idle_cnt_nxt = 10'(reg_rx_idle_cnt + 10'd1);
  end

  // Transmit state register: reset to IDLE.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_fsm_tx
    if (!i_rst_n_apb)
      reg_fsm_tx_current_state <= ENUM_ST_TX_IDLE;
    else
      reg_fsm_tx_current_state <= w_fsm_tx_nxt_state;
  end

  // Receive state register: reset to IDLE.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_fsm_rx
    if (!i_rst_n_apb)
      reg_fsm_rx_current_state <= ENUM_ST_RX_IDLE;
    else
      reg_fsm_rx_current_state <= w_fsm_rx_nxt_state;
  end

  // Push pulse and baud counter: both are 0 in reset.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_access
    if (!i_rst_n_apb) begin
      reg_tx_push  <= 1'b0;
      reg_baud_cnt <= 16'd0;
    end else begin
      reg_tx_push  <= w_tx_push_nxt;
      reg_baud_cnt <= w_baud_cnt_nxt;
    end
  end

  // Transmit control and lines: both lines are 1 in reset. The pin has its own flip-flop, which
  // stays at 1 in loopback.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_tx
    if (!i_rst_n_apb) begin
      reg_tx_tick_cnt <= 4'd0;
      reg_tx_bit_cnt  <= 3'd0;
      reg_tx_serial   <= 1'b1;
      reg_pad_uart_tx <= 1'b1;
    end else begin
      reg_tx_tick_cnt <= w_tx_tick_cnt_nxt;
      reg_tx_bit_cnt  <= w_tx_bit_cnt_nxt;
      reg_tx_serial   <= w_tx_serial_nxt;
      reg_pad_uart_tx <= w_tx_serial_nxt | i_ctrl_loopback_en;
    end
  end

  // Receive counters: 0 in reset.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_rx
    if (!i_rst_n_apb) begin
      reg_rx_tick_cnt <= 4'd0;
      reg_rx_bit_cnt  <= 3'd0;
    end else begin
      reg_rx_tick_cnt <= w_rx_tick_cnt_nxt;
      reg_rx_bit_cnt  <= w_rx_bit_cnt_nxt;
    end
  end

  // Shift registers without reset: the transmitter loads its byte before it leaves IDLE, and the
  // receiver uses its byte only after eight samples.
  always_ff @(posedge i_clk_apb) begin : p_ff_shift
    reg_tx_shift <= w_tx_shift_nxt;
    reg_rx_shift <= w_rx_shift_nxt;
  end

  // Timeout counter, previous injection bits and interrupt output: all 0 in reset.
  always_ff @(posedge i_clk_apb, negedge i_rst_n_apb) begin : p_ff_irq
    if (!i_rst_n_apb) begin
      reg_rx_idle_cnt <= 10'd0;
      reg_irq_inj     <= 5'd0;
      reg_int_uart    <= 1'b0;
    end else begin
      reg_rx_idle_cnt <= w_rx_idle_cnt_nxt;
      reg_irq_inj     <= i_irq_inj;
      reg_int_uart    <= |o_irq_sts;
    end
  end

  // Synchronizer of the receive pin: the reset value 1 is the idle level, so that no start bit is
  // seen after reset.
  m_vlsit_sync #(
    .PARA_RST_VALUE (32'd1)
  ) u_vlsit_sync (
    .i_clk_dst   (i_clk_apb),
    .i_rst_n_dst (i_rst_n_apb),
    .i_async     (i_pad_uart_rx),
    .o_sync      (w_rx_sync)
  );

  // Transmit FIFO: written by software, read by the transmit engine.
  m_uart_fifo u_uart_fifo_0 (
    .i_clk_apb   (i_clk_apb),
    .i_rst_n_apb (i_rst_n_apb),
    .i_clear     (i_tx_clear),
    .i_wr_en     (reg_tx_push),
    .i_wr_data   (i_tx_data),
    .i_rd_en     (w_tx_pop),
    .o_rd_data   (w_tx_rd_data),
    .o_level     (o_tx_level),
    .o_empty     (o_tx_empty),
    .o_full      (o_tx_full)
  );

  // Receive FIFO: written by the receive engine, read by software.
  m_uart_fifo u_uart_fifo_1 (
    .i_clk_apb   (i_clk_apb),
    .i_rst_n_apb (i_rst_n_apb),
    .i_clear     (i_rx_clear),
    .i_wr_en     (w_rx_push),
    .i_wr_data   (reg_rx_shift),
    .i_rd_en     (w_rx_pop),
    .o_rd_data   (o_rx_data),
    .o_level     (o_rx_level),
    .o_empty     (o_rx_empty),
    .o_full      (o_rx_full)
  );

endmodule
