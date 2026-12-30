// Testcase : TEST-012 (threshold interrupts)
// Priority : high - main interrupt source of the driver
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-INT-001, REQ-INT-002, REQ-FUNC-002, REQ-FUNC-011; OP-013, COL-007
// Setup    : CFG-BASE, 50 MHz, after reset. Transmitter off while it fills; loopback moves the bytes to the receive FIFO.
// Flow     : for several thresholds move the transmit level 0 to 16, then the receive level 16 to 0; at each level clear all flags and read them back
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : compare with the wrong sign or off by one, clear that wins over the event, mask that blocks the flag
// Replay   : python run.py --test 12 --seed <n>     Waveform: waves/t012.vcd (window opened by wave(1))
// Checks   : C1 tx_thr flag equals (level <= threshold) | C2 rx_thr flag equals (level >= threshold) | C3 uart_irq_sts = raw AND enable
//            C4 interrupt pin = any enabled flag | C5 other flags stay 0 | C6 clear with the condition true leaves the flag 1
integer t12_th; reg [4:0] t12_e;
task t012_look(input integer tl, input integer rl);
    begin
      t12_e = $random(seed); wr(IRQEN, t12_e); wr(RAW, 31); clks(2); rd(RAW); chk(1, rdata[2] == (tl <= t12_th), "tx_thr"); chk(2, rdata[0] == (rl >= t12_th), "rx_thr"); chk(5, rdata[4:3] == 0 && rdata[1] == 0, "other flags");
      if (tl <= t12_th || rl >= t12_th) chk(6, (rdata & 5) != 0, "event wins over clear"); chk(4, irq == |(t12_e & {2'b00, tl <= t12_th, 1'b0, rl >= t12_th}), "interrupt pin"); rd(IRQSTS); chk(3, rdata == (t12_e & {2'b00, tl <= t12_th, 1'b0, rl >= t12_th}), "masked status");
    end
endtask
task t012;
  integer t, l;
  begin
    n_chk = 6; need(13); need(26); need(15); mon_en = 0;
    for (t = 0; t < 8; t = t + 1) begin
      t12_th = (t == 0) ? 0 : (t == 1) ? 1 : (t == 2) ? 15 : (t == 3) ? 16 : (t == 4) ? 17 : (t == 5) ? 31 : rnd(2, 14); init(1, 0, t12_th, t12_th, 0);
      for (l = 0; l <= 16; l = l + 1) begin if (l) wr(TXD, l); clks(2); if (t == 2 && l == 14) wave(1); t012_look(l, 0); end wave(0);
      wr(CTRL, TXON | RXON | LOOP); clks(165 * 16); wr(CTRL, 0);
      for (l = 16; l >= 0; l = l - 1) begin t012_look(0, l); rd(RXD); end
    end
  end
endtask
