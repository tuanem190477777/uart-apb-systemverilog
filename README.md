# UART IP

APB, 8N1, 16-byte transmit and receive FIFOs, one interrupt, 50 MHz, 9600 to 115200 baud. Top module: `m_uart_top`.

Status on 2026-12-30: draft. The specification is approved by the repository owner, and 90 of 90 simulation runs pass. No independent review has been done, and the bus was not compared with Arm IHI 0024. The author name in the RTL headers is still a placeholder. See `verification/sim/dv_spec.md`, sections 12 and 13.

| Folder | Content |
|---|---|
| `VLSIT_UART_HDS/` | Specification, module specifications, figures, register workbook |
| `rtl/` | RTL and `filelist.f`; `rtl/csr/` is generated, do not edit it |
| `verification/sim/` | Testbench, 18 tests, logs, waveforms, `dv_spec.md` |
| `verification/sim/evidence.zip` | Simulation logs and waveforms (`logs/`, `logs_failed/`, `waves/`, `waveforms_sim/`); extract it in `verification/sim/` so that the links in `dv_spec.md` work |
| `verification/lint_and_netlist_reports.zip` | Lint, parameter and logic depth reports; earlier comparison with a Quartus netlist; extract it in `verification/` |
| `VLSIT_UART_HDS/figure_sources.zip` | Editable sources of the figures (draw.io, JSON); extract it in `VLSIT_UART_HDS/` |
| `bug_report/`, `spec/` | Bug report of the RTL step; overall bug list |

## How it was made

The specification, RTL, testbench and tests were written with an AI agent (Claude Code) in the VLSIT flow, from requirements and design decisions given by the repository owner. The register block in `rtl/csr/` was generated with [APB-CSR-Generator](https://github.com/nguyenquanicd/APB-CSR-Generator).

## Run

Run a test in `verification/sim/`: `python run.py --test 6`. It needs Python 3.12 or newer and OSS CAD Suite. Use a short folder path on Windows, for example `D:\UART`, because of the 260-character path limit.
