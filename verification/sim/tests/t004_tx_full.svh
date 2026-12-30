// Testcase : TEST-004 (transmit FIFO full)
// Priority : high - lost or repeated characters
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-002, REQ-FUNC-003, REQ-ERR-001, REQ-IF-001; OP-001, OP-002, OP-004, COL-005, COL-012
// Setup    : CFG-BASE, 50 MHz, after reset. Transmitter off, 17 bytes written.
// Flow     : fill to 16, write one more, switch on, write again around the cycle in which the first byte leaves; repeat for divisors 1 to 14
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : write accepted on full, wrong acceptance when a byte leaves in the same cycle, gap between frames
// Replay   : python run.py --test 4 --seed <n>     Waveform: waves/t004.vcd (window opened by wave(1))
// Checks   : C1 level 16 and full flag | C2 no bus error for the dropped byte | C3 bytes and order | C4 no gap | C5 count matches accepted bytes
//            C6 level after the coincident write | C7 the coincident write happened at least once in the sweep
task t004;
  integer k, i, acc, seen;
  begin
    n_chk = 7; need(1); need(2); need(4); need(30); need(24); seen = 0;
    for (k = 1; k <= 14; k = k + 1) begin
      init(k, 0, 4, 8, 0); if (k == 7) wave(1);
      for (i = 0; i < 16; i = i + 1) put($random(seed));
      rd(STS); chk(1, rdata[4:0] == 16 && rdata[19], "full"); wr(TXD, 8'hEE); chk(2, !rerr && rcyc == 3, "no bus error on full"); rd(STS); chk(1, rdata[4:0] == 16, "still 16");
      i = u_chk.hit[30]; wr(CTRL, TXON); wr(TXD, 8'hC3); chk(2, !rerr, "no bus error"); clks(2); rd(STS);
      if (u_chk.hit[30] != i) begin seen = seen + 1; chk(6, rdata[4:0] == 15, "byte leaves, write dropped"); acc = 16; end
      else begin acc = (rdata[4:0] == 16 && rdata[16]) ? 17 : 16; if (acc == 17) begin exp_q[16] = 8'hC3; end end
      if (k == 7) begin clks(20); wave(0); end
      if (k == 1) begin repeat (40) begin wr(TXD, 8'h77); clks(rnd(0, 9)); end while (txm_n < 16) align; tx_done(40); chk(3, tx_match(0, 16), "order with writes during traffic"); end
      else begin tx_done(17); chk(5, txm_n == acc, "number of frames"); chk(3, tx_match(0, acc), "bytes and order"); end
      for (i = 1; i < 16; i = i + 1) chk(4, txm_t[i] - txm_t[i-1] == 3200 * k, "no gap");
    end
    // writes at every distance to the next frame start with a half full FIFO
    init(1, 0, 4, 8, 0); for (i = 0; i < 6; i = i + 1) put($random(seed)); wr(CTRL, TXON); for (i = 0; i < 30; i = i + 1) begin put($random(seed)); clks(154 + i % 5); end tx_done(20);
    chk(5, txm_n == 36, "number of frames"); chk(3, tx_match(0, 36), "order with writes at frame starts");
    chk(7, seen > 0, "coincident write reached");
  end
endtask
