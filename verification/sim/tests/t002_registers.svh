// Testcase : TEST-002 (registers and status)
// Priority : high - software depends on every address and bit
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-REG-001, REQ-REG-002, REQ-IF-001, REQ-FUNC-002; sections 11.1 to 11.4
// Setup    : CFG-BASE, 50 MHz, after reset. Transmitter off for the level part, then loopback with divisor 1.
// Flow     : read reset values; write and read back; free addresses; fill the transmit FIFO byte by byte and read uart_sts; empty it by loopback and read again
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : wrong address decode, wrong bit position, status sampled in the wrong cycle
// Replay   : python run.py --test 2 --seed <n>     Waveform: waves/t002.vcd (window opened by wave(1))
// Checks   : C1 version | C2 read back | C3 reserved bits 0 | C4 free address reads 0 without error and changes nothing | C5 3-cycle access
//            C6 transmit level and flags | C7 receive level and flags | C8 write-only effect of uart_cmd reads 0 | C9 PPROT ignored
task t002;
  integer k, j; reg [31:0] v; reg [15:0] a [0:4]; reg [31:0] m [0:4];
  begin
    n_chk = 9; need(1); need(16); needa(24); needa(25);
    a[0] = BAUD; m[0] = 32'hFFFF; a[1] = THR; m[1] = 32'h1F1F; a[2] = TXD; m[2] = 32'hFF; a[3] = IRQEN; m[3] = 31; a[4] = INJ; m[4] = 31;
    wave(1); rd(VERSION); chk(1, rdata == 32'h0001_0000 && !rerr, "version 1.0"); wr(VERSION, 32'hFFFF_FFFF); rd(VERSION); chk(1, rdata == 32'h0001_0000, "version is read only"); wave(0);
    for (j = 0; j < 8; j = j + 1) for (k = 0; k < 5; k = k + 1) begin
      v = (j == 0) ? 32'hFFFF_FFFF : (j == 1) ? 0 : $random(seed); wr(a[k], v); chk(5, rcyc == 3 && !rerr, "write takes 3 cycles");
      rd(a[k]); chk(2, (rdata & m[k]) == (v & m[k]), "read back"); chk(3, (rdata & ~m[k]) == 0, "reserved bits"); chk(5, rcyc == 3 && !rerr, "read takes 3 cycles");
    end
    wr(INJ, 0); wr(BAUD, 0); for (j = 0; j < 8; j = j + 1) begin wr(CTRL, 32'hFFFF_FFF8 | j); rd(CTRL); chk(2, rdata == j, "uart_ctrl read back"); end wr(CTRL, 0);
    wr(BAUD, 16'h1234); wr(CMD, 3); clks(1); rd(CMD); chk(8, rdata == 0, "command returns to 0");
    for (j = 0; j < 16; j = j + 1) begin
      v = (j == 0) ? 16'h30 : (j < 12) ? (16'h08 | 16'h20 << (j - 1)) & 16'hFFFF : 16'hFFFC; if (v[15:0] < 16'h30) v = 16'h40;
      wr(v[15:0], 32'hFFFF_FFFF); chk(4, !rerr && rcyc == 3, "free write"); rd(v[15:0]); chk(4, rdata == 0 && !rerr, "free read");
    end
    rd(BAUD); chk(4, rdata == 16'h1234, "no alias of uart_baud");
    xfer(1, BAUD, 1, 4'hF, 3'b111); xfer(0, BAUD, 0, 0, 3'b010); chk(9, rdata == 1 && !rerr, "PPROT ignored");
    init(1, 0, 4, 8, 0);
    for (k = 1; k <= 16; k = k + 1) begin
      put(k * 7); rd(STS); chk(6, rdata[4:0] == k && rdata[18] == 0 && rdata[19] == (k == 16) && rdata[16] == 0, "transmit level and flags");
    end
    mon_en = 0; wr(CTRL, TXON | RXON | LOOP); clks(170 * 16); wr(CTRL, 0);
    for (k = 16; k >= 0; k = k - 1) begin
      rd(STS); chk(7, rdata[12:8] == k && rdata[20] == (k == 0) && rdata[21] == (k == 16) && rdata[17] == 0, "receive level and flags"); rd(RXD);
      chk(7, rdata == (k ? {24'd1, exp_q[16 - k]} : 0), "looped byte");
    end
  end
endtask
