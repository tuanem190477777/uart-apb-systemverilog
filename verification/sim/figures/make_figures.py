"""Draw the two figures of dv_spec.md: figures/dv_env.drawio, dv_structure.drawio (editable) and the .svg exports, from one set of coordinates."""
from html import escape
from pathlib import Path
HERE = Path(__file__).resolve().parent
STY = {"act": ("#dbeafe", "#1d4ed8", 0), "pas": ("#dcfce7", "#15803d", 0), "white": ("#fef3c7", "#b45309", 1), "dut": ("#ffffff", "#111827", 0), "ctl": ("#f3f4f6", "#4b5563", 0), "inj": ("#fee2e2", "#b91c1c", 1), "tool": ("#ede9fe", "#6d28d9", 0)}

class Fig:
    def __init__(s, w, h): s.w, s.h, s.b, s.l, s.t = w, h, [], [], []
    def box(s, k, x, y, w, h, *txt): s.b.append((k, x, y, w, h, txt))
    def line(s, pts, txt="", at=None, col="#111827", dash=0, arrow=1, anchor="start"): s.l.append((pts, col, dash, arrow)); txt and s.t.append((*at, txt, col, anchor))
    def text(s, x, y, txt, col="#111827"): s.t.append((x, y, txt, col, "start"))
    def save(s, name):
        o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {s.w} {s.h}" width="{s.w}" height="{s.h}" font-family="Arial, sans-serif" font-size="13">', '<defs>' + "".join(f'<marker id="a{c[1:]}" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="8" markerHeight="8" orient="auto"><path d="M0 0L10 5L0 10z" fill="{c}"/></marker>' for c in {l[1] for l in s.l}) + '</defs>', f'<rect width="{s.w}" height="{s.h}" fill="#ffffff"/>']
        m = ['<mxCell id="0"/><mxCell id="1" parent="0"/>']; n = 2
        for k, x, y, w, h, txt in s.b:
            f, c, d = STY[k]; o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="4" fill="{f}" stroke="{c}" stroke-width="1.6"{" stroke-dasharray=\"6 4\"" if d else ""}/>'); top = y + h / 2 - (len(txt) - 1) * 8.5 + 4.5
            if k == "dut" and h > 90: top = y + 20
            for i, t in enumerate(txt): o.append(f'<text x="{x + w / 2}" y="{top + 17 * i}" text-anchor="middle"{" font-weight=\"bold\"" if i == 0 else ""}>{escape(t)}</text>')
            lab = "<br>".join((f"<b>{escape(t)}</b>" if i == 0 else escape(t)) for i, t in enumerate(txt)); m.append(f'<mxCell id="{n}" value="{escape(lab, quote=True)}" style="rounded=0;whiteSpace=wrap;html=1;fontSize=13;fillColor={f};strokeColor={c};dashed={d};{"verticalAlign=top;" if k == "dut" and h > 90 else ""}" vertex="1" parent="1"><mxGeometry x="{x}" y="{y}" width="{w}" height="{h}" as="geometry"/></mxCell>'); n += 1
        for pts, c, d, a in s.l:
            o.append(f'<polyline points="{" ".join(f"{x},{y}" for x, y in pts)}" fill="none" stroke="{c}" stroke-width="1.6"{" stroke-dasharray=\"6 4\"" if d else ""}{f" marker-end=\"url(#a{c[1:]})\"" if a else ""}/>')
            (x0, y0), (x1, y1) = pts[0], pts[-1]; w = "".join(f'<mxPoint x="{x}" y="{y}"/>' for x, y in pts[1:-1])
            m.append(f'<mxCell id="{n}" style="html=1;rounded=0;strokeColor={c};dashed={d};endArrow={"block" if a else "none"};" edge="1" parent="1"><mxGeometry relative="1" as="geometry"><mxPoint x="{x0}" y="{y0}" as="sourcePoint"/><mxPoint x="{x1}" y="{y1}" as="targetPoint"/>{f"<Array as=\"points\">{w}</Array>" if w else ""}</mxGeometry></mxCell>'); n += 1
        for x, y, t, c, an in s.t:
            o.append(f'<text x="{x}" y="{y}" fill="{c}" text-anchor="{an}" font-size="12">{escape(t)}</text>'); w = 7 * len(t) + 10; m.append(f'<mxCell id="{n}" value="{escape(escape(t), quote=True)}" style="text;html=1;fontSize=12;align={"left" if an == "start" else "right"};verticalAlign=middle;fontColor={c};" vertex="1" parent="1"><mxGeometry x="{x if an == "start" else x - w}" y="{y - 13}" width="{w}" height="18" as="geometry"/></mxCell>'); n += 1
        (HERE / f"{name}.svg").write_text("\n".join(o) + "\n</svg>\n", encoding="utf-8")
        (HERE / f"{name}.drawio").write_text(f'<mxfile host="app.diagrams.net"><diagram id="{name}" name="{name}"><mxGraphModel dx="800" dy="600" grid="1" gridSize="10" page="1" pageWidth="{s.w}" pageHeight="{s.h}"><root>{"".join(m)}</root></mxGraphModel></diagram></mxfile>\n', encoding="utf-8")

