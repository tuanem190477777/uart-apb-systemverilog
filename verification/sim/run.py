"""Build and run the UART testbench with Icarus Verilog.
  python run.py                          all tests, plain RTL branch, seed 1
  python run.py --test 4 --seed 7        one test
  python run.py --regress                plain, synthesis and metastable (seeds 1 to 3) branches, logs and coverage
  python run.py --waves                  one waveform per test (waves/) and the scenarios of the waveform plan (build/wf/)
Icarus is taken from OSS_CAD_SUITE, from <home>/oss-cad-suite or from PATH."""
import argparse, concurrent.futures as cf, os, re, subprocess, sys, time
from pathlib import Path
HERE = Path(__file__).resolve().parent; os.chdir(HERE)
suite = Path(os.environ.get("OSS_CAD_SUITE", Path.home() / "oss-cad-suite"))
env = dict(os.environ, PATH=os.pathsep.join([str(suite / "bin"), str(suite / "lib"), os.environ["PATH"]]))
TOP = [Path("filelist_rtl.f"), Path("filelist_tb.f")]
ALL = list(range(1, 19)); SLOW = [7, 3, 18, 16, 12, 5]

def files(rtl=None):
    f = [l.strip() for p in TOP for l in p.read_text().splitlines() if l.strip()]
    return [(Path(rtl) / x[len("../../rtl/"):]).as_posix() if rtl and x.startswith("../../rtl/") else x for x in f]

def build(out, defs=(), rtl=None):
    Path(out).parent.mkdir(exist_ok=True, parents=True)
    r = subprocess.run(["iverilog", "-g2012", "-I.", "-s", "tb_uart_top", "-o", out, *["-D" + d for d in defs], *files(rtl)], env=env, capture_output=True, text=True, shell=False, executable=str(suite / "bin/iverilog.exe") if (suite / "bin/iverilog.exe").exists() else None)
    if r.returncode: print(r.stdout + r.stderr); sys.exit(2)
    return out

def run(vvp, test, seed=1, plus=(), log=None, timeout=600):
    t = time.time(); exe = suite / "bin/vvp.exe"
    try: r = subprocess.run([str(exe) if exe.exists() else "vvp", "-n", vvp, f"+TEST={test}", f"+SEED={seed}", *plus], env=env, capture_output=True, text=True, timeout=timeout); txt, rc = r.stdout + r.stderr, r.returncode
    except subprocess.TimeoutExpired as e: txt, rc = (e.stdout or b"").decode(errors="replace") + "\nRESULT: FAIL wall clock limit\n", 9
    if log: Path(log).parent.mkdir(exist_ok=True, parents=True); Path(log).write_text(txt)
    return test, seed, rc == 0 and "RESULT: PASS" in txt, txt, time.time() - t

def show(name, res):
    bad = 0
    for t, s, ok, txt, dt in sorted(res, key=lambda r: (r[1], r[0])):
        m = re.search(r"SCOREBOARD cycles (\d+) reads (\d+)", txt); bad += not ok
        print(f"{name:11s} T{t:03d} seed {s} {'PASS' if ok else 'FAIL'} {dt:5.1f} s  cycles {m.group(1) if m else '-':>8s} reads {m.group(2) if m else '-'}")
        if not ok: print("\n".join("     " + l[:170] for l in txt.splitlines() if re.search(r"FAIL|NOT EXER|MONITOR|rror", l) and "fails 0" not in l)[:1800])
    return bad

