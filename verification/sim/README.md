# Simulation of m_uart_top

The testbench, its results and its gaps are described in [dv_spec.md](dv_spec.md). Run the commands in this folder. They need Python 3.12 or newer and OSS CAD Suite.

| Command | Result |
|---|---|
| `python run.py` | All 18 tests, seed 1 |
| `python run.py --test 4 --seed 7` | One test; the same seed gives the same run |
| `python run.py --regress` | 90 runs; logs and coverage in `logs/` |
| `python run.py --waves`, then `python compare_waves.py` | One waveform per test in `waves/`; the 17 figures of the specification compared in `waveforms_sim/` |
| `python faults.py` | One planted RTL fault per test; result in `logs/fault_summary.rpt` |
| `python trace.py --write` | Updates the tables of `dv_spec.md` from the logs |