LEG = [("act", "Active: drives the DUT"), ("pas", "Passive: outputs and pins only"), ("white", "Passive, reads signals inside the DUT"), ("inj", "Injects into the DUT (force)"), ("dut", "RTL"), ("ctl", "Control and verdict"), ("tool", "Script")]
def legend(f, y, keys):
    f.text(30, y + 15, "Legend"); x = 85
    for k, t in LEG:
        if k in keys: f.box(k, x, y, 24, 22); f.text(x + 31, y + 15, t); x += 45 + round(6.2 * len(t))

e = Fig(1240, 860)
e.box("ctl", 30, 20, 1130, 56, "tests/t001_*.svh to tests/t018_*.svh", "one task per test; uses the tasks of env/tb_tasks.svh")
X = [30, 260, 490, 720, 950]
e.box("act", X[0], 170, 210, 76, "clock and reset", "tb_uart_top, 50 MHz", "fast_reset")
e.box("act", X[1], 170, 210, 76, "bus driver", "env/tb_tasks.svh", "xfer, wr, rd, init, put")
e.box("act", X[2], 170, 210, 76, "serial line driver", "env/tb_tasks.svh", "line, send")
e.box("pas", X[3], 170, 210, 76, "tx_monitor", "env/tb_tasks.svh", "decodes frames, tx_match")
e.box("inj", X[4], 170, 210, 76, "metastability model", "tb_uart_top, +META", "delays the first stage")
e.box("dut", 30, 380, 1130, 110, "dut: m_uart_top (CFG-BASE)")
e.box("dut", 60, 418, 300, 56, "u_vlsit_csr_uart, u_vlsit_tie_0/1", "register block, constants"); e.box("dut", 400, 418, 420, 56, "u_uart_core", "transmitter, receiver, two FIFOs, interrupt"); e.box("dut", 880, 418, 250, 56, "u_uart_core.u_vlsit_sync", "two-flop synchronizer")
for i, t in ((1, "calls"), (2, "calls"), (0, "calls")): e.line([(X[i] + 105, 76), (X[i] + 105, 170)], t, (X[i] + 111, 126))
e.line([(X[3] + 105, 170), (X[3] + 105, 76)], "bytes, times", (X[3] + 111, 126))
e.line([(X[0] + 105, 246), (X[0] + 105, 380)], "i_clk_apb,", (X[0] + 111, 305)); e.text(X[0] + 111, 321, "i_rst_n_apb")
e.line([(X[1] + 70, 246), (X[1] + 70, 380)], "i_apb_*", (X[1] + 76, 290)); e.line([(X[1] + 140, 380), (X[1] + 140, 246)], "o_apb_*", (X[1] + 146, 340))
e.line([(X[2] + 105, 246), (X[2] + 105, 380)], "i_pad_uart_rx", (X[2] + 111, 313)); e.line([(X[3] + 105, 380), (X[3] + 105, 246)], "o_pad_uart_tx", (X[3] + 111, 313))
e.line([(X[4] + 60, 246), (X[4] + 60, 418)], "force reg_sync_0", (X[4] + 66, 313), "#b91c1c", 1)
e.box("pas", 30, 600, 330, 76, "apb_checker (u_apb)", "env/apb_checker.sv", "A-APB-1 to A-APB-26"); e.box("white", 430, 600, 330, 76, "uart_checker (u_chk)", "env/uart_checker.sv", "SVA-001 to SVA-030, COV-001 to COV-006"); e.box("pas", 830, 600, 330, 76, "uart_ref_model (u_ref)", "env/uart_ref_model.sv", "cycle model, compare SB-CYCLE")
e.line([(195, 490), (195, 600)], "all APB signals", (201, 548)); e.line([(595, 490), (595, 600)], "pins and internal signals", (601, 548), "#b45309", 1); e.line([(960, 490), (960, 600)], "APB inputs, all outputs", (954, 548), anchor="end")
e.line([(X[4] + 185, 246), (X[4] + 185, 350), (1180, 350), (1180, 638), (1160, 638)], "rx_resolved", (1174, 545), anchor="end")
e.box("ctl", 30, 760, 1130, 46, "finish_test (tb_uart_top): PASS or FAIL")
for x, t in ((195, "hits, fails"), (595, "hits, fails, coverage"), (995, "cycles, reads, mismatches")): e.line([(x, 676), (x, 760)], t, (x + 6, 722))
e.line([(1160, 48), (1210, 48), (1210, 783), (1160, 783)], "chk results", (1204, 722), anchor="end")
legend(e, 824, ("act", "pas", "white", "inj", "dut", "ctl")); e.save("dv_env")