def cover(res):
    names = "COV-001 transmit level|COV-001 receive level|COV-002 transmit push+pop|COV-002 receive push+pop|COV-003 transmit states|COV-003 receive states|COV-003 transmit transitions|COV-003 receive transitions|COV-004 set|COV-004 masked|COV-004 cleared|COV-004 injected|COV-005 event and clear|COV-006 divisors|COL-001 to COL-012".split("|")
    # transitions of section 10.1 only: transmit 0-1 1-2 2-3 3-1 3-0; receive 0-1 1-0 1-2 2-0 2-3 3-0 3-4 4-0
    need = [None] * 15; need[6] = {0*4+1, 1*4+2, 2*4+3, 3*4+1, 3*4+0}; need[7] = {0*5+1, 1*5+0, 1*5+2, 2*5+0, 2*5+3, 3*5+0, 3*5+4, 4*5+0}; need[14] = set(range(12)) - {10}
    acc = [set() for _ in names]; w = [0] * 15; out = []
    for r in res:
        m = re.search(r"^COVER (.*)$", r[3], re.M)
        if m:
            for i, v in enumerate(m.group(1).split()): w[i] = len(v); acc[i] |= {k for k, c in enumerate(reversed(v)) if c == "1"}
    for i, n in enumerate(names):
        q = need[i] if need[i] is not None else set(range(w[i])); extra = sorted(acc[i] - q); out.append(f"{n:30s} {len(acc[i] & q)}/{len(q)} missing {sorted(q - acc[i])}" + (f" not in the plan {extra}" if extra else ""))
    ids = {}
    for r in res:
        for m in re.finditer(r"^ASSERT (\S+) hits (\d+) fails (\d+)", r[3], re.M): a = ids.setdefault(m.group(1), [0, 0]); a[0] += int(m.group(2)); a[1] += int(m.group(3))
    out.append(f"assertions {len(ids)}, never hit in the suite: {[k for k, v in ids.items() if not v[0]]}, failed: {[k for k, v in ids.items() if v[1]]}")
    out += [f"  {k:10s} hits {v[0]:9d} fails {v[1]}" for k, v in ids.items()]
    return out

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--test", type=int, action="append"); ap.add_argument("--seed", type=int, default=1); ap.add_argument("--regress", action="store_true"); ap.add_argument("--waves", action="store_true"); ap.add_argument("--meta", action="store_true"); ap.add_argument("--jobs", type=int, default=8)
    a = ap.parse_args(); tests = a.test or ALL; tests = [t for t in SLOW if t in tests] + [t for t in tests if t not in SLOW]; bad = 0
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        v = build("build/tb.vvp")
        if a.waves:
            Path("waves").mkdir(exist_ok=True); Path("build/wf").mkdir(exist_ok=True, parents=True)
            j = [ex.submit(run, v, t, a.seed, [f"+WAVE=waves/t{t:03d}.vcd"], f"build/wave_t{t:03d}.log") for t in tests] + ([ex.submit(run, v, 100 + n, 1, [f"+WAVE=build/wf/wf_{n:03d}.vcd"], f"build/wf/wf_{n:03d}.log") for n in range(1, 18)] if not a.test else [])
            bad = show("waves", [x.result() for x in j])
        elif a.regress:
            s = build("build/tb_syn.vvp", ["VLSIT_SYNTHESIS"]); plan = [("plain", v, 1, []), ("synthesis", s, 1, [])] + [("metastable", v, k, ["+META"]) for k in (1, 2, 3)]
            j = [(n, ex.submit(run, x, t, k, p, f"logs/{n}_seed{k}_t{t:03d}.log")) for t in tests for n, x, k, p in plan]; allr = []
            for n, *_ in {p[0]: p for p in plan}.values(): r = [f.result() for m, f in j if m == n]; bad += show(n, r); allr += r
            c = cover(allr); Path("logs/coverage_summary.rpt").write_text("\n".join(c) + "\n"); print("\n".join(c[:16]))
        else: r = [x.result() for x in [ex.submit(run, v, t, a.seed, ["+META"] if a.meta else [], f"build/t{t:03d}.log") for t in tests]]; bad = show("rtl", r); print("\n".join(cover(r)[:16]))
    print("SUITE: " + ("PASS" if not bad else f"FAIL ({bad})")); sys.exit(bool(bad))
if __name__ == "__main__": main()
