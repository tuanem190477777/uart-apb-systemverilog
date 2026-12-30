// Testcase : TEST-008 (receive overrun)
// Priority : high - loss must be visible to software
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-ERR-002, REQ-FUNC-009, REQ-INT-001, REQ-INT-002; OP-007, COL-002
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 2, overrun interrupt on.
// Flow     : receive 17 bytes without reading; check; recover; then repeat with a read around the stop sample of byte 17
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : old byte overwritten, missing flag, wrong result when read and sample coincide
// Replay   : python run.py --test 8 --seed <n>     Waveform: waves/t008.vcd (window opened by wave(1))
// Checks   : C1 overrun flag | C2 level stays 16 | C3 first 16 bytes kept | C4 interrupt | C5 next byte received after recovery
//            C6 read near the sample: either flag and 15 old bytes, or no flag and the new byte stored | C7 coincidence reached
task t008;
  integer k, i, h0; reg [7:0] b [0:17];
  begin
    n_chk = 7; need(7); need(21); need(26);
    for (k = 0; k < 24; k = k + 1) begin
      init(2, RXON, 4, 31, 8); for (i = 0; i < 18; i = i + 1) b[i] = $random(seed); rx_n = 0; #3; for (i = 0; i < 16; i = i + 1) send(b[i], bt(2), 1); align; h0 = u_chk.hit[21];
      if (k == 0) begin
        send(b[16], bt(2), 1); align; wave(1); clks(5); rd(RAW); chk(1, rdata[3], "overrun flag"); chk(4, irq, "overrun interrupt"); rd(STS); chk(2, rdata[12:8] == 16 && rdata[21], "level 16");
        wr(RAW, 8); clks(2); chk(4, !irq, "interrupt cleared"); drain; wave(0); chk(3, rx_n == 16, "16 bytes"); for (i = 0; i < 16; i = i + 1) chk(3, rx_b[i] === b[i], "old bytes kept");
        send(b[17], bt(2), 1); align; rd(RXD); chk(5, rdata == {24'd1, b[17]}, "next byte after recovery"); rd(RAW); chk(5, !rdata[3], "no new overrun");
      end else begin
        fork send(b[16], bt(2), 1); begin clks(296 + k); rd(RXD); chk(6, rdata == {24'd1, b[0]}, "oldest byte read"); end join
        align; rd(RAW); i = rdata[3]; rd(STS); chk(6, rdata[12:8] == (i ? 15 : 16), "level fits the flag"); if (u_chk.hit[21] != h0) chk(1, i, "overrun although a byte is read");
        drain; chk(6, rx_n == (i ? 15 : 16) && rx_b[0] === b[1] && rx_b[14] === b[15] && (i || rx_b[15] === b[16]), "bytes fit the flag");
      end
    end
    // clear the flag at every distance to the stop sample while the FIFO stays full
    init(1, RXON, 4, 31, 8); #3; for (i = 0; i < 16; i = i + 1) send(i, bt(1), 1);
    for (k = 0; k < 16; k = k + 1) begin align; wr(RAW, 8); #3; fork send(8'h77, bt(1), 1); begin clks(144 + k); wr(RAW, 8); end join align; rd(RAW); if (k == 0) chk(1, rdata[3], "early clear, flag set later"); if (k == 15) chk(1, !rdata[3], "late clear"); end
    chk(7, u_chk.hit[21] > 0, "coincidence reached");
  end
endtask
