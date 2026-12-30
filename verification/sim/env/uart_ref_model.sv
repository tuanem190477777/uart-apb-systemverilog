// Cycle reference model of the UART, written from VLSIT_UART_HDS.md (sections 9 to 12) and module
// specification M01. It never reads a signal inside the DUT. At every rising clock edge it compares
// the registered DUT outputs with its own values, then computes the values of the next cycle.
`timescale 1ns/1ps
module uart_ref_model (
  input wire        clk, rst_n,
  input wire        psel, penable, pwrite,
  input wire [15:0] paddr,
  input wire [31:0] pwdata,
  input wire [3:0]  pstrb,
  input wire        rx_resolved,      // value that the first synchronizer stage takes at this edge
  input wire        dut_pready, dut_pslverr, dut_tx, dut_int,
  input wire [31:0] dut_prdata
);
  integer cycles, reads, bad;
  // register fields
  reg        tx_en, rx_en, lb, txc, rxc;
  reg [15:0] div;
  reg [4:0]  txthr, rxthr, raw, en, inj, injq;
  reg [7:0]  txd;
  // FIFOs
  reg [7:0]  tq [0:15], rq [0:15];
  integer    th, tl, rh, rl;
  // engines: 0 idle, 1 start, 2 data, 3 stop, 4 wait
  integer    ts, tk, tb, rs, rk, rb, cnt, idle;
  reg [7:0]  tsh, rsh;
  reg        push, ser, pad, s1, s2, irq, rdy, err, rdchk;
  reg [31:0] rdat;
  // temporaries of one step
  reg        run, tick, line, go, tpop, rpop, good, badst, rpush, lost, wen, ren, viol, ntser;
  reg [4:0]  ev, clr;
  reg [7:0]  h;
  integer    ntl, nrl;

  task init;
    begin
      tx_en = 0; rx_en = 0; lb = 0; txc = 0; rxc = 0; div = 27; txthr = 4; rxthr = 8; raw = 0; en = 0; inj = 0;
      injq = 0; txd = 0; th = 0; tl = 0; rh = 0; rl = 0; ts = 0; tk = 0; tb = 0; rs = 0; rk = 0; rb = 0; cnt = 0;
      idle = 0; push = 0; ser = 1; pad = 1; s1 = 1; s2 = 1; irq = 0; rdy = 0; err = 0; rdchk = 0; rdat = 0;
    end
  endtask

  task miss(input [8*8-1:0] what, input [31:0] exp, input [31:0] got);
    begin
      bad = bad + 1;
      if (bad <= 5) $display("CHECK FAIL SB-CYCLE @%0t: %0s expected %h, got %h", $time, what, exp, got);
    end
  endtask

  function [31:0] rdval(input [15:0] a);
    case (a)
      16'h00: rdval = 32'h0001_0000;
      16'h04: rdval = {29'd0, lb, rx_en, tx_en};
      16'h08: rdval = {16'd0, div};
      16'h0C: rdval = {19'd0, txthr, 3'd0, rxthr};
      16'h10: rdval = {30'd0, rxc, txc};
      16'h14: rdval = {10'd0, rl == 16, rl == 0, tl == 16, tl == 0, rs != 0, ts != 0, 3'd0, rl[4:0], 3'd0, tl[4:0]};
      16'h18: rdval = {24'd0, txd};
      16'h1C: rdval = (rl > 0) ? {23'd0, 1'b1, rq[rh]} : 32'd0;
      16'h20: rdval = {27'd0, raw};
      16'h24: rdval = {27'd0, en};
      16'h28: rdval = {27'd0, inj};
      16'h2C: rdval = {27'd0, raw & en};
      default: rdval = 32'd0;
    endcase
  endfunction

  initial begin cycles = 0; reads = 0; bad = 0; init; end
  always @(negedge rst_n) init;

  always @(posedge clk) if (rst_n) begin
    cycles = cycles + 1;
    if (dut_pready !== rdy) miss("pready", rdy, dut_pready);
    if (dut_pslverr !== err) miss("pslverr", err, dut_pslverr);
    if (dut_tx !== pad) miss("tx pin", pad, dut_tx);
    if (dut_int !== irq) miss("int", irq, dut_int);
    if (rdchk && rdy && psel && penable) begin
      reads = reads + 1;
      if (dut_prdata !== rdat) miss("prdata", rdat, dut_prdata);
    end
    // bus
    viol = (pwrite && pstrb != 4'hF) || (paddr[1:0] != 0);
    wen = psel && penable && !rdy && pwrite; ren = psel && penable && !rdy && !pwrite;
    // tick, lines
    run = tx_en || rx_en || ts != 0; tick = run && div != 0 && cnt == 0; line = lb ? ser : s2;
    cnt = (!run || cnt == 0) ? (div == 0 ? 0 : div - 1) : cnt - 1;
    go = tx_en && tl > 0; rpop = ren && paddr == 16'h1C;
    ev = 0; ev[0] = rl >= rxthr; ev[1] = idle == 640; ev[2] = tl <= txthr;
    if (ren) rdat = rdval(paddr);
    irq = |(raw & en);
    // transmitter
    tpop = 0; ntser = ser; h = tq[th];
    if (tick) begin
      if (ts == 0) tpop = go;
      else if (tk != 15) tk = tk + 1;
      else begin
        tk = 0;
        if (ts == 1) begin ts = 2; tb = 0; ntser = tsh[0]; end
        else if (ts == 2) begin
          if (tb == 7) begin ts = 3; ntser = 1; end else begin tb = tb + 1; ntser = tsh[tb]; end
        end else if (go) tpop = 1;
        else ts = 0;
      end
      if (tpop) begin ts = 1; tk = 0; ntser = 0; tsh = h; end
    end
    // receiver
    good = 0; badst = 0;
    if (!rx_en) rs = 0;
    else if (tick) case (rs)
      0: if (!line) begin rs = 1; rk = 0; end
      1: if (rk == 7) begin rs = line ? 0 : 2; rk = 0; rb = 0; end else rk = rk + 1;
      2: if (rk == 15) begin rsh = {line, rsh[7:1]}; rk = 0; if (rb == 7) rs = 3; else rb = rb + 1; end else rk = rk + 1;
      3: if (rk == 15) begin rk = 0; if (line) begin good = 1; rs = 0; end else begin badst = 1; rs = 4; end end else rk = rk + 1;
      default: if (line) rs = 0;
    endcase
    rpush = good && rl < 16; lost = good && rl == 16;
    ev[3] = lost; ev[4] = badst; ev = ev | (inj & ~injq); injq = inj;
    // timeout counter
    if (!rx_en || rl == 0 || rpush || rpop || rxc) idle = 0; else if (tick && idle < 640) idle = idle + 1;
    // FIFOs: acceptance uses the level before the edge
    ntl = tl; nrl = rl;
    if (push && tl < 16) begin tq[(th + tl) % 16] = txd; ntl = ntl + 1; end
    if (tpop) begin th = (th + 1) % 16; ntl = ntl - 1; end
    if (rpush) begin rq[(rh + rl) % 16] = rsh; nrl = nrl + 1; end
    if (rpop && rl > 0) begin rh = (rh + 1) % 16; nrl = nrl - 1; end
    tl = txc ? 0 : ntl; rl = rxc ? 0 : nrl;
    push = wen && paddr == 16'h18;
    ser = ntser; pad = ntser | lb; s2 = s1; s1 = rx_resolved;
    // registers
    clr = (wen && paddr == 16'h20) ? pwdata[4:0] : 5'd0;
    raw = (raw & ~clr) | ev; txc = 0; rxc = 0;
    if (wen) case (paddr)
      16'h04: {lb, rx_en, tx_en} = pwdata[2:0];
      16'h08: div = pwdata[15:0];
      16'h0C: begin txthr = pwdata[12:8]; rxthr = pwdata[4:0]; end
      16'h10: {rxc, txc} = pwdata[1:0];
      16'h18: txd = pwdata[7:0];
      16'h24: en = pwdata[4:0];
      16'h28: inj = pwdata[4:0];
      default: ;
    endcase
    // response
    rdchk = ren;
    if (psel && !penable) begin err = viol; rdy = viol; end
    else rdy = wen || ren;
  end
endmodule
