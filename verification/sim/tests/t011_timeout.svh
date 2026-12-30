// Testcase : TEST-011 (receive timeout)
// Priority : high - last characters of a line must reach software
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-010, REQ-INT-001, REQ-INT-002, REQ-FUNC-012, REQ-FUNC-013; OP-012, COL-010
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 1, timeout interrupt on.
// Flow     : one byte, wait, measure; clear with the condition true; read; restart by a new byte; read, clear or disable near the limit
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : wrong limit, counter not restarted, flag that cannot be cleared or comes back
// Replay   : python run.py --test 11 --seed <n>     Waveform: waves/t011.vcd (window opened by wave(1))
// Checks   : C1 interrupt 640 ticks after the byte is stored (+3 cycles) | C2 no flag before | C3 clear while the condition holds has no effect
//            C4 read ends the condition, then the clear works | C5 a new byte restarts the count | C6 read, FIFO clear or disable near the limit: flag only if the limit was reached
//            C7 no timeout with an empty FIFO
task t011;
  integer k, c0, c1, h; reg f;
  begin
    n_chk = 7; need(12); need(29); need(16); need(17); h = 0;
    init(1, RXON, 4, 8, 2); #3; fork send(8'h42, bt(1), 1); begin while (!`C.w_rx_push) align; c0 = u_ref.cycles; end join
    while (u_ref.cycles < c0 + 630) align; wave(1); rd(RAW); chk(2, !rdata[1] && !irq, "no early timeout"); while (!irq && u_ref.cycles < c0 + 800) align; c1 = u_ref.cycles;
    chk(1, c1 - c0 == 643, "timeout after 640 ticks"); wr(RAW, 2); clks(3); rd(RAW); chk(3, rdata[1] && irq, "condition holds, flag stays"); rd(RXD); chk(4, rdata == 32'h142, "byte still there");
    wr(RAW, 2); clks(3); chk(4, !irq, "interrupt cleared"); wave(0); rd(RAW); chk(4, !rdata[1], "flag cleared"); clks(1300); rd(RAW); chk(7, !rdata[1], "no timeout while empty");
    #3 send(1, bt(1), 1); clks(400); #3 send(2, bt(1), 1); clks(500); rd(RAW); chk(5, !rdata[1], "restarted by a new byte"); clks(200); rd(RAW); chk(5, rdata[1], "timeout after the second byte");
    // a read acts in the first ACCESS cycle, a clear or disable one cycle later, so the last cycle without a flag differs by one
    for (k = 0; k < 36; k = k + 1) begin
      init(1, RXON, 4, 8, 2); #3; send(8'h42, bt(1), 1); #3; send(8'h43, bt(1), 1); align; while (`C.reg_rx_idle_cnt < 628 + k / 3) align;
      case (k % 3) 0: rd(RXD); 1: wr(CMD, 2); default: wr(CTRL, 0); endcase
      clks(2); f = u_ref.raw[1]; rd(RAW); chk(6, rdata[1] == (k / 3 >= (k % 3 == 0 ? 10 : 9)), "flag only when the limit was reached"); wr(RAW, 2); clks(30); rd(RAW); chk(6, !rdata[1], "condition gone");
    end
  end
endtask
