// Testcase : TEST-015 (loopback)
// Priority : medium - board self-test
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-011, REQ-FUNC-001, REQ-FUNC-007, REQ-ERR-003
// Setup    : CFG-BASE, 50 MHz, after reset. Loopback on, both engines on, divisor 1; random activity on the receive pin.
// Flow     : send 256 values and read them back; then loopback off and receive from the pin
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : pin not isolated, transmit pin active, loopback path inverted
// Replay   : python run.py --test 15 --seed <n>     Waveform: waves/t015.vcd (window opened by wave(1))
// Checks   : C1 every byte returns | C2 transmit pin never moves | C3 no error flag | C4 number of bytes | C5 receive pin works again after loopback | C6 the receive pin was active meanwhile
task t015;
  integer i, sent; reg run;
  begin
    n_chk = 6; need(15); need(6); need(10); init(1, TXON | RXON | LOOP, 4, 8, 0); rx_n = 0; pad_edges = 0; run = 1; wave(1);
    fork
      while (run) line($random(seed) & 1, rnd(21, 700) + 0.25);
      begin
        sent = 0; while (rx_n < 256 && $time < 3_000_000) begin rd(STS); if (!rdata[19] && sent < 256) begin wr(TXD, sent * 5 + 1); sent = sent + 1; end drain; if (rx_n == 1) wave(0); end
        run = 0;
      end
    join
    align; wr(CTRL, 0); chk(4, rx_n == 256, "256 bytes"); for (i = 0; i < 256; i = i + 1) chk(1, rx_b[i] === ((i * 5 + 1) & 255), "looped byte");
    chk(2, pad_edges == 0 && pin_tx, "transmit pin quiet"); chk(6, rx_edges > 100, "receive pin active"); rd(RAW); chk(3, rdata[4:3] == 0, "no error flag");
    pin_rx = 1; clks(4); wr(CTRL, RXON); clks(4); #3 send(8'hD2, bt(1), 1); align; rd(RXD); chk(5, rdata == 32'h1D2, "receive pin works again");
  end
endtask
