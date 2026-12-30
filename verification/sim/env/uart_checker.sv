// Assertions SVA-001 to SVA-030 and coverage COV-001 to COV-006 of VLSIT_UART_HDS.md section 15.3, written as
// clocked checks because the simulator has no concurrent assertions. This is a white-box checker: it reads the
// signals that the module specifications M01 and M02 name. p_x is the value of x at the previous clock edge.
// Evaluate the consequent only when the antecedent is true (faster).
`define A(n, ante, cons) if (ante) a(n, 1'b1, cons)
`timescale 1ns/1ps
module uart_checker (
  input wire clk, rst_n,
  input wire psel, penable, pwrite, input wire [15:0] paddr, input wire [31:0] pwdata, input wire [3:0] pstrb,
  input wire pready, pslverr, input wire [31:0] prdata, input wire pin_tx, irq,
  input wire txen, rxen, lb, input wire [15:0] div, input wire [4:0] txthr, rxthr, raw, en, inj, ev,
  input wire txc, rxc, wen, ren, input wire [15:0] waddr, raddr, input wire [7:0] txd,
  input wire tpush, tpop, rpush, rpop, lost, frm, tick, ser, line, tbusy, rbusy,
  input wire [1:0] ts, input wire [2:0] rs, input wire [3:0] tk, rk, input wire [9:0] idle,
  input wire [4:0] tl, rl, twp, trp, rwp, rrp, input wire [7:0] ttail, rtail, thead, rhead
);
  localparam N = 30;
  integer hit [1:N], bad [1:N], i;
  reg ok, ok2;
  reg p_psel, p_pen, p_wr, p_txen, p_rxen, p_lb, p_txc, p_rxc, p_wen, p2_wtx, p_ren, p_tpush, p_tpop, p_rpush, p_rpop, p_lost, p_frm, p_tick, p_line, p_viol;
  reg [15:0] p_div, p_waddr, p_raddr; reg [4:0] p_raw, p_en, p_inj, p2_inj, p_ev, p_tl, p_rl, p_twp, p_trp, p_rwp, p_rrp, p_clr;
  reg [7:0] p_txd, p_thead, p_rhead; reg [1:0] p_ts; reg [2:0] p_rs; reg [3:0] p_tk, p_rk; reg [9:0] p_idle; reg [31:0] p_cfg, p_cfg2;
  // SVA-003: expected pin wave of a frame. SVA-006: own sampler. SVA-008: own blocking flag.
  reg f_on; reg [9:0] f_bits; integer f_n, f_d; reg s_on; integer s_n; reg [7:0] s_byte; reg blk;
  // coverage
  reg [16:0] c1t, c1r; reg [2:0] c2t, c2r; reg [3:0] c3ts; reg [4:0] c3rs; reg [15:0] c3tt; reg [24:0] c3rt; reg [4:0] c4s, c4m, c4c, c4i, c5; reg [6:0] c6; reg [11:0] col;
  wire viol = (pwrite & (pstrb != 4'hF)) | (paddr[1:0] != 0);
  wire stp = (rs == 3) & (rk == 15) & tick & rxen, good = stp & line;
  reg p_good;
  wire [31:0] cfg = {div, txthr, rxthr, txen, rxen, lb, 3'd0}, cfg2 = {txd, en, inj, 14'd0};
  initial begin
    for (i = 1; i <= N; i = i + 1) begin hit[i] = 0; bad[i] = 0; end
    ok = 0; ok2 = 0; f_on = 0; s_on = 0; blk = 0;
    c1t = 0; c1r = 0; c2t = 0; c2r = 0; c3ts = 0; c3rs = 0; c3tt = 0; c3rt = 0; c4s = 0; c4m = 0; c4c = 0; c4i = 0; c5 = 0; c6 = 0; col = 0;
  end
  task a(input integer n, input ante, input cons);
    if (ante === 1'b1) begin
      hit[n] = hit[n] + 1;
      if (cons !== 1'b1) begin bad[n] = bad[n] + 1; if (bad[n] <= 3) $display("ASSERT FAIL SVA-%03d @%0t", n, $time); end
    end
  endtask
  function integer cls(input [4:0] l); cls = (l == 0) ? 0 : (l == 16) ? 2 : 1; endfunction
  task rstchk;
    `A(19, 1'b1, pin_tx === 1 && irq === 0 && pready === 0 && pslverr === 0 && prdata === 0 && tl === 0 && rl === 0 && ts === 0 && rs === 0
      && raw === 0 && en === 0 && inj === 0 && cfg === {16'd27, 5'd4, 5'd8, 6'd0} && idle === 0 && ser === 1 && txc === 0 && rxc === 0);
  endtask
  always @(negedge rst_n) begin #0.2; if (!rst_n) rstchk; end
  always @(posedge clk) begin
    if (!rst_n) begin rstchk; ok = 0; ok2 = 0; f_on = 0; s_on = 0; blk = 0; end
    else begin
      // same-cycle rules
      `A(5, tick & !txen, !tpop); `A(12, idle == 640, ev[1]); `A(15, lb, line == ser);
      `A(17, !rxen, !(rpush | lost | frm)); `A(27, (rs == 3) & (rk == 15) & tick & !rxen, !(rpush | lost | frm));
      if (ok) begin
        `A(1, ok2 & p2_wtx & (p_tl < 16) & !p_tpop & !p_txc, p_tpush && tl == p_tl + 5'd1 && ttail == p_txd);
        `A(2, p_tpush & (p_tl == 16) & !p_tpop & !p_txc, tl == 16 && twp == p_twp && thead == p_thead && !pslverr);
        `A(4, p_tick & (p_ts == 3) & (p_tk == 15) & p_txen & (p_tl != 0), ser == 0 && ts == 1);
        `A(5, p_tick & !p_txen & (p_ts != 0) & !((p_ts == 3) & (p_tk == 15)), ts != 0);
        `A(6, p_good & (p_rl < 16) & !p_rpop & !p_rxc, rl == p_rl + 5'd1 && rtail == s_byte);
        `A(7, p_good & (p_rl == 16) & !p_rpop & !p_rxc, raw[3] && rwp == p_rwp && rl == 16 && rhead == p_rhead);
        `A(8, p_frm, raw[4] && !p_rpush && rs != 1); `A(8, blk & !(p_tick & p_line) & p_rxen, rs == 4);
        `A(9, p_tick & (p_rs == 1) & (p_rk == 7) & p_line & p_rxen, rs == 0 && !p_rpush && !p_frm && !p_lost);
        `A(10, p_ren & (p_raddr == 16'h1C) & (p_rl != 0), prdata == {23'd0, 1'b1, p_rhead} && (p_rxc || rrp == p_rrp + 5'd1));
        `A(11, p_ren & (p_raddr == 16'h1C) & (p_rl == 0), prdata == 0 && (p_rxc || rrp == p_rrp));
        `A(12, (p_idle == 640) & !p_rpush & !p_rpop & !p_rxc & p_rxen, idle == 640);
        `A(13, p_ev != 0, (raw & p_ev) == p_ev); `A(13, 1'b1, irq == |(p_raw & p_en));
        `A(14, p_psel & !p_pen & p_viol, pready && pslverr && !wen && !ren && cfg == p_cfg && cfg2 == p_cfg2 && !tpush);
        `A(15, p_lb, pin_tx == 1);
        `A(16, p_txc, tl == 0 && !txc); `A(16, p_rxc, rl == 0 && !rxc);
        `A(17, !p_rxen, rs == 0);
        `A(18, |(p_inj & ~p2_inj) & ok2, (raw & p_inj & ~p2_inj) == (p_inj & ~p2_inj));
        `A(20, p_rpush & p_rpop & (p_rl > 0) & (p_rl < 16) & !p_rxc, rl == p_rl && rwp == p_rwp + 5'd1 && rrp == p_rrp + 5'd1);
        `A(21, p_good & p_rpop & (p_rl == 16) & !p_rxc, rl == 15 && rwp == p_rwp && raw[3]);
        `A(22, p_rpush & p_rpop & (p_rl == 0) & !p_rxc, rl == 1 && prdata == 0);
        `A(23, p_good & p_rxc, rl == 0);
        `A(24, p_tpush & p_tpop & (p_tl > 0) & (p_tl < 16) & !p_txc, tl == p_tl && twp == p_twp + 5'd1 && trp == p_trp + 5'd1);
        `A(25, p_tpop & p_txc, tl == 0 && ts == 1);
        `A(26, |(p_ev & p_clr), (raw & p_ev & p_clr) == (p_ev & p_clr));
        `A(27, (p_rs == 3) & (p_rk == 15) & p_tick & !p_rxen, rs == 0);
        `A(28, p_tick & !p_txen & (p_ts == 0) & (p_tl != 0), ts == 0 && !p_tpop);
        `A(29, p_tick & (p_rl != 0) & (p_rpush | p_rpop), idle == 0);
        `A(30, p_tpush & p_tpop & (p_tl == 16) & !p_txc, tl == 15 && twp == p_twp);
        // SVA-003: pin shows start, data, stop; each cell 16 x D cycles
        if (f_on) begin
          if (div != f_d || lb) f_on = 0;
          else begin
            if (pin_tx !== f_bits[f_n / (16 * f_d)]) begin `A(3, 1'b1, 1'b0); f_on = 0; end
            f_n = f_n + 1; if (f_n == 160 * f_d) begin `A(3, 1'b1, 1'b1); f_on = 0; end
          end
        end
        // coverage of transitions and coincidences
        if (p_ts != ts) c3tt[{p_ts, ts}] = 1; if (p_rs != rs && p_rs < 5 && rs < 5) c3rt[p_rs * 5 + rs] = 1;
      end
      if (tpop) begin
        if (f_on && f_n != 160 * f_d) `A(3, 1'b1, 1'b0);
        f_on = !lb; f_n = 0; f_d = div; f_bits = {1'b1, thead, 1'b0};
      end
      // own receive sampler: 8 ticks after detection, then each 16 ticks
      if (!rxen) begin s_on = 0; blk = 0; end
      else if (tick) begin
        if (s_on) begin
          s_n = s_n + 1;
          if (s_n == 8 && line) s_on = 0;
          for (i = 0; i < 8; i = i + 1) if (s_n == 24 + 16 * i) s_byte[i] = line;
          if (s_n == 152) begin s_on = 0; blk = !line; end
        end else if (blk) blk = !line;
        else if (!line) begin s_on = 1; s_n = 0; end
      end
      // coverage
      if (tl <= 16) c1t[tl] = 1; if (rl <= 16) c1r[rl] = 1;
      if (tpush & tpop) c2t[cls(tl)] = 1; if (good & rpop) c2r[cls(rl)] = 1;
      c3ts[ts] = 1; if (rs < 5) c3rs[rs] = 1;
      c4s = c4s | raw; c4m = c4m | (raw & ~en); if (ok) c4c = c4c | (p_raw & ~raw); if (ok) c4i = c4i | (p_inj & ~p2_inj);
      if (wen && waddr == 16'h20) c5 = c5 | (ev & pwdata[4:0]);
      if (tick | (div == 0)) case (div) 0: c6[0] = 1; 1: c6[1] = 1; 27: c6[2] = 1; 54: c6[3] = 1; 81: c6[4] = 1; 163: c6[5] = 1; 326: c6[6] = 1; default: ; endcase
      if (rpush & rpop & (rl > 0)) col[0] = 1; if (good & rpop & (rl == 16)) col[1] = 1; if (rpush & rpop & (rl == 0)) col[2] = 1; if (good & rxc) col[3] = 1;
      if (tpush & tpop & (tl > 0) & (tl < 16)) col[4] = 1; if (tpop & txc) col[5] = 1; if (wen && waddr == 16'h20 && |(ev & pwdata[4:0])) col[6] = 1;
      if ((rs == 3) & (rk == 15) & tick & !rxen) col[7] = 1; if (tick & !txen & (ts == 0) & (tl != 0)) col[8] = 1;
      if (tick & (idle == 639) & (rpush | rpop)) col[9] = 1; if (tpush & tpop & (tl == 16)) col[11] = 1;
      ok2 = ok; ok = 1;
    end
    p_psel = psel; p_pen = penable; p_wr = pwrite; p_viol = viol; p_txen = txen; p_rxen = rxen; p_lb = lb; p_txc = txc; p_rxc = rxc;
    p2_wtx = p_wen & (p_waddr == 16'h18); p_wen = wen; p_waddr = waddr; p_ren = ren; p_raddr = raddr; p_clr = (wen && waddr == 16'h20) ? pwdata[4:0] : 5'd0;
    p_tpush = tpush; p_tpop = tpop; p_rpush = rpush; p_rpop = rpop; p_lost = lost; p_frm = frm; p_good = good; p_tick = tick; p_line = line;
    p_div = div; p_raw = raw; p_en = en; p2_inj = p_inj; p_inj = inj; p_ev = ev; p_tl = tl; p_rl = rl; p_twp = twp; p_trp = trp; p_rwp = rwp; p_rrp = rrp;
    p_txd = txd; p_thead = thead; p_rhead = rhead; p_ts = ts; p_rs = rs; p_tk = tk; p_rk = rk; p_idle = idle; p_cfg = cfg; p_cfg2 = cfg2;
  end
endmodule
`undef A
