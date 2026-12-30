// Testcase : TEST-007 (receive rate tolerance)
// Priority : high - cheap USB adapters are off by some percent
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-PERF-002, REQ-FUNC-006, REQ-INT-001, REQ-INT-002
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, threshold 4, interrupt on; divisors 27 and 326.
// Flow     : send back-to-back frames 3 % slower and 3 % faster with a random start phase; software waits for the interrupt, reads, clears
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : wrong sample point, sample point that drifts, no new start detection right after the stop bit
// Replay   : python run.py --test 7 --seed <n>     Waveform: waves/t007.vcd (window opened by wave(1))
// Checks   : C1 every byte and its order | C2 number of bytes | C3 no framing error | C4 no overrun | C5 threshold interrupt arrives for each group of 4
//            C6 interrupt 0 after service
task t007;
  integer c, i, n, d, g; real b; reg [7:0] tx [0:63];
  begin
    n_chk = 6; need(6); need(13); need(10);
    for (c = 0; c < 6; c = c + 1) begin
      d = (c < 4) ? 27 : 326; n = (c < 4) ? 32 : 4; b = bt(d) * (c[0] ? 1.03 : 0.97); init(d, RXON, 4, 4, 1); rx_n = 0;
      for (i = 0; i < n; i = i + 1) tx[i] = (c < 2 && i < 4) ? {8{i[0]}} ^ {i[1], 7'd0} : $random(seed);
      fork
        begin #(rnd(0, 400 * d) + 0.5); for (i = 0; i < n; i = i + 1) send(tx[i], b, 1); end
        for (g = 0; g < n / 4; g = g + 1) begin : grp
          integer lim; lim = 0; while (!irq && lim < 900 * d) begin align; lim = lim + 1; end
          chk(5, irq, "threshold interrupt"); if (c == 0 && g == 0) wave(1); drain; wr(RAW, 1); clks(3); chk(6, !irq, "interrupt cleared"); if (c == 0 && g == 0) wave(0);
        end
      join
      align; clks(20 * d); drain; chk(2, rx_n == n, "number of bytes"); for (i = 0; i < n; i = i + 1) chk(1, rx_b[i] === tx[i], "byte value");
      rd(RAW); chk(3, !rdata[4], "no framing error"); chk(4, !rdata[3], "no overrun");
    end
  end
endtask
