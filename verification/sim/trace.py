"""Build the tables of dv_spec.md that come from files: traceability (2.6), test inventory (9) and results (10.1).
Sources: section 19 of the HDS, the headers and need() calls of tests/, and the logs of the last run.py --regress.
  python trace.py             print the tables and every difference found
  python trace.py --write     also replace the text between the TRACE markers of dv_spec.md"""
import re, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent; HDS = HERE / "../../VLSIT_UART_HDS/VLSIT_UART_HDS.md"
BR = [("plain", 1), ("synthesis", 1), ("metastable", 1), ("metastable", 2), ("metastable", 3)]
logs, tests, diff = {}, {}, []
for b, s in BR:
    for t in range(1, 19):
        p = HERE / f"logs/{b}_seed{s}_t{t:03d}.log"; x = p.read_text() if p.exists() else ""
        logs[b, s, t] = ("RESULT: PASS" in x, {m[1]: (int(m[2]), int(m[3])) for m in re.finditer(r"^ASSERT (\S+) hits (\d+) fails (\d+)", x, re.M)}, [(int(m[1]), int(m[2])) for m in re.finditer(r"^CHECK T\S+ hits (\d+) fails (\d+)", x, re.M)], x)
for t in range(1, 19):
    f = next((HERE / "tests").glob(f"t{t:03d}_*.svh")); x = f.read_text(); h = {m[1]: m[2].strip() for m in re.finditer(r"^// (\w+)\s*: (.*)$", x, re.M)}
    tests[t] = dict(file=f.name, title=re.search(r"\((.*)\)", h["Testcase"])[1], defect=h["Defect"], req=sorted(set(re.findall(r"REQ-[A-Z]+-\d+", h["Trace"]))), ids=re.findall(r"(?:OP|COL|CDC)-\d+", h["Trace"]), need=[f"SVA-{int(n):03d}" for n in re.findall(r"\bneed\((\d+)\)", x)], n=int(re.search(r"n_chk = (\d+)", x)[1]))

def res(t):
    ok = sum(logs[b, s, t][0] for b, s in BR); return f"{'pass' if ok == len(BR) else 'FAIL'}, {ok} of {len(BR)} runs"

rows = {}
for m in re.finditer(r"^\| (REQ-\S+) \| [^|]* \| ([^|]*) \| ([^|]*) \|", HDS.read_text(encoding="utf-8").split("\n## 19.")[1].split("\n## 20.")[0], re.M):
    r = rows.setdefault(m[1], [set(), set(), set(), m[2]]); T = [int(n) for n in re.findall(r"TEST-(\d+)", m[2])]; A = re.findall(r"SVA-\d+", m[2]); r[0] |= set(T); r[1] |= set(A); r[2] |= set(re.findall(r"COV-\d+", m[2]))
    for a in A:
        for t in T:
            if not logs["plain", 1, t][1].get(a, (0, 0))[0]:
                o = [f"TEST-{k:03d}" for k in tests if logs["plain", 1, k][1].get(a, (0, 0))[0]]; diff.append(f"HDS section 19 pairs {m[1]} with TEST-{t:03d} and {a}, but {a} has no hit in the plain run of TEST-{t:03d}; it is hit in {', '.join(o) or 'no test'}.")
A1 = ["| Requirement | Testcases | Checks | Coverage bins | Latest result |", "|---|---|---|---|---|"]
for q, (T, A, C, txt) in rows.items():
    T |= {t for t in tests if q in tests[t]["req"]}
    if not T: A1.append(f"| {q} | None: not a simulation item | {txt} | None | Not run in simulation |"); continue
    hit = sum(logs[b, s, t][1].get(a, (0, 0))[0] for a in A for b, s in BR for t in tests); ok = all(logs[b, s, t][0] for b, s in BR for t in T)
    A1.append(f"| {q} | {', '.join(f'TEST-{t:03d}' for t in sorted(T))} | {', '.join(sorted(A) + ['SB-CYCLE', 'check points'])} | {', '.join(sorted(C)) or 'None assigned in the HDS'} | {'pass' if ok else 'FAIL'}{f', {hit} assertion hits' if A else ''} |")
A2 = ["| Test | Scenario IDs | Purpose | Checks listed in the header | Requirements | Environment parts | Disturbance or injection | Waveform | Result and date |", "|---|---|---|---|---|---|---|---|---|"]
day = "2026-12-30"
for t, d in tests.items():
    ev = sum(n for n, _ in logs["plain", 1, t][2]); dist = {1: "reset between clock edges", 7: "bit rate 3 % off", 9: "low stop bit, break", 10: "short low pulses", 13: "partial strobes, misaligned addresses", 14: "interrupt injection register", 15: "random activity on the receive pin", 17: "random edge phase and rate"}.get(t, "None"); 
    A2.append(f"| TEST-{t:03d} `tests/{d['file']}` | {', '.join(d['ids']) or 'None'} | {d['title'][0].upper() + d['title'][1:]}; targets: {d['defect']} | C1 to C{d['n']} ({ev} evaluations in the plain run); needs {', '.join(d['need']) or 'no extra SVA'} | {', '.join(d['req'])} | All (same build) | {dist}; late synchronizer in the metastable runs | `waves/t{t:03d}.vcd` | {res(t)}, {day} |")
A3 = ["| Campaign | Date | Tests or rows | Pass | Fail | Not evidenced |", "|---|---|---|---|---|---|"]
for b, s in BR: k = sum(logs[b, s, t][0] for t in tests); n = sum(bool(logs[b, s, t][3]) for t in tests); A3.append(f"| {b}, seed {s} (`logs/{b}_seed{s}_tNNN.log`) | {day} | 18 | {k} | {n - k} | {18 - n} |")
f = (HERE / "logs/fault_summary.rpt").read_text().splitlines(); k = sum(" FOUND " in l for l in f); A3.append(f"| Fault check (`logs/fault_summary.rpt`) | {day} | {len(f)} | {k} | {len(f) - k} | 0 |")
f = re.findall(r"^\| WF-\d+ .*$", (HERE / "waveforms_sim/waveform_compare.md").read_text(), re.M); k = sum("| MATCH |" in l for l in f); A3.append(f"| Waveform comparison (`waveforms_sim/waveform_compare.md`) | {day} | {len(f)} | {k} | {len(f) - k} | 0 |")
for q, r in rows.items():
    for t in r[0]:
        if t in tests and q not in tests[t]["req"]: diff.append(f"HDS section 19 lists TEST-{t:03d} for {q}, but the Trace line of `tests/{tests[t]['file']}` does not name {q}.")
if "--write" in sys.argv:
    p = HERE / "dv_spec.md"; x = p.read_text(encoding="utf-8")
    for name, a in (("requirements", A1), ("tests", A2), ("results", A3)):
        x, n = re.subn(rf"(<!-- TRACE {name} -->\n).*?(\n<!-- TRACE END -->)", lambda m: m[1] + "\n".join(a) + m[2], x, flags=re.S); assert n == 1, name
    p.write_text(x, encoding="utf-8")
else: print("\n".join(A1 + [""] + A2 + [""] + A3))
print("\nDifferences:", *(diff or ["none"]), sep="\n- ")
