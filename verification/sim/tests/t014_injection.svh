// Testcase : TEST-014 (interrupt injection)
// Priority : medium - driver self-test
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-INT-003, REQ-INT-001, REQ-INT-002; OP-018, COL-011 (order of the two writes)
// Setup    : CFG-BASE, 50 MHz, after reset. 5 bytes in the transmit FIFO, thresholds 4 and 8, so that no real event is active.
// Flow     : for each event write the injection bit; clear the flag while the bit is 1; write 1 again; then 0 and 1
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : injection by level instead of edge, wrong bit mapping, side effect on a FIFO
// Replay   : python run.py --test 14 --seed <n>     Waveform: waves/t014.vcd (window opened by wave(1))
// Checks   : C1 only the matching flag is set | C2 interrupt with the enable, not without | C3 clear works while the bit is 1 | C4 writing 1 over 1 does nothing
//            C5 a new 0 to 1 change sets it again | C6 FIFO levels unchanged
task t014;
  integer i, k;
  begin
    n_chk = 6; need(18); need(13); need(26); init(1, 0, 4, 8, 0); for (i = 0; i < 5; i = i + 1) wr(TXD, i); clks(3); wr(RAW, 31); clks(2); wave(1);
    for (k = 0; k < 40; k = k + 1) begin
      i = (k < 5) ? k : rnd(0, 4); wr(IRQEN, 0); wr(INJ, 1 << i); clks(2); chk(2, !irq, "masked"); rd(RAW); chk(1, rdata == (1 << i), "matching flag only"); wr(IRQEN, 1 << i); clks(2); chk(2, irq, "enabled");
      wr(RAW, 1 << i); clks(3); rd(RAW); chk(3, rdata == 0 && !irq, "cleared while the bit is 1"); wr(INJ, 1 << i); clks(3); rd(RAW); chk(4, rdata == 0, "no new edge");
      wr(INJ, 0); wr(INJ, 1 << i); clks(3); rd(RAW); chk(5, rdata == (1 << i), "new edge"); wr(INJ, 0); wr(RAW, 31); rd(STS); chk(6, rdata[4:0] == 5 && rdata[12:8] == 0, "FIFOs unchanged"); if (k == 1) wave(0);
    end
    wr(INJ, 31); clks(2); rd(RAW); chk(1, rdata == 31, "all five at once");
  end
endtask
