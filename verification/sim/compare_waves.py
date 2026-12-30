"""Compare each figure of the waveform plan (HDS section 10.3) with the simulation dumps build/wf/wf_NNN.vcd.
A figure matches when a window of the dump has the same value in every column of every signal. An x in a figure means "not specified" and is not compared.
Writes waveforms_sim/<figure>.vcd, <figure>.json (values read from the dump) and waveform_compare.md."""
import json, re, shutil
from pathlib import Path
SPEC = Path("../../VLSIT_UART_HDS"); OUT = Path("waveforms_sim"); OUT.mkdir(exist_ok=True)
TS, RS = ["IDLE", "START", "DATA", "STOP"], ["IDLE", "START", "DATA", "STOP", "WAIT"]
REG = dict(uart_ctrl=4, uart_baud=8, uart_cmd=0x10, uart_txdata=0x18, uart_rxdata=0x1C, uart_irq_raw=0x20, uart_irq_inj=0x28); REG["uart_baud+2"] = 10

def load(path):
    """One dictionary per clock cycle: the values just before the rising edge that ends the cycle."""
    scope, ids, val, rows, clk = [], {}, {}, [], None; it = iter(path.read_text().splitlines())
    for l in it:
        w = l.split()
        if l.startswith("$scope"): scope.append(w[2])
        elif l.startswith("$upscope"): scope.pop()
        elif l.startswith("$var"):
            ids.setdefault(w[3], []).append((len(scope), w[4]))
            if w[4] == "i_clk_apb" and len(scope) == 2: clk = w[3]
        elif l.startswith("$enddef"): break
    names = {}
    for depth in (2, 3):  # core names win over the names of the top
        for i, L in ids.items():
            for d, n in L:
                if d == depth: names[n] = i
    batch, prev = {}, None
    def flush():
        nonlocal prev
        if clk in batch:
            c = batch[clk]
            if prev == "0" and c == "1": rows.append({n: val.get(i, "x") for n, i in names.items()})
            prev = c
        val.update(batch); batch.clear()
    for l in it:
        if l.startswith("#"): flush()
        elif l[:1] in "01xz" and len(l) > 1: batch[l[1:]] = l[0]
        elif l[:1] == "b": a, i = l[1:].split(); batch[i] = a
    flush(); return rows

def lanes(j):
    out = []
    def walk(L, g):
        for x in L:
            if isinstance(x, list): walk(x[1:], x[0])
            elif isinstance(x, dict) and "wave" in x: out.append((g, x))
    walk(j["signal"], None); return out

def cells(x):
    r, d, last = [], iter(x.get("data", [])), None
    for c in x["wave"]:
        if c == "|": r.append("|"); continue
        if c in "=2345": last = next(d)
        elif c != ".": last = c
        r.append(last)
    return r

def value(row, name):
    m = re.match(r"(\w+)(?:\[(\d+)(?::(\d+))?\])?", name); v = row.get(m[1], None)
    if v is None: raise KeyError(name)
    if "x" in v or "z" in v: return None
    v = int(v, 2)
    if m[2] and not m[3]: v = v >> int(m[2]) & 1
    return v & 0x1B if name == "o_irq_event[4:0]" else v  # the figure leaves out the tx_thr bit

def want(name, s):
    if "tx_current_state" in name: return TS.index(s)
    if "rx_current_state" in name: return RS.index(s)
    if name == "i_apb_paddr": return REG[s]
    if name == "i_apb_pstrb": return int(s, 2)
    if s.startswith("valid,"): return 0x100 | int(s[6:], 0)
    return int(s, 0)

def match(j, rows):
    L = [(x["name"], cells(x)) for _, x in lanes(j)]; bit = not any(n == "i_clk_apb" for n, _ in L); step = 16 if bit else 1; n = max(len(c) for _, c in L)
    L = [(a, c) for a, c in L if a not in ("i_clk_apb", "bit on the line")]
    cut = [i for i in range(n) if any(i < len(c) and c[i] == "|" for _, c in L)]; seg, s = [], 0
    for c in cut + [n]: seg.append((s, c)); s = c + 1
    W = {(a, i): want(a, c[i]) for a, c in L for i in range(len(c)) if c[i] not in ("x", "|")}
    def ok(sg, at): return all(value(rows[at + (i - sg[0]) * step], a) == v for (a, i), v in W.items() if sg[0] <= i < sg[1])
    def find(k, lo, phase):
        if k == len(seg): return []
        for at in range(lo, len(rows) - (seg[k][1] - seg[k][0] - 1) * step):
            if (phase is None or not bit or at % 16 == phase) and ok(seg[k], at):
                r = find(k + 1, at + (seg[k][1] - seg[k][0]) * step, at % 16)
                if r is not None: return [at] + r
                if k: return None
        return None
    pos = find(0, 0, None)
    if pos is None:  # report the best window of the first segment
        best = min(range(len(rows) - (seg[0][1] - 1) * step), key=lambda at: sum(value(rows[at + i * step], a) != v for (a, i), v in W.items() if i < seg[0][1]))
        return None, [f"{a} column {i}: figure {v}, simulation {value(rows[best + i * step], a)}" for (a, i), v in W.items() if i < seg[0][1] and value(rows[best + i * step], a) != v][:4]
    return {i: p + (i - a) * step for (a, b), p in zip(seg, pos) for i in range(a, b)}, len(W)

def fmt(name, v, like):
    if "tx_current_state" in name: return TS[v]
    if "rx_current_state" in name: return RS[v]
    if name == "i_apb_paddr": return {b: a for a, b in REG.items()}[v]
    if name == "i_apb_pstrb": return format(v, "04b")
    if like.startswith("valid,"): return f"valid,0x{v & 255:02X}"
    return f"0x{v:02X}" if like.startswith("0x") else str(v)

md = ["# Simulated waveforms compared with the specification", "", "Source: TEST 101 to 117, plain RTL branch, seed 1. Written by `compare_waves.py`; every compared value was read from the dump.", "",
      "| Waveform ID | Specification figure | Simulated waveform | Result | Note |", "|---|---|---|---|---|"]; good = 0; figs = sorted((SPEC / "figures").glob("wf_*.json"))
for f in figs:
    n = f.stem[3:6]; j = json.loads(f.read_text()); rows = load(Path(f"build/wf/wf_{n}.vcd")); m, info = match(j, rows)
    if m is None: res, note = "DIFFERENT", "; ".join(info)
    else:
        res, note = "MATCH", f"{info} values compared in cycles {min(m.values())} to {max(m.values())} of the dump"; good += 1
        for _, x in lanes(j):
            if x["name"] in ("i_clk_apb", "bit on the line"): continue
            c, w, d, last = cells(x), "", [], None
            for i, s in enumerate(c):
                if s == "|": w += "|"; continue
                v = "x" if s == "x" else value(rows[m[i]], x["name"])
                if v == last: w += "."
                elif v == "x": w += "x"
                elif "data" in x: w += "="; d.append(fmt(x["name"], v, s))
                else: w += str(v)
                last = v
            x["wave"] = w
            if d: x["data"] = d
        j["head"]["text"] += " - simulated"
    (OUT / f.name).write_text(json.dumps(j, indent=1)); shutil.copy(f"build/wf/wf_{n}.vcd", OUT / (f.stem + ".vcd")); print(f"WF-{n} {res} {note}")
    md.append(f"| WF-{n} | VLSIT_UART_HDS/figures/{f.stem}.svg | waveforms_sim/{f.stem}.svg | {res} | {note} |")
(OUT / "waveform_compare.md").write_text("\n".join(md) + "\n"); print(f"WAVES: {good} of {len(figs)} match")