f = Fig(1240, 720)
f.box("tool", 30, 20, 250, 56, "run.py", "build, run, regress, waves"); f.box("tool", 310, 20, 250, 56, "faults.py", "RTL copy with one fault"); f.box("tool", 590, 20, 250, 56, "compare_waves.py", "dump against the HDS figures"); f.box("tool", 870, 20, 290, 56, "trace.py", "tables of dv_spec.md from the logs")
f.box("ctl", 30, 150, 1130, 56, "tb_uart_top (tb_uart_top.sv)", "one module; plusargs +TEST +SEED +META +WAVE +LIMIT")
f.line([(155, 76), (155, 150)], "iverilog, vvp", (161, 118)); f.line([(435, 76), (435, 150)], "iverilog, vvp", (441, 118)); f.line([(715, 150), (715, 76)], "build/wf/*.vcd", (721, 118)); f.line([(1015, 150), (1015, 76)], "logs/*.log", (1021, 118))
C = [("act", "clock, reset", "always, initial"), ("act", "tb_tasks", "include env/tb_tasks.svh"), ("ctl", "all_tests", "include tests/all_tests.svh"), ("dut", "dut: m_uart_top", "rtl/m_uart_top.sv"), ("pas", "u_apb: apb_checker", "instance"), ("white", "u_chk: uart_checker", "instance"), ("pas", "u_ref: uart_ref_model", "instance")]
W = 150
for i, (k, a, b) in enumerate(C): x = 30 + round(i * 163.3); f.box(k, x, 270, W, 56, a, b); f.line([(x + 75, 206), (x + 75, 270)], arrow=0)
tx = 30 + 2 * 163.3; dx = round(30 + 3 * 163.3)
f.box("ctl", 30, 410, 200, 70, "run_test(TEST)", "1 to 18: t001 to t018", "101 to 117: wf_scenarios"); f.box("ctl", 250, 410, 200, 70, "finish_test, die", "verdict, bounded waits", "time limit +LIMIT")
f.line([(tx + 75, 326), (tx + 75, 368), (130, 368), (130, 410)]); f.line([(tx + 75, 326), (tx + 75, 368), (350, 368), (350, 410)])
f.box("dut", 490, 410, 200, 70, "u_vlsit_csr_uart", "m_vlsit_csr_uart", "generated"); f.box("dut", 720, 410, 200, 70, "u_vlsit_tie_0, u_vlsit_tie_1", "m_vlsit_tie"); f.box("dut", 960, 410, 200, 70, "u_uart_core", "m_uart_core")
for x in (590, 820, 1060): f.line([(dx + 75, 326), (dx + 75, 368), (x, 368), (x, 410)], arrow=0)
f.box("dut", 490, 560, 200, 56, "u_uart_fifo_0", "m_uart_fifo, transmit"); f.box("dut", 720, 560, 200, 56, "u_uart_fifo_1", "m_uart_fifo, receive"); f.box("dut", 960, 560, 200, 56, "u_vlsit_sync", "m_vlsit_sync")
for x in (590, 820, 1060): f.line([(1060, 480), (1060, 520), (x, 520), (x, 560)], arrow=0)
f.text(30, 540, "Plain line: contains (instance or include)."); f.text(30, 560, "Arrow: calls, starts or writes files.")
legend(f, 670, ("act", "pas", "white", "dut", "ctl", "tool")); f.save("dv_structure")
