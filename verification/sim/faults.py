"""Fault check: one plausible RTL fault per test, on a copy of the RTL in a temporary folder (short path, removed at the end). The test must fail at the named check.
  python faults.py            all faults      python faults.py 4 7     faults of tests 4 and 7"""
import concurrent.futures as cf, re, shutil, sys, tempfile
from pathlib import Path
from run import build, run
C, F, G, Y = "m_uart_core.sv", "m_uart_fifo.sv", "csr/m_vlsit_csr_uart.sv", "common_rtl/m_vlsit_sync.sv"
FAULTS = [  # test, file, original text, faulty text, check that must report it, description
 (1, C, "reg_pad_uart_tx <= 1'b1;", "reg_pad_uart_tx <= 1'b0;", r"T001\.C1", "transmit pin resets to 0"),
 (2, C, "assign o_rx_busy  = (reg_fsm_rx_current_state != ENUM_ST_RX_IDLE)", "assign o_rx_busy  = (reg_fsm_rx_current_state == ENUM_ST_RX_IDLE)", r"T002\.C7", "receive busy inverted in uart_sts"),
 (3, C, "16'(i_baud_div - 16'd1)", "16'(i_baud_div)", r"T003\.C2", "one tick every D+1 cycles"),
 (4, F, "i_wr_en & ~o_full & ~i_clear", "i_wr_en & ~i_clear", r"T004\.C1", "write accepted when full"),
 (5, C, "if (w_tick && w_tx_ready) begin\n          w_tx_pop        = 1'b1;", "if (w_tick && !o_tx_empty) begin\n          w_tx_pop        = 1'b1;", r"T005\.C[25]", "waiting byte removed while the transmitter is off"),
 (6, C, "{w_rx_line, reg_rx_shift[7:1]}", "{reg_rx_shift[6:0], w_rx_line}", r"T006\.C1", "receive bit order reversed"),
 (7, C, "LPARA_START_TICK_LAST = 32'd7", "LPARA_START_TICK_LAST = 32'd12", r"T007\.C[13]", "samples taken too late in the bit"),
 (8, C, "w_rx_stop_sample & w_rx_line & o_rx_full", "w_rx_stop_sample & w_rx_line & o_rx_full & ~w_rx_pop", r"T008\.C[16]", "no overrun flag when a read coincides"),
 (9, C, "          if (w_tick && w_rx_line)\n            w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;", "          if (w_tick)\n            w_fsm_rx_nxt_state = ENUM_ST_RX_IDLE;", r"T009\.C[3467]", "receiver does not wait for a high line"),
 (10, C, "(reg_rx_tick_cnt == LPARA_START_TICK_LAST[3:0]) && w_rx_line)", "(reg_rx_tick_cnt == LPARA_START_TICK_LAST[3:0]) && 1'b0)", r"T010\.C[1245]", "start bit not confirmed"),
 (11, C, "LPARA_IDLE_TICKS = 32'd640", "LPARA_IDLE_TICKS = 32'd639", r"T011\.C1", "timeout one tick early"),
 (12, C, "o_tx_level <= i_tx_thr", "o_tx_level < i_tx_thr", r"T012\.C1", "threshold compare off by one"),
 (13, G, "(|i_apb_paddr[1:0])", "1'b0", r"T013\.C1", "misaligned address accepted"),
 (14, C, "(i_irq_inj & ~reg_irq_inj)", "i_irq_inj", r"T014\.C3", "injection by level"),
 (15, C, "w_tx_serial_nxt | i_ctrl_loopback_en", "w_tx_serial_nxt", r"T015\.C2", "transmit pin active in loopback"),
 (16, C, "w_rx_stop_sample = i_ctrl_rx_en & w_tick", "w_rx_stop_sample = w_tick", r"T016\.C6|SVA-027", "stop sample of a disabled receiver counts"),
 (17, Y, "reg_sync_1 <= reg_sync_0;", "reg_sync_1 <= reg_sync_0 & i_async;", r"SB-CYCLE|T017\.C[1-3]", "second stage uses the raw pin"),
 (18, F, "if (w_rd_accept)\n        w_rd_ptr_nxt", "if (w_rd_accept && !w_wr_accept)\n        w_rd_ptr_nxt", r"T018\.C[12]", "read lost when a write coincides"),
]

def one(f):
    t, file, old, new, want, what = f; d = Path(TMP) / f"f{t:02d}"; shutil.copytree("../../rtl", d)
    p = d / file; s = p.read_text(encoding="utf-8").replace("\r\n", "\n")
    if s.count(old) != 1: return t, what, "INVALID", f"text found {s.count(old)} times"
    p.write_text(s.replace(old, new), encoding="utf-8")
    r = run(build(f"build/fault_{t:02d}.vvp", rtl=d), t, 1, ["+META"] if t == 17 else [], f"logs/fault_t{t:03d}.log")
    ids = sorted({m for m in re.findall(r"(?:CHECK|ASSERT) FAIL (\S+)", r[3])}); hit = [i for i in ids if re.search(want, i)]
    return t, what, "FOUND" if hit and not r[2] else "SURVIVED" if r[2] else "OTHER CHECK", " ".join(ids)
if __name__ == "__main__":
    pick = [int(x) for x in sys.argv[1:]]; L = [f for f in FAULTS if not pick or f[0] in pick]
    with tempfile.TemporaryDirectory(prefix="uart_f_") as TMP, cf.ThreadPoolExecutor(10) as ex: res = list(ex.map(one, L))
    out = [f"T{t:03d} {v:11s} {w:52s} {i}" for t, w, v, i in res]; print("\n".join(out)); print("FAULTS:", sum(r[2] == "FOUND" for r in res), "of", len(res), "found at the named check")
    if not pick: Path("logs/fault_summary.rpt").write_text("\n".join(out) + "\n")
