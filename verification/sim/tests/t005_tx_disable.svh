// Testcase : TEST-005 (transmitter off in every position)
// Priority : medium - broken last character
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-004, REQ-FUNC-001, REQ-FUNC-002; OP-005, COL-009
// Setup    : CFG-BASE, 50 MHz, after reset. Divisor 2, three bytes.
// Flow     : write three bytes; switch the transmitter off after k cycles (the receiver stays on, so ticks go on); wait; check; switch it on again
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : frame cut off, frame started after the switch, waiting bytes lost
// Replay   : python run.py --test 5 --seed <n>     Waveform: waves/t005.vcd (window opened by wave(1))
// Checks   : C1 running frame complete and correct | C2 waiting bytes kept | C3 busy 0 after the frame | C4 no new frame while off, pin 1
//            C5 rest sent in order after switching on | C6 busy only while a frame runs
task t005;
  integer k, n0, w;
  begin
    n_chk = 6; need(5); need(28); need(3);
    for (k = 0; k < 52; k = k + 1) begin
      init(2, 0, 4, 8, 0); put($random(seed)); put($random(seed)); put($random(seed)); if (k == 20) wave(1);
      wr(CTRL, TXON); clks(k < 12 ? k : (k - 11) * 17); wr(CTRL, RXON); rd(STS); w = rdata[16]; chk(6, rdata[16] == (txm_n + rdata[4:0] < 3), "busy while a frame runs");
      clks(340); n0 = txm_n; rd(STS); chk(3, !rdata[16], "idle after the frame"); chk(2, rdata[4:0] == 3 - n0, "waiting bytes kept"); chk(1, tx_match(0, n0), "frames before the switch");
      pad_edges = 0; clks(200); chk(4, txm_n == n0 && pad_edges == 0 && pin_tx, "no frame while off"); if (k == 20) wave(0);
      wr(CTRL, TXON); tx_done(3); chk(5, txm_n == 3 && tx_match(0, 3), "rest in order");
    end
  end
endtask
