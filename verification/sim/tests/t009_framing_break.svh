// Testcase : TEST-009 (framing error and break)
// Priority : high - noise and break must not create characters
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-ERR-003, REQ-FUNC-007, REQ-INT-001, REQ-INT-002; OP-008
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 3, framing interrupt on.
// Flow     : good byte; frame with a low stop bit; clear the flag while the line is still low; line high; break of 30 bit times; good byte
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : bad byte stored, flag set again and again in a break, receiver stuck after the break
// Replay   : python run.py --test 9 --seed <n>     Waveform: waves/t009.vcd (window opened by wave(1))
// Checks   : C1 flag set by the low stop bit | C2 interrupt follows | C3 flag stays 0 after the clear while the line is low | C4 no byte stored
//            C5 good byte received after the error | C6 a break gives one error | C7 receiver busy until the line is high, then idle
task t009;
  integer k; reg [7:0] g;
  begin
    n_chk = 7; need(8); need(6); need(13);
    for (k = 0; k < 20; k = k + 1) begin
      init(3, RXON, 4, 8, 16); g = $random(seed); #(1 + 3 * k); send(8'h11 + k, bt(3), 1); if (k == 1) wave(1);
      fork begin line(0, bt(3)); line(k[0], 8 * bt(3)); line(0, (3 + k % 4) * bt(3)); pin_rx = 1; end
        begin #(9.8 * bt(3)); align; rd(RAW); chk(1, rdata[4], "framing flag"); chk(2, irq, "framing interrupt"); wr(RAW, 16); clks(2); chk(2, !irq, "interrupt cleared"); rd(RAW); chk(3, !rdata[4], "one error only"); rd(STS); chk(7, rdata[17], "waits for a high line"); end join
      #(bt(3)); align; if (k == 1) wave(0); rd(RAW); chk(3, !rdata[4], "no second error"); rd(STS); chk(4, rdata[12:8] == 1, "bad byte not stored"); chk(7, !rdata[17], "idle after a high line");
      fork begin line(0, 30 * bt(3)); pin_rx = 1; end begin #(12 * bt(3)); align; rd(RAW); chk(6, rdata[4], "break sets the flag"); wr(RAW, 16); end join
      #(bt(3)); align; rd(RAW); chk(6, !rdata[4], "break gives one error"); send(g, bt(3), 1); align;
      rd(RXD); chk(4, rdata == {24'd1, 8'h11 + k[7:0]}, "first byte untouched"); rd(RXD); chk(5, rdata == {24'd1, g}, "good byte after the errors"); rd(RXD); chk(4, rdata == 0, "nothing else stored");
    end
    // clear the flag at every distance to the stop sample: an event in the same cycle or later keeps the flag
    for (k = 0; k < 16; k = k + 1) begin
      init(1, RXON, 4, 8, 16); #3; fork begin line(0, 10 * bt(1)); pin_rx = 1; end begin clks(144 + k); wr(RAW, 16); end join align; rd(RAW); if (k == 0) chk(1, rdata[4], "early clear, flag set later"); if (k == 15) chk(1, !rdata[4], "late clear");
    end
  end
endtask
