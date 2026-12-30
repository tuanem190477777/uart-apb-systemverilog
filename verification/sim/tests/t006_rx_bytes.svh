// Testcase : TEST-006 (receive all bytes)
// Priority : high - basic receive path
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-009; OP-006, OP-010, OP-011, COL-001, COL-003
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 1.
// Flow     : send all 256 values back to back while software reads at random times; then read once more
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : wrong bit order, lost byte, read that removes two bytes, stale data on empty
// Replay   : python run.py --test 6 --seed <n>     Waveform: waves/t006.vcd (window opened by wave(1))
// Checks   : C1 every byte and its order | C2 number of bytes | C3 empty read gives 0 | C4 no error flag | C5 receive busy during a frame, idle afterwards
//            C6 level 0 and rx_empty after the last read
task t006;
  integer i, j, busy; 
  begin
    n_chk = 6; need(6); need(10); need(11); need(20); need(22); init(1, RXON, 4, 8, 0); rx_n = 0; busy = 0;
    fork
      begin #7; for (i = 0; i < 256; i = i + 1) send(i ^ 8'h4B, bt(1), 1); end
      begin wave(1); while (rx_n < 256 && $time < 2_000_000) begin drain; chk(3, rdata == 0, "empty read"); rd(STS); busy = busy + rdata[17]; if (rx_n > 2) wave(0); clks(rnd(0, 40)); end end
    join
    align; clks(20); drain; chk(2, rx_n == 256, "256 bytes"); for (i = 0; i < 256; i = i + 1) chk(1, rx_b[i] === (i[7:0] ^ 8'h4B), "byte value and order");
    // a read at every distance to the stop sample while two bytes wait
    // eight sweeps: with random synchronizer delay one sweep can miss the exact cycle
    for (j = 0; j < 128; j = j + 1) begin
      i = j % 16; init(1, RXON, 4, 8, 0); #3; send(8'hA0 + i, bt(1), 1); send(8'hB0 + i, bt(1), 1); align; fork send(8'hC0 + i, bt(1), 1); begin clks(146 + i); rd(RXD); chk(1, rdata == 32'h1A0 + i, "oldest byte"); end join
      align; rd(STS); chk(2, rdata[12:8] == 2, "two bytes left"); rd(RXD); chk(1, rdata == 32'h1B0 + i, "second byte"); rd(RXD); chk(1, rdata == 32'h1C0 + i, "third byte"); 
    end
    chk(5, busy > 50, "busy seen"); rd(STS); chk(5, !rdata[17], "idle at the end"); chk(6, rdata[12:8] == 0 && rdata[20], "empty at the end"); rd(RAW); chk(4, rdata[4:3] == 0, "no error flag");
  end
endtask
