// Scenarios of the waveform plan (HDS section 10.3), run as TEST 101 to 117. compare_waves.py looks for the window of each specification figure in the dump.
task fill_rx(input integer n, input [7:0] b); integer i; begin mon_en = 0; for (i = 0; i < n; i = i + 1) wr(TXD, b); wr(CTRL, 7); clks(165 * n + 20); wr(CTRL, 0); clks(2); wr(RAW, 31); end endtask
task wf(input integer n);
  integer i;
  begin
    need_apb = 0; mon_en = 0; init(1, 0, 4, 8, 0);  // the scenarios are for the figures; the tests judge the assertions
    case (n)
      1: begin for (i = 0; i < 9; i = i + 1) wr(TXD, 0); wr(CTRL, 7); clks(165 * 9 + 20); wr(CTRL, 0); wr(IRQEN, 31); for (i = 0; i < 4; i = i + 1) wr(TXD, 0); wr(CTRL, 1); while (!(`C.reg_fsm_tx_current_state == 2 && irq)) align; clks(20); wave(1); clks(4); #3 rst_n = 0; clks(4); #3 rst_n = 1; clks(6); end
      2: begin wr(BAUD, 27); wr(CTRL, 1); wave(1); for (i = 0; i < 27; i = i + 1) begin fast_reset; wr(BAUD, 27); wr(CTRL, 1); clks(20 + i); wr(TXD, 8'h4B); clks(40); end end
      3: begin for (i = 0; i < 16; i = i + 1) wr(TXD, 1); clks(3); wave(1); clks(2); wr(TXD, 8'h4B); clks(8); end
      4: begin wr(CTRL, 1); clks(20); wave(1); clks(50); wr(TXD, 8'h4B); clks(400); end
      5: begin wr(TXD, 8'h4B); wr(TXD, 8'hA5); wr(TXD, 8'h33); wave(1); clks(40); wr(CTRL, 1); clks(224); wr(CTRL, 0); clks(300); end
      6: begin fill_rx(7, 1); wr(IRQEN, 1); wr(CTRL, 2); wave(1); clks(48); #3 send(8'h4B, bt(1), 1); clks(80); end
      7: begin fill_rx(16, 1); wr(BAUD, 3); wr(THR, 32'h041F); wr(RAW, 31); wr(IRQEN, 8); wr(CTRL, 2); clks(20); wave(1); #3 send(8'h4B, bt(3), 1); clks(40); end
      8: begin wr(IRQEN, 16); wr(CTRL, 2); clks(20); wave(1); clks(40); #3 send(8'h4B, bt(1), 0); pin_rx = 0; #(2 * bt(1)); pin_rx = 1; clks(80); end
      9: begin wr(CTRL, 2); clks(20); wave(1); clks(10); #3 pin_rx = 0; #100 pin_rx = 1; clks(40); end
      10: begin fill_rx(1, 8'h4B); wr(CTRL, 2); clks(3); wave(1); clks(2); rd(RXD); clks(1); rd(RXD); clks(6); end
      11: begin wr(IRQEN, 2); wr(CTRL, 2); clks(20); wave(1); #3 send(8'h4B, bt(1), 1); clks(700); rd(RXD); wr(RAW, 2); clks(12); end
      12: begin fill_rx(7, 8'h11); wr(BAUD, 3); wr(IRQEN, 1); wr(CTRL, 2); clks(20); wave(1); #3 send(8'h4B, bt(3), 1); clks(20); rd(RXD); wr(RAW, 1); clks(12); end
      13: begin wr(BAUD, 27); wave(1); clks(2); xfer(1, BAUD, 32'h36, 4'h3, 0); clks(1); xfer(1, BAUD + 2, 32'h36, 4'hF, 0); clks(1); wr(BAUD, 32'h36); clks(8); end
      14: begin wr(CTRL, 7); clks(20); wave(1); clks(40); wr(TXD, 8'h4B); clks(350); end
      15: begin fill_rx(9, 2); for (i = 0; i < 5; i = i + 1) wr(TXD, 1); clks(3); wave(1); clks(2); wr(CMD, 3); clks(8); end
      16: begin fill_rx(2, 1); wr(CTRL, 2); clks(20); wave(1); clks(40); #3; fork send(8'h4B, bt(1), 1); begin #(5 * bt(1)); align; wr(CTRL, 0); end join clks(80); end
      17: begin for (i = 0; i < 5; i = i + 1) wr(TXD, 1); clks(3); wr(RAW, 31); wr(IRQEN, 8); clks(3); wave(1); clks(2); wr(INJ, 8); clks(3); wr(RAW, 8); clks(12); end
      default: ;
    endcase
    wave(0);
  end
endtask
