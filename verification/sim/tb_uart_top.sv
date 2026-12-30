// Testbench top of m_uart_top. Run one test: vvp tb.vvp +TEST=<1..18 | 101..117> +SEED=<n> [+META] [+WAVE=<file.vcd>]
// Every expected value comes from VLSIT_UART_HDS.md. See README.md for the flow and the limits.
`timescale 1ns/1ps
module tb_uart_top;
  reg clk = 0, rst_n = 1, psel = 0, penable = 0, pwrite = 0, pin_rx = 1; reg [15:0] paddr = 0; reg [31:0] pwdata = 0; reg [3:0] pstrb = 0; reg [2:0] pprot = 0;
  wire pready, pslverr, pin_tx, irq; wire [31:0] prdata;
  integer test_id = 0, seed0 = 1; reg [63:0] limit_ns; reg meta = 0; reg [30:1] need_sva = 0; reg [26:1] need_apb = 26'h0FFFFFF & ~(26'd1 << 16) & ~(26'd1 << 17) & ~(26'd1 << 18) & ~(26'd1 << 23);
  always #10 clk = ~clk;
  realtime edge_t = 0; always @(posedge clk) edge_t = $realtime;
  m_uart_top dut (.i_clk_apb(clk), .i_rst_n_apb(rst_n), .i_apb_psel(psel), .i_apb_penable(penable), .i_apb_pwrite(pwrite), .i_apb_paddr(paddr),
    .i_apb_pwdata(pwdata), .i_apb_pstrb(pstrb), .i_apb_pprot(pprot), .o_apb_pready(pready), .o_apb_prdata(prdata), .o_apb_pslverr(pslverr),
    .i_pad_uart_rx(pin_rx), .o_pad_uart_tx(pin_tx), .o_int_uart(irq));

  // Metastability model on the testbench side (the synchronizer wrapper has none, OI-011): when the pin changed in
  // the last cycle, the first stage randomly keeps the old value for one more cycle, never for two cycles in a row.
  reg pin_last = 1, late = 0, was_late = 0; integer mseed = 1, late_n = 0; wire rx_resolved = late ? pin_last : pin_rx;
  always @(negedge clk) begin late = 0; end
  always @(posedge clk) pin_last <= rx_resolved;
  always @(clk) if (!clk) #9 begin late = meta && rst_n && !was_late && (pin_rx !== pin_last) && $random(mseed) & 1; was_late = late; if (late) late_n = late_n + 1; end
  always @(posedge clk) if (late) begin #0.1 force dut.u_uart_core.u_vlsit_sync.reg_sync_0 = pin_last; #0.1 release dut.u_uart_core.u_vlsit_sync.reg_sync_0; end

  uart_ref_model u_ref (.clk(clk), .rst_n(rst_n), .psel(psel), .penable(penable), .pwrite(pwrite), .paddr(paddr), .pwdata(pwdata), .pstrb(pstrb),
    .rx_resolved(rx_resolved), .dut_pready(pready), .dut_pslverr(pslverr), .dut_tx(pin_tx), .dut_int(irq), .dut_prdata(prdata));
  apb_checker u_apb (.clk(clk), .rst_n(rst_n), .psel(psel), .penable(penable), .pwrite(pwrite), .pready(pready), .pslverr(pslverr), .paddr(paddr),
    .pwdata(pwdata), .prdata(prdata), .pstrb(pstrb), .pprot(pprot));
`define C dut.u_uart_core
  wire [3:0] w_tt = `C.u_uart_fifo_0.reg_wr_ptr - 5'd1, w_rt = `C.u_uart_fifo_1.reg_wr_ptr - 5'd1;
  wire [7:0] w_ttail = `C.u_uart_fifo_0.reg_mem[w_tt], w_rtail = `C.u_uart_fifo_1.reg_mem[w_rt];
  uart_checker u_chk (.clk(clk), .rst_n(rst_n), .psel(psel), .penable(penable), .pwrite(pwrite), .paddr(paddr), .pwdata(pwdata), .pstrb(pstrb),
    .pready(pready), .pslverr(pslverr), .prdata(prdata), .pin_tx(pin_tx), .irq(irq),
    .txen(`C.i_ctrl_tx_en), .rxen(`C.i_ctrl_rx_en), .lb(`C.i_ctrl_loopback_en), .div(`C.i_baud_div), .txthr(`C.i_tx_thr), .rxthr(`C.i_rx_thr),
    .raw(`C.i_irq_raw), .en(`C.i_irq_en), .inj(`C.i_irq_inj), .ev(`C.o_irq_event), .txc(`C.i_tx_clear), .rxc(`C.i_rx_clear),
    .wen(`C.i_reg_wr_en), .ren(`C.i_reg_rd_en), .waddr(`C.i_reg_wr_addr), .raddr(`C.i_reg_rd_addr), .txd(`C.i_tx_data),
    .tpush(`C.reg_tx_push), .tpop(`C.w_tx_pop), .rpush(`C.w_rx_push), .rpop(`C.w_rx_pop), .lost(`C.w_rx_lost), .frm(`C.w_rx_frmerr),
    .tick(`C.w_tick), .ser(`C.reg_tx_serial), .line(`C.w_rx_line), .tbusy(`C.o_tx_busy), .rbusy(`C.o_rx_busy),
    .ts(`C.reg_fsm_tx_current_state), .rs(`C.reg_fsm_rx_current_state), .tk(`C.reg_tx_tick_cnt), .rk(`C.reg_rx_tick_cnt), .idle(`C.reg_rx_idle_cnt),
    .tl(`C.o_tx_level), .rl(`C.o_rx_level), .twp(`C.u_uart_fifo_0.reg_wr_ptr), .trp(`C.u_uart_fifo_0.reg_rd_ptr),
    .rwp(`C.u_uart_fifo_1.reg_wr_ptr), .rrp(`C.u_uart_fifo_1.reg_rd_ptr), .ttail(w_ttail), .rtail(w_rtail),
    .thead(`C.u_uart_fifo_0.o_rd_data), .rhead(`C.u_uart_fifo_1.o_rd_data));

  `include "env/tb_tasks.svh"
  `include "tests/all_tests.svh"

  // Mark the assertions that the running test must exercise.
  task need(input integer n); need_sva[n] = 1; endtask
  task needa(input integer n); need_apb[n] = 1; endtask

  task finish_test;
    integer i, f, z, ch; 
    begin
      f = 0; z = 0; ch = 0;
      for (i = 1; i <= n_chk; i = i + 1) begin
        ch = ch + c_bad[i]; if (c_hit[i] == 0) begin ch = ch + 1; $display("CHECK FAIL T%03d.C%0d never evaluated", test_id, i); end
        $display("CHECK T%03d.C%0d hits %0d fails %0d", test_id, i, c_hit[i], c_bad[i]);
      end
      for (i = 1; i <= 26; i = i + 1) begin
        f = f + u_apb.bad[i]; if (need_apb[i] && u_apb.hit[i] == 0) begin z = z + 1; $display("NOT EXERCISED A-APB-%0d", i); end
        $display("ASSERT A-APB-%0d hits %0d fails %0d %0s | %0s", i, u_apb.hit[i], u_apb.bad[i], need_apb[i] ? "required" : "optional", u_apb.nm[i]);
      end
      for (i = 1; i <= 30; i = i + 1) begin
        f = f + u_chk.bad[i]; if (need_sva[i] && u_chk.hit[i] == 0) begin z = z + 1; $display("NOT EXERCISED SVA-%03d", i); end
        $display("ASSERT SVA-%03d hits %0d fails %0d %0s", i, u_chk.hit[i], u_chk.bad[i], need_sva[i] ? "required" : "optional");
      end
      $display("COVER %b %b %b %b %b %b %b %b %b %b %b %b %b %b %b", u_chk.c1t, u_chk.c1r, u_chk.c2t, u_chk.c2r, u_chk.c3ts, u_chk.c3rs, u_chk.c3tt, u_chk.c3rt,
        u_chk.c4s, u_chk.c4m, u_chk.c4c, u_chk.c4i, u_chk.c5, u_chk.c6, u_chk.col);
      $display("SCOREBOARD cycles %0d reads %0d mismatches %0d | frames decoded %0d bad shape %0d | late edges %0d", u_ref.cycles, u_ref.reads, u_ref.bad, shape_ok, shape_bad, late_n);
      $display("assertion failures: %0d, assertions never exercised: %0d", f, z);
      if (f + z + ch + tb_err + u_ref.bad + shape_bad == 0 && n_chk >= (test_id < 100 ? 5 : 0)) begin $display("RESULT: PASS T%03d seed %0d", test_id, seed0); $finish(0); end
      else begin $display("RESULT: FAIL T%03d seed %0d", test_id, seed0); $fatal(0, "test failed"); end
      #1;
    end
  endtask


  initial begin
    if (!$value$plusargs("TEST=%d", test_id)) test_id = 1;
    if (!$value$plusargs("SEED=%d", seed0)) seed0 = 1;
    if (!$value$plusargs("LIMIT=%d", limit_ns)) limit_ns = 64'd60_000_000;
    meta = $test$plusargs("META"); seed = seed0 * 7919 + test_id; mseed = seed0 * 104729 + test_id; seed = seed ^ $random(seed); 
`ifdef VLSIT_SYNTHESIS
    meta = 0; $display("SIM-BRANCH: synthesis");
`else
    if (meta) $display("SIM-BRANCH: metastable seed=%0d", seed0); else $display("SIM-BRANCH: rtl without random delay");
`endif
    #1 rst_n = 0; clks(3); #3 rst_n = 1; clks(2);
    run_test(test_id);
    finish_test;
  end
  initial begin #2; #(limit_ns) die("time limit"); end
endmodule
