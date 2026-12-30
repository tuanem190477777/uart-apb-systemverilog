// Testcase : TEST-016 (FIFO clear and receiver off)
// Priority : high - restart of a session
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-012, REQ-FUNC-013, REQ-FUNC-004, REQ-ERR-002; OP-016, OP-017, COL-004, COL-006, COL-008
// Setup    : CFG-BASE, 50 MHz, after reset. Part A transmitter off; part B divisor 3; part C receiver on, divisor 1.
// Flow     : A: clear each FIFO at every level. B: clear around the start of a frame. C: clear around the stop sample; receiver off in every position of a frame
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : wrong FIFO cleared, running frame damaged, false byte or flag after switching off
// Replay   : python run.py --test 16 --seed <n>     Waveform: waves/t016.vcd (window opened by wave(1))
// Checks   : C1 addressed FIFO empty | C2 other FIFO unchanged | C3 command reads 0 | C4 frame started at the clear goes out with the right byte, the rest is gone
//            C5 clear near the stop sample: byte stored only when the clear came first | C6 receiver off: no flag, idle, stored bytes kept | C7 next frame after switching on is correct
task t016;
  integer l, j, k, n; reg [7:0] b;
  begin
    n_chk = 7; need(16); need(17); need(25); need(27); need(23); mon_en = 0;
    for (l = 0; l <= 16; l = l + 1) begin
      init(1, 0, 4, 8, 0); for (k = 0; k < 16; k = k + 1) wr(TXD, 8'h20 + k); wr(CTRL, 7); clks(2600); wr(CTRL, 0); for (k = 0; k < 16 - l; k = k + 1) rd(RXD); for (k = 0; k < l; k = k + 1) wr(TXD, 8'h60 + k); clks(2);
      if (l == 9) wave(1); wr(CMD, 1); clks(1); rd(STS); chk(1, rdata[4:0] == 0 && rdata[18], "transmit FIFO empty"); chk(2, rdata[12:8] == l, "receive FIFO unchanged"); rd(CMD); chk(3, rdata == 0, "command 0");
      for (k = 0; k < 3; k = k + 1) wr(TXD, k); wr(CMD, 2); clks(1); rd(STS); chk(1, rdata[12:8] == 0 && rdata[20], "receive FIFO empty"); chk(2, rdata[4:0] == 3, "transmit FIFO unchanged"); rd(RXD); chk(1, rdata == 0, "nothing to read"); wave(0);
    end
    mon_en = 1;
    for (k = 0; k < 24; k = k + 1) begin
      init(3 + k / 12, 0, 4, 8, 0); put($random(seed)); put($random(seed)); put($random(seed)); wr(CTRL, TXON); clks(k % 12); wr(CMD, 1); clks(3); rd(STS); n = rdata[16]; chk(1, rdata[4:0] == 0, "empty after clear"); clks(900);
      chk(4, txm_n == n && tx_match(0, n), "running frame complete, rest gone");
    end
    // eight sweeps: with random synchronizer delay one sweep can miss the exact cycle
    for (j = 0; j < 192; j = j + 1) begin
      k = j % 24; init(1, RXON, 4, 8, 24); b = $random(seed); #3; fork send(b, bt(1), 1); begin clks(140 + k); wr(CMD, 2); end join
      align; clks(4); rd(STS); n = rdata[12:8]; chk(5, n == 0 || n == 1, "at most one byte"); rd(RXD); chk(5, rdata == (n ? {24'd1, b} : 0), "byte only when stored after the clear"); if (k == 0) chk(5, n == 1, "early clear keeps the byte"); if (k == 23) chk(5, n == 0, "late clear removes it");
    end
    for (k = 0; k < 80; k = k + 1) begin
      init(1, RXON, 4, 8, 24); b = $random(seed); #3; send(8'h99, bt(1), 1); #3; fork send(b & (k[0] ? 8'hFF : 8'h0F), bt(1), k[1]); begin clks(k < 24 ? 138 + k : (k - 24) * 3); wr(CTRL, TXON); clks(1); rd(STS); n = rdata[12:8]; if (k >= 30) chk(6, n == 1 || k > 70, "stored byte kept"); chk(6, !rdata[17], "idle at once"); end join
      align; clks(40); rd(STS); chk(6, rdata[12:8] == n, "no byte while off"); rd(RAW); if (k >= 26 && k < 68) chk(6, rdata[4:3] == 0, "no flag"); wr(CTRL, RXON); clks(5); #3 send(8'h5C, bt(1), 1); align; for (l = 0; l < n; l = l + 1) begin rd(RXD); if (l == 0) chk(6, rdata == 32'h199, "old byte kept"); end rd(RXD); chk(7, rdata == 32'h15C, "next frame correct");
    end
  end
endtask
