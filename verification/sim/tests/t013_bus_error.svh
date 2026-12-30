// Testcase : TEST-013 (rejected bus accesses)
// Priority : high - a byte write must not corrupt the IP
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-ERR-004, REQ-IF-001, REQ-FUNC-009, REQ-INT-001; OP-014, section 11.4
// Setup    : CFG-BASE, 50 MHz, after reset. Both FIFOs filled, some flags set, transmitter off.
// Flow     : partial-strobe writes and misaligned accesses to every register; after each group read everything back
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : side effect of a rejected access, missing error, error that stays for the next access
// Replay   : python run.py --test 13 --seed <n>     Waveform: waves/t013.vcd (window opened by wave(1))
// Checks   : C1 PSLVERR 1 | C2 answer in the first ACCESS cycle | C3 no register changed | C4 FIFO levels unchanged | C5 flags unchanged
//            C6 head byte still there | C7 the next legal access has no error
task t013;
  integer r, s; reg [31:0] snap [0:11];
  begin
    n_chk = 7; need(14); needa(17); needa(18); needa(19); mon_en = 0;
    init(1, 0, 2, 3, 5'h15); wr(TXD, 8'h31); wr(TXD, 8'h32); wr(TXD, 8'h33); wr(CTRL, TXON | RXON | LOOP); clks(600); wr(CTRL, 0); wr(TXD, 8'h41); wr(TXD, 8'h42); wr(TXD, 8'h43); wr(BAUD, 16'h5A5A); wr(INJ, 8); clks(3);
    for (r = 0; r < 12; r = r + 1) if (r != 7) begin rd(4 * r); snap[r] = rdata; end
    wave(1);
    for (r = 0; r < 12; r = r + 1) begin
      for (s = 0; s < 15; s = s + 1) begin xfer(1, 4 * r, 32'hFFFF_FFFF, s, 0); chk(1, rerr, "partial strobe error"); chk(2, rcyc == 2, "no wait state"); end
      for (s = 1; s < 4; s = s + 1) begin
        xfer(1, 4 * r + s, 32'hFFFF_FFFF, 15, 0); chk(1, rerr, "misaligned write error"); chk(2, rcyc == 2, "no wait state"); xfer(0, 4 * r + s, 0, 0, 0); chk(1, rerr, "misaligned read error"); chk(2, rcyc == 2, "no wait state");
      end
      wave(0); rd(STS); chk(7, !rerr && rcyc == 3, "legal access after an error"); chk(4, rdata[4:0] == 3 && rdata[12:8] == 3, "levels unchanged");
    end
    for (r = 0; r < 12; r = r + 1) if (r != 7) begin rd(4 * r); chk(r == 8 ? 5 : 3, rdata == snap[r], "register unchanged"); end
    rd(RXD); chk(6, rdata == 32'h131, "head byte still there");
  end
endtask
