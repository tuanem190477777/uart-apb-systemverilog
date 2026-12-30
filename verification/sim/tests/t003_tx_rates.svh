// Testcase : TEST-003 (transmit rates)
// Priority : high - a wrong rate makes the console unreadable
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-001, REQ-FUNC-005, REQ-PERF-001, REQ-FUNC-003; OP-003, section 9
// Setup    : CFG-BASE, 50 MHz, after reset. Transmitter on; divisors 326, 163, 81, 54, 27, 3, 2, 1 and 0.
// Flow     : for each divisor write bytes, let them leave back to back, measure; then divisor 0 with a waiting byte; then a new divisor
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : divisor off by one, wrong bit order, wrong cell length, tick with divisor 0
// Replay   : python run.py --test 3 --seed <n>     Waveform: waves/t003.vcd (window opened by wave(1))
// Checks   : C1 bytes and order | C2 frame length exactly 160 x D cycles | C3 rate error at most 0.5 % | C4 divisor 0: no frame and pin 1
//            C5 the waiting byte leaves after a new divisor | C6 number of frames
task t003;
  integer k, i, n, d [0:7]; real baud [0:7], err; reg [7:0] b;
  begin
    n_chk = 6; need(3); need(4); need(13);
    d[0]=326; d[1]=163; d[2]=81; d[3]=54; d[4]=27; d[5]=3; d[6]=2; d[7]=1; baud[0]=9600; baud[1]=19200; baud[2]=38400; baud[3]=57600; baud[4]=115200;
    for (k = 7; k >= 0; k = k - 1) begin
      init(d[k], TXON, 4, 8, 0); n = (k == 0) ? 2 : (k < 4) ? 3 : 6; if (k == 7) wave(1);
      for (i = 0; i < n; i = i + 1) begin b = (i == 0) ? 8'h55 : (i == 1) ? 8'h00 : (i == 2) ? 8'hFF : (i == 3) ? 8'hAA : $random(seed); put(b); end
      if (k == 7) begin clks(330); wave(0); end
      tx_done(n); chk(1, tx_match(0, n), "bytes on the pin"); chk(6, txm_n == n, "number of frames");
      for (i = 1; i < n; i = i + 1) begin
        chk(2, txm_t[i] - txm_t[i-1] == 160 * d[k] * 20, "frame length");
        if (k < 5) begin err = (1.0e9 * 10.0 / (txm_t[i] - txm_t[i-1])) / baud[k] - 1.0; chk(3, err < 0.005 && err > -0.005, "bit rate error"); end
      end
    end
    init(0, TXON, 4, 8, 0); pad_edges = 0; put(8'h96); clks(3000); rd(STS); chk(4, pad_edges == 0 && pin_tx && rdata[4:0] == 1 && !rdata[16], "divisor 0 sends nothing");
    mon_div = 5; wr(BAUD, 5); tx_done(1); chk(5, txm_n == 1 && tx_match(0, 1), "waiting byte sent with the new divisor");
  end
endtask
