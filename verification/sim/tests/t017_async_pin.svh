// Testcase : TEST-017 (asynchronous receive pin)
// Priority : high - the pin has no relation to the clock
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-IF-002, REQ-FUNC-006, REQ-PERF-002, REQ-FUNC-003; CDC-001
// Setup    : CFG-BASE, 50 MHz, after reset. Both engines on, divisors 2, 5 and 27; with +META the first synchronizer stage resolves late at random.
// Flow     : full-duplex traffic; every frame starts at a random phase and with a random rate within 3 %
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : logic before the synchronizer, dependence on one arrival time
// Replay   : python run.py --test 17 --seed <n>     Waveform: waves/t017.vcd (window opened by wave(1))
// Checks   : C1 every received byte | C2 number of received bytes | C3 no error flag | C4 transmitted bytes at the same time | C5 pin edges at many phases of the clock
//            C6 late captures happened in a metastable run (in the other branches: none)
task t017;
  integer c, i, n, d; reg [7:0] tx [0:63]; reg [19:0] ph; integer e;
  begin
    n_chk = 6; need(6); need(10); need(4); ph = 0; e = 0;
    for (c = 0; c < 9; c = c + 1) begin
      d = (c % 3 == 0) ? 2 : (c % 3 == 1) ? 5 : 27; n = (d == 27) ? 12 : 40; init(d, TXON | RXON, 4, 8, 0); rx_n = 0; for (i = 0; i < n; i = i + 1) tx[i] = $random(seed); if (c == 0) wave(1);
      fork
        for (i = 0; i < n; i = i + 1) begin #(rnd(0, 999) * 0.037 + 0.011); ph[($rtoi($realtime)) % 20] = 1; send(tx[i], bt(d) * (1.0 + (d == 2 ? 0 : rnd(-29, 29) * 0.001)), 1); end
        begin while (rx_n < n && e < 400000) begin e = e + 1; rd(STS); if (!rdata[19] && exp_n < n) put($random(seed)); if (exp_n == 2) wave(0); drain; end end
      join
      align; tx_done(n); chk(2, rx_n == n, "number of bytes"); for (i = 0; i < n; i = i + 1) chk(1, rx_b[i] === tx[i], "received byte"); chk(4, txm_n == n && tx_match(0, n), "transmitted bytes"); rd(RAW); chk(3, rdata[4:3] == 0, "no error flag");
    end
    chk(5, $countones(ph) > 12, "many phases"); chk(6, meta ? late_n > 50 : late_n == 0, "late captures");
  end
endtask
