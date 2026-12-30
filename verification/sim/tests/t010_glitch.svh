// Testcase : TEST-010 (short low pulses)
// Priority : medium - noise on a loose cable
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-008, REQ-FUNC-006, REQ-ERR-003; OP-009
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 4.
// Flow     : low pulses of 1 to 7 ticks at random phases, then a good frame directly afterwards
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : false start accepted, flag set by noise, receiver not ready for the real start bit
// Replay   : python run.py --test 10 --seed <n>     Waveform: waves/t010.vcd (window opened by wave(1))
// Checks   : C1 no byte | C2 no error flag | C3 the pulse was seen (busy) | C4 idle again | C5 good byte after the pulse | C6 a low time of 10 ticks is a start bit
task t010;
  integer p, r, seen; reg [7:0] g;
  begin
    n_chk = 6; need(9); need(6);
    for (r = 0; r < 6; r = r + 1) for (p = 1; p <= 7; p = p + 1) begin
      init(4, RXON, 4, 8, 0); g = $random(seed); if (r == 0 && p == 7) wave(1); #(rnd(1, 90) + 0.5);
      fork line(0, p * 80); begin seen = 0; repeat (70) begin align; if (`C.o_rx_busy) seen = 1; end end join_any
      pin_rx = 1; wait fork; align; if (p > 1) chk(3, seen, "pulse seen"); rd(STS); chk(1, rdata[12:8] == 0, "no byte"); chk(4, !rdata[17], "idle again"); rd(RAW); chk(2, rdata[4:3] == 0, "no error flag");
      if (r == 0 && p == 7) wave(0); #(rnd(1, 90) + 0.5); send(g, bt(4), 1); align; rd(RXD); chk(5, rdata == {24'd1, g}, "good byte after the pulse");
    end
    init(4, RXON, 4, 8, 0); #3; line(0, 800); pin_rx = 1; #(11 * bt(4)); align; rd(RXD); chk(6, rdata == 32'h1FF, "10 ticks low is a start bit, data all 1");
  end
endtask
