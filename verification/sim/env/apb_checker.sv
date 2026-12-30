// Bus assertions. The rules are those of VLSIT_UART_HDS.md sections 6.2, 6.3 and 11.4 (REQ-IF-001, REQ-ERR-004).
// They are NOT yet compared with Arm IHI 0024 (open item OI-001). Rules marked (req) bind the requester.
// Evaluate the consequent only when the antecedent is true (faster).
`define A(n, ante, cons) if (ante) a(n, 1'b1, cons)
`timescale 1ns/1ps
module apb_checker (
  input wire clk, rst_n, psel, penable, pwrite, pready, pslverr,
  input wire [15:0] paddr, input wire [31:0] pwdata, prdata, input wire [3:0] pstrb, input wire [2:0] pprot
);
  localparam N = 26;
  integer hit [1:N], bad [1:N], i;
  reg [8*56-1:0] nm [1:N];
  reg ok, p_psel, p_pen, p_wr, p_rdy, p_err, p_viol; reg [15:0] p_addr; reg [31:0] p_wd; reg [3:0] p_stb; reg [2:0] p_prot;
  integer len;
  wire setup = psel & ~penable, acc = psel & penable, done = acc & pready;
  wire part = pwrite & (pstrb != 4'hF), mis = paddr[1:0] != 0, viol = part | mis;
  wire p_setup = p_psel & ~p_pen, p_stall = p_psel & p_pen & ~p_rdy, busy = p_setup | p_stall;
  initial begin
    for (i = 1; i <= N; i = i + 1) begin hit[i] = 0; bad[i] = 0; end
    nm[1]="(req) PENABLE only with PSEL (6.3)"; nm[2]="(req) SETUP lasts one cycle (6.3)"; nm[3]="(req) ACCESS starts after SETUP (6.3)";
    nm[4]="(req) PADDR stable in a transfer (6.2)"; nm[5]="(req) PWRITE stable in a transfer (6.2)"; nm[6]="(req) PWDATA stable in a write (6.2)";
    nm[7]="(req) PSTRB stable in a transfer (6.2)"; nm[8]="(req) PPROT stable in a transfer (6.2)"; nm[9]="(req) PSEL held until PREADY (6.3)";
    nm[10]="(req) PENABLE held until PREADY (6.3)"; nm[11]="(req) PENABLE low after PREADY (6.3)"; nm[12]="PREADY only in ACCESS (6.2)";
    nm[13]="PREADY lasts one cycle (6.2)"; nm[14]="legal access: wait in 1st ACCESS (11.4)"; nm[15]="legal access: PREADY in 2nd ACCESS (11.4)";
    nm[16]="legal access takes 3 cycles (6.3)"; nm[17]="rejected access: PREADY in 1st ACCESS (11.4)"; nm[18]="partial strobe gives PSLVERR (11.4)";
    nm[19]="misaligned address gives PSLVERR (11.4)"; nm[20]="legal access gives no PSLVERR (11.4)"; nm[21]="PSLVERR kept until next SETUP (6.2)";
    nm[22]="PREADY and PSLVERR never X (15.3)"; nm[23]="PRDATA not X at read completion (15.3)"; nm[24]="free address reads 0, no error (11.4)";
    nm[25]="PPROT[1]=1 access accepted (11.4)"; nm[26]="PREADY 0 without PSEL (6.2)";
    ok = 0; len = 0;
  end
  task a(input integer n, input ante, input cons);
    if (ante === 1'b1) begin
      hit[n] = hit[n] + 1;
      if (cons !== 1'b1) begin bad[n] = bad[n] + 1; if (bad[n] <= 3) $display("ASSERT FAIL A-APB-%0d @%0t: %0s", n, $time, nm[n]); end
    end
  endtask
  always @(negedge rst_n) begin ok = 0; len = 0; end
  always @(posedge clk) begin
    if (rst_n) begin
      len = psel ? (setup ? 1 : len + 1) : 0;
      `A(12, pready, acc); `A(22, 1'b1, (^{pready, pslverr}) !== 1'bx); `A(26, !psel, !pready);
      `A(1, penable, psel); `A(23, done & !pwrite & !pslverr, (^prdata) !== 1'bx);
      `A(16, done & !viol, len == 3); `A(20, done & !viol, !pslverr); `A(18, done & part, pslverr); `A(19, done & mis, pslverr);
      `A(24, done & !pwrite & !mis & (paddr > 16'h2C), prdata == 0 && !pslverr);
      `A(25, done & !viol & pprot[1], !pslverr);
      if (ok) begin
        `A(2, p_setup, penable); `A(3, acc & !p_stall, p_setup); `A(4, busy, paddr == p_addr); `A(5, busy, pwrite == p_wr);
        `A(6, busy & p_wr, pwdata == p_wd); `A(7, busy, pstrb == p_stb); `A(8, busy, pprot == p_prot);
        `A(9, busy, psel); `A(10, p_stall, penable); `A(11, p_psel & p_pen & p_rdy, !penable); `A(13, p_rdy, !pready);
        `A(14, p_setup & !p_viol, !pready); `A(15, p_stall, pready); `A(17, p_setup & p_viol, pready);
        `A(21, !p_setup, pslverr == p_err);
      end
      ok = 1;
    end
    p_psel = psel; p_pen = penable; p_wr = pwrite; p_rdy = pready; p_err = pslverr; p_viol = viol; p_addr = paddr; p_wd = pwdata; p_stb = pstrb; p_prot = pprot;
  end
endmodule
`undef A
