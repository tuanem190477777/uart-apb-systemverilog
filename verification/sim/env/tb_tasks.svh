// Shared stimulus, monitor and check tasks. A test uses only these tasks; it never drives a pin directly.
localparam [15:0] VERSION = 16'h00, CTRL = 16'h04, BAUD = 16'h08, THR = 16'h0C, CMD = 16'h10, STS = 16'h14, TXD = 16'h18, RXD = 16'h1C,
                  RAW = 16'h20, IRQEN = 16'h24, INJ = 16'h28, IRQSTS = 16'h2C;
localparam [31:0] TXON = 1, RXON = 2, LOOP = 4;
// Shared state of the transmit monitor and the line driver
reg [7:0] exp_q [0:1023], txm_b [0:1023]; integer exp_n = 0, txm_n = 0, mon_div = 0, pad_edges = 0; time txm_t [0:1023]; reg mon_en = 1; integer shape_bad = 0, shape_ok = 0;
integer rx_edges = 0;
integer c_hit [0:15], c_bad [0:15], n_chk = 0, tb_err = 0, seed = 1, k_i;
initial for (k_i = 0; k_i < 16; k_i = k_i + 1) begin c_hit[k_i] = 0; c_bad[k_i] = 0; end

// Check point n of the running test.
task chk(input integer n, input cond, input [8*64-1:0] what);
  begin
    c_hit[n] = c_hit[n] + 1;
    if (cond !== 1'b1) begin
      c_bad[n] = c_bad[n] + 1;
      if (c_bad[n] <= 5) $display("CHECK FAIL T%03d.C%0d @%0t: %0s", test_id, n, $time, what);
    end
  end
endtask
task die(input [8*64-1:0] what);  // bounded wait expired
  begin $display("CHECK FAIL T%03d.TIMEOUT @%0t: %0s", test_id, $time, what); tb_err = tb_err + 1; finish_test; end
endtask
function integer rnd(input integer lo, input integer hi); rnd = lo + ($unsigned($random(seed)) % (hi - lo + 1)); endfunction
task clks(input integer n); repeat (n) @(posedge clk); endtask

// ---- bus driver: one transfer; the caller is aligned to a rising clock edge. Two calls in a row are back to back.
reg [31:0] rdata; reg rerr; integer rcyc;
task xfer(input w, input [15:0] a, input [31:0] d, input [3:0] s, input [2:0] p);
  begin
    psel <= 1; penable <= 0; pwrite <= w; paddr <= a; pwdata <= d; pstrb <= s; pprot <= p; rcyc = 1;
    @(posedge clk); penable <= 1; rcyc = 2; @(posedge clk);
    while (!pready) begin rcyc = rcyc + 1; if (rcyc > 10) die("no PREADY"); @(posedge clk); end
    rdata = prdata; rerr = pslverr; psel <= 0; penable <= 0;
  end
endtask
task wr(input [15:0] a, input [31:0] d); xfer(1, a, d, 4'hF, 0); endtask
task rd(input [15:0] a); xfer(0, a, 0, 0, 0); endtask

// ---- set-up: engines off, FIFOs and flags cleared, then the given settings
task init(input [31:0] div, input [31:0] ctrl, input [4:0] txthr, input [4:0] rxthr, input [4:0] en);
  begin
    wr(CTRL, 0); wr(BAUD, div); wr(THR, {txthr, 3'd0, rxthr}); wr(IRQEN, en); wr(INJ, 0); wr(CMD, 3); clks(170 * (div < 4 ? div : 0) + 2); wr(CMD, 3); clks(2);
    wr(RAW, 31); mon_div = div; wr(CTRL, ctrl); txm_n = 0; exp_n = 0; rx_edges = 0;
  end
endtask
task fast_reset; begin rst_n = 0; clks(2); #3 rst_n = 1; clks(2); txm_n = 0; exp_n = 0; end endtask

// ---- transmit side: expected bytes and pin monitor. The monitor measures each bit cell in clock cycles.
task put(input [7:0] b); begin exp_q[exp_n] = b; exp_n = exp_n + 1; wr(TXD, b); end endtask
always @(pin_tx) if (rst_n) pad_edges = pad_edges + 1;
always begin : tx_monitor
  integer c, n, m; reg [9:0] v; reg same;
  @(negedge pin_tx);
  if (rst_n && mon_en) begin : one
    m = mon_div; v = 0; same = 1; txm_t[txm_n] = $time;
    if (m > 0) begin
      for (c = 0; c < 10; c = c + 1) for (n = 0; n < 16 * m; n = n + 1) begin
        @(posedge clk); if (!rst_n) disable one;
        if (n == 0) v[c] = pin_tx; else if (pin_tx !== v[c]) same = 0;
      end
      if (same && !v[0] && v[9]) shape_ok = shape_ok + 1;
      else begin shape_bad = shape_bad + 1; if (shape_bad < 4) $display("MONITOR: bad frame shape %b at %0t", v, $time); end
      txm_b[txm_n] = v[8:1]; txm_n = txm_n + 1;
    end
  end
end
task tx_done(input integer frames);  // wait until the transmitter is idle and empty
  integer lim;
  begin
    lim = 0; rd(STS);
    while (rdata[16] || !rdata[18]) begin lim = lim + 1; if (lim > 60 * frames * (mon_div + 1) + 200) die("transmitter does not end"); rd(STS); end
    clks(4);
  end
endtask
function integer tx_match(input integer from, input integer n);  // 1 when monitor bytes equal expected bytes
  integer i; begin tx_match = 1; for (i = from; i < n; i = i + 1) if (txm_b[i] !== exp_q[i]) tx_match = 0; end
endfunction

// ---- receive line driver: real bit time, edges never on a clock edge
task line(input v, input real ns);
  begin if ($realtime == edge_t) #1; if (pin_rx !== v) rx_edges = rx_edges + 1; pin_rx = v; #(ns); end
endtask
task send(input [7:0] b, input real bit_ns, input stop);
  integer i; begin line(0, bit_ns); for (i = 0; i < 8; i = i + 1) line(b[i], bit_ns); line(stop, bit_ns); pin_rx = 1; end
endtask
function real bt(input integer div); bt = 16.0 * div * 20.0; endfunction
task align; begin @(posedge clk); end endtask

// ---- receive side: read bytes into rx_b until the FIFO is empty
reg [7:0] rx_b [0:4095]; integer rx_n = 0;
task drain; begin rd(RXD); while (rdata[8]) begin rx_b[rx_n] = rdata[7:0]; rx_n = rx_n + 1; rd(RXD); end end endtask

// ---- wave window: only the signals of the DUT boundary, the core and the FIFOs
reg [8*200-1:0] wave_file; reg wave_open = 0, wave_want;
initial wave_want = $value$plusargs("WAVE=%s", wave_file);
task wave(input on);
  if (wave_want) begin
    if (on && !wave_open) begin $dumpfile(wave_file); $dumpvars(1, dut, dut.u_uart_core, dut.u_uart_core.u_uart_fifo_0, dut.u_uart_core.u_uart_fifo_1); wave_open = 1; end
    else if (wave_open) begin if (on) $dumpon; else $dumpoff; end
  end
endtask
