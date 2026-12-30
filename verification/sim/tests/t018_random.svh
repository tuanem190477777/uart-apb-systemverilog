// Testcase : TEST-018 (random full duplex)
// Priority : high - unplanned combinations
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-002, REQ-FUNC-007, REQ-FUNC-009, REQ-INT-001, REQ-ERR-001, REQ-ERR-002; COV-001 to COV-005
// Setup    : CFG-BASE, 50 MHz, after reset. Random divisor 1 to 3, thresholds and enables.
// Flow     : phase A: no clear, byte queues are checked. phase B: also clears, injection, switching off, rejected accesses, bad frames; the reference model judges
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : any interaction that the directed tests miss
// Replay   : python run.py --test 18 --seed <n>     Waveform: waves/t018.vcd (window opened by wave(1))
// Checks   : C1 transmitted bytes | C2 received bytes | C3 levels in uart_sts never above the written bytes or 16 | C4 every kind of flag seen | C5 many reads compared by the reference model
//            C6 no mismatch in any cycle
task t018;
  integer r, i, j, op, n, d, sent, e; reg [7:0] tx [0:1023]; reg [4:0] seen; reg run;
  begin
    n_chk = 6; need(1); need(6); need(10); need(13); need(14); need(16); need(24); needa(17); seen = 0;
    for (r = 0; r < 4; r = r + 1) begin
      d = rnd(1, 3); init(d, TXON | RXON, rnd(0, 16), rnd(1, 16), $random(seed)); rx_n = 0; n = 60; e = 0; for (i = 0; i < n; i = i + 1) tx[i] = $random(seed);
      fork
        for (j = 0; j < n; j = j + 1) begin #(rnd(1, 6000 * d) + 0.5); send(tx[j], bt(d), 1); end
        while ((rx_n < n || exp_n < n) && e < 60000) begin
          e = e + 1; op = rnd(0, 9);
          if (op < 4) begin rd(STS); chk(3, rdata[4:0] <= exp_n && rdata[12:8] <= 16, "levels plausible"); for (i = rnd(1, 16 - rdata[4:0]); i > 0 && exp_n < n && rdata[4:0] < 16; i = i - 1) put($random(seed)); end
          else if (op < 7) begin rd(STS); if (rdata[12:8] > 0 || op == 6) begin rd(RXD); if (rdata[8]) begin rx_b[rx_n] = rdata[7:0]; rx_n = rx_n + 1; end end end
          else if (op == 7) begin rd(RAW); seen = seen | rdata[4:0]; wr(RAW, $random(seed)); end
          else if (op == 8) wr(THR, $random(seed) & 32'h1F1F); else wr(IRQEN, $random(seed));
          rd(STS); if (rdata[12:8] < 10) clks(rnd(0, 60));
        end
      join
      align; tx_done(n); chk(1, txm_n == n && tx_match(0, n), "transmitted bytes"); chk(2, rx_n == n, "number of received bytes"); for (i = 0; i < n; i = i + 1) chk(2, rx_b[i] === tx[i], "received byte");
    end
    mon_en = 0; wave(1);
    for (r = 0; r < 6; r = r + 1) begin
      d = rnd(1, 2); init(d, TXON | RXON, rnd(0, 16), rnd(1, 16), $random(seed)); run = 1;
      fork
        while (run) begin #(rnd(1, 3000) + 0.5); send($random(seed), bt(d), rnd(0, 7) != 0); end
        begin
          for (e = 0; e < 2200; e = e + 1) begin
            op = rnd(0, 39);
            if (op < 12) wr(TXD, $random(seed)); else if (op < (r[0] ? 14 : 24)) rd(RXD); else if (op < 26) begin rd(RAW); seen = seen | rdata[4:0]; wr(RAW, $random(seed)); end
            else if (op == 26) wr(CMD, rnd(0, 3)); else if (op == 27) wr(CTRL, rnd(0, 3)); else if (op == 28 || op == 29) wr(CTRL, 3); else if (op == 30) wr(INJ, $random(seed)); else if (op == 31) wr(THR, $random(seed));
            else if (op == 32) xfer($random(seed), $random(seed) & 63, $random(seed), $random(seed), $random(seed)); else if (op == 33) wr(IRQEN, $random(seed)); else if (op == 34) clks(rnd(0, 700)); else rd(rnd(0, 12) * 4);
            if (r == 0 && e == 60) wave(0);
          end
          run = 0;
        end
      join
      align; pin_rx = 1; wr(CTRL, 0); clks(400);
    end
    chk(4, seen == 31, "all five flags seen"); chk(5, u_ref.reads > 2000, "reads compared"); chk(6, u_ref.bad == 0, "no mismatch");
  end
endtask
