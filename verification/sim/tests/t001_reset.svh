// Testcase : TEST-001 (reset during traffic)
// Priority : high - a missed reset blocks the console after a brown-out
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-RESET-001, REQ-FUNC-001, REQ-IF-001; OP-019
// Setup    : CFG-BASE, 50 MHz, after reset. Both engines on, divisor 2, all interrupts on.
// Flow     : start a transmit frame, a receive frame and a bus transfer; assert reset between clock edges; release; read registers; send a byte
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : a flip-flop without reset or with a wrong reset value
// Replay   : python run.py --test 1 --seed <n>     Waveform: waves/t001.vcd (window opened by wave(1))
// Checks   : C1 pin 1 at once | C2 interrupt 0 at once | C3 PREADY and PSLVERR 0 at once | C4 uart_sts after release | C5 register reset values
//            C6 first frame after release correct | C7 the outputs were active before the reset (test not vacuous)
task t001;
  integer k;
  begin
    n_chk = 7; need(19); need(3); need(13); need(1);
    for (k = 0; k < 12; k = k + 1) begin
      init(2, TXON | RXON, 1, 1, 31); put(8'h00); put(8'hA5); put(8'h11);
      fork send(8'h3C, bt(2), 1); begin clks(60 + 23 * k); end join_any
      if (k == 0) wave(1);
      if (k[0]) begin psel <= 1; penable <= 0; pwrite <= 1; paddr <= CTRL; pwdata <= 7; pstrb <= (k[1] ? 4'hF : 4'h3); @(posedge clk); penable <= 1; if (k[1]) @(posedge clk); #1; chk(7, pready && irq, "PREADY and interrupt active"); end
      else begin while (pin_tx) @(posedge clk); #1; chk(7, !pin_tx && irq, "pin low and interrupt active"); end
      #(1 + k % 7); rst_n = 0; #0.5;
      chk(1, pin_tx === 1, "TX pin 1 in reset"); chk(2, irq === 0, "interrupt 0 in reset"); chk(3, pready === 0 && pslverr === 0 && prdata === 0, "bus outputs 0 in reset");
      psel = 0; penable = 0; #100; pin_rx = 1; wait fork; clks(1 + k % 3); #3 rst_n = 1; align; align;
      if (k == 0) begin clks(4); wave(0); end
      rd(STS); chk(4, rdata == 32'h0014_0000, "uart_sts after reset");
      rd(BAUD); chk(5, rdata == 27, "uart_baud reset value"); rd(CTRL); chk(5, rdata == 0, "uart_ctrl reset value"); rd(THR); chk(5, rdata == 32'h0408, "uart_fifo_thr reset value");
      rd(IRQEN); chk(5, rdata == 0, "uart_irq_en reset value"); rd(TXD); chk(5, rdata == 0, "uart_txdata reset value"); rd(RAW); chk(5, rdata == 4, "only tx_thr set after reset");
      mon_div = 1; txm_n = 0; exp_n = 0; wr(BAUD, 1); wr(CTRL, TXON); put(8'h5A + k); tx_done(1);
      chk(6, txm_n == 1 && tx_match(0, 1), "first frame after reset");
    end
  end
endtask
