# UART - Design Verification Specification

| Item | Value |
|---|---|
| Document | `verification/sim/dv_spec.md` |
| IP | UART, top module `m_uart_top`, folder `rtl/` |
| Version | 0.1 |
| Issue | as-built (after the regression of 2026-12-30) |
| Date | 2026-12-30 |
| Status | Draft for engineering review. No part of this document is a sign-off. |
| Author | AI agent, Claude Opus 5.6 |
| Companion documents | `logs/` (run records), `waveforms_sim/waveform_compare.md`, `bug_report/vlsit_uart_rtl_generation.md` |
| Diagram source | `figures/dv_env.drawio`, `figures/dv_structure.drawio` |

**How to read this document.** Every number was read from a file on 2026-12-30. References of the form `path:line` start at the IP root, the folder that holds `rtl/` and `verification/`. Other paths start at `verification/sim/`. The tables of sections 2.6, 9 and 10.1 are written by `trace.py` from the logs. Sections 1 to 8 describe the environment and the method, sections 9 to 11 give the tests and results, and sections 12 and 13 list what is missing. No RTL and no test was changed to write this document.

The environment was built before this document. The rule asks for a design issue first; that step was skipped (gap G9).

---

## 1. Introduction

### 1.1 Purpose

An engineer who has not seen the code can use this document to review the testbench: its parts, how a test is written, why a pass can be trusted and where it cannot, and what the results are.

### 1.2 Scope

In scope:

- RTL: `m_uart_top` with all files of `filelist_rtl.f`, configuration CFG-BASE. The IP has no parameter to vary.
- Verification: the system-level testbench in `verification/sim/`.
- Results: the regression, fault check and waveform comparison of 2026-12-30.

Out of scope:

- Formal proof of the FIFO and the state machines (HDS section 15.4): not run, gap G4.
- CDC tool analysis (HDS section 15.4): not run, gap G4.
- Timing, DFT and power: not simulation items.
- Simulation of a netlist in this testbench: not run, gap G6. An earlier comparison with a Quartus netlist is in `verification/netlist_compare/README.md`.

### 1.3 References

| Key | Document |
|---|---|
| HDS | `VLSIT_UART_HDS/VLSIT_UART_HDS.md`, version 0.1, approved 2026-12-30; requirements in section 3, verification in sections 15 and 19 |
| M01, M02 | `VLSIT_UART_HDS/modules/`: module specifications of `m_uart_core` and `m_uart_fifo` |
| APB | Arm IHI 0024: not available to the author (OI-001). The bus rules come from HDS sections 6.2, 6.3 and 11.4 |

### 1.4 Abbreviations

| Term | Meaning |
|---|---|
| APB | Advanced Peripheral Bus |
| CDC | Clock-domain crossing |
| DUT | Design under test: the instance `dut` of `m_uart_top` |
| HDS | Hardware design specification of this IP |
| SB-CYCLE | Comparison of the DUT outputs with the reference model in every clock cycle |
| SVA | SystemVerilog assertion. In this testbench each SVA is a clocked check in a module |

### 1.5 DUT boundary (R-298)

| Item | Value | Source |
|---|---|---|
| Top module and parameters | `m_uart_top`, no parameter, configuration CFG-BASE | `rtl/m_uart_top.sv:13` |
| Inside the DUT | `m_vlsit_csr_uart`, `m_vlsit_csr_sync`, `m_vlsit_tie`, `m_uart_core`, two `m_uart_fifo`, `m_vlsit_sync` | `filelist_rtl.f` |
| Modelled by the environment | The APB requester and the far end of the serial line | `verification/sim/env/tb_tasks.svh:29`, `verification/sim/env/tb_tasks.svh:84` |
| Clock | `i_clk_apb`, 50 MHz | `verification/sim/tb_uart_top.sv:8` |
| Reset | `i_rst_n_apb`, active low; asserted between clock edges, released 3 ns after a rising edge | `verification/sim/tb_uart_top.sv:85` |

### 1.6 Superseded documents (R-297)

| Earlier document | What it held | Replaced by section |
|---|---|---|
| Earlier text of `README.md` | Parts, commands and limits | 4.3, 7.6, 12.2; the file now holds only the commands and a link |

---

## 2. Verification strategy

### 2.1 Goals

1. Every DUT output has the value that the HDS defines in every clock cycle of every run, judged by a model that reads nothing inside the DUT.
2. Every frame on `o_pad_uart_tx` has the right shape, length and data, judged by a monitor that sees only the pin.
3. Each of the 30 assertions of HDS section 15.3 is active and holds.
4. Each of the 18 tests of HDS section 15.2 passes, and each test is able to fail.
5. The receiver works when the first synchronizer stage takes a change one cycle late.

### 2.2 Levels

| Level | Scope | Location | Simulator or tool | Oracle |
|---|---|---|---|---|
| System | `m_uart_top`, 18 tests | `verification/sim/` | Icarus Verilog 14 | Reference model, monitor, assertions, check points |
| Qualification | One RTL fault per test | `faults.py` | Icarus Verilog 14 | The test must fail at its named check |
| Netlist, earlier check | Quartus netlist of the RTL | `verification/netlist_compare/` | Quartus Prime Lite 18.1, Python | A second cycle model in Python |
| Unit | Not implemented: the FIFO and the synchronizer are checked inside the system | Not applicable | Not applicable | Not applicable |

### 2.3 Principles

- **Independent oracles.** The reference model shares no code with the RTL. It has the same author as the RTL, so it is not independent in the sense of rule R-023 (gap G1).
- **The tools judge, not the author.** A run passes only on the conditions of section 8.4.
- **Fail before, pass after.** Each test was shown to fail on an RTL copy with a planted fault.
- **Evidence is kept.** One log per run is in `logs/`.
- **Time and resource budget.** The slowest run took 153 s with nine runs in parallel. A run stops after 60 ms of simulated time (`verification/sim/tb_uart_top.sv:78`).

### 2.4 Method allocation

| Feature group (specification) | Unit level | Block / system level | Reference model | Monitor or assertion checks | Status of the method |
|---|---|---|---|---|---|
| Transmitter, REQ-FUNC-001 to 005 | None | TEST-003, 004, 005 | Yes | Pin monitor; SVA-001 to 005, 024, 028, 030 | Measured |
| Receiver, REQ-FUNC-006 to 010, 013 | None | TEST-006 to 011, 016 | Yes | SVA-006 to 012, 017, 020 to 023, 027, 029 | Measured |
| Loopback, REQ-FUNC-011 | None | TEST-015 | Yes | SVA-015 | Measured |
| FIFO clear, REQ-FUNC-012 | None | TEST-016 | Yes | SVA-016, 023, 025 | Measured |
| Interrupts, REQ-INT-001 to 003 | None | TEST-012, 014 | Yes | SVA-013, 018, 026 | Measured |
| Registers and bus, REQ-REG, REQ-IF-001, REQ-ERR-004 | None | TEST-002, 013 | Yes | A-APB-1 to 26, SVA-014 | Measured against the HDS, not against IHI 0024 |
| Reset, REQ-RESET-001 | None | TEST-001 | Yes | SVA-019 | Measured |
| Asynchronous pin, REQ-IF-002 | None | TEST-017 and every test with `+META` | Yes | SVA-006 | Measured with a testbench model; no CDC tool |
| Random traffic | None | TEST-018 | Yes | All | Measured with one seed per branch and three metastable seeds |

### 2.5 Goals that drive the environment

| Goal | Value | Source |
|---|---|---|
| DUT interfaces and protocols | APB4 completer, one serial line in each direction, one interrupt | HDS section 6 |
| Reference model | New, SystemVerilog, compared inside the simulation | `verification/sim/env/uart_ref_model.sv:5` |
| Vertical reuse | `apb_checker` and `uart_ref_model` have only pin-level ports and can observe the IP in an SoC. `rx_resolved` must then be the plain pin | `verification/sim/env/apb_checker.sv:6` |
| Horizontal reuse | `apb_checker` fits an IP with the same register block; its timing rules 14 to 19 are those of that block | `verification/sim/env/apb_checker.sv:24` |
| Configurations to cover | CFG-BASE | HDS section 4 |
| Expected number of testcases | 18 | HDS section 15.2 |
| Tools and licenses available | OSS CAD Suite 2026-12-29, Python 3.13; no commercial simulator | User approval of the download, 2026-12-30 |
| Schedule and team skill | Unknown | Not stated by the user |

### 2.6 Traceability (R-305)

Generated from HDS section 19, the test headers and the logs with:

```powershell
python trace.py --write
```

<!-- TRACE requirements -->
| Requirement | Testcases | Checks | Coverage bins | Latest result |
|---|---|---|---|---|
| REQ-FUNC-001 | TEST-001, TEST-003, TEST-005, TEST-015 | SVA-003, SB-CYCLE, check points | None assigned in the HDS | pass, 8334 assertion hits |
| REQ-FUNC-002 | TEST-002, TEST-004, TEST-005, TEST-012, TEST-018 | SVA-001, SVA-024, SB-CYCLE, check points | None assigned in the HDS | pass, 21949 assertion hits |
| REQ-FUNC-003 | TEST-003, TEST-004, TEST-017 | SVA-004, SB-CYCLE, check points | None assigned in the HDS | pass, 10271 assertion hits |
| REQ-FUNC-004 | TEST-005, TEST-016 | SVA-005, SVA-028, SB-CYCLE, check points | None assigned in the HDS | pass, 1951521 assertion hits |
| REQ-FUNC-005 | TEST-003 | SVA-003, SB-CYCLE, check points | None assigned in the HDS | pass, 8334 assertion hits |
| REQ-FUNC-006 | TEST-006, TEST-007, TEST-010, TEST-017 | SVA-006, SB-CYCLE, check points | None assigned in the HDS | pass, 15463 assertion hits |
| REQ-FUNC-007 | TEST-006, TEST-009, TEST-015, TEST-018 | SVA-006, SB-CYCLE, check points | None assigned in the HDS | pass, 15463 assertion hits |
| REQ-FUNC-008 | TEST-010 | SVA-009, SB-CYCLE, check points | None assigned in the HDS | pass, 295 assertion hits |
| REQ-FUNC-009 | TEST-006, TEST-008, TEST-013, TEST-018 | SVA-010, SVA-011, SVA-020, SVA-022, SB-CYCLE, check points | None assigned in the HDS | pass, 308589 assertion hits |
| REQ-FUNC-010 | TEST-011 | SVA-012, SVA-029, SB-CYCLE, check points | None assigned in the HDS | pass, 188697 assertion hits |
| REQ-FUNC-011 | TEST-012, TEST-015 | SVA-015, SB-CYCLE, check points | None assigned in the HDS | pass, 1097346 assertion hits |
| REQ-FUNC-012 | TEST-011, TEST-016 | SVA-016, SVA-023, SVA-025, SB-CYCLE, check points | None assigned in the HDS | pass, 17057 assertion hits |
| REQ-FUNC-013 | TEST-011, TEST-016 | SVA-017, SVA-027, SB-CYCLE, check points | None assigned in the HDS | pass, 8329116 assertion hits |
| REQ-ERR-001 | TEST-004, TEST-018 | SVA-002, SVA-030, SB-CYCLE, check points | None assigned in the HDS | pass, 8059 assertion hits |
| REQ-ERR-002 | TEST-008, TEST-016, TEST-018 | SVA-007, SVA-021, SB-CYCLE, check points | None assigned in the HDS | pass, 155 assertion hits |
| REQ-ERR-003 | TEST-009, TEST-010, TEST-015 | SVA-008, SB-CYCLE, check points | None assigned in the HDS | pass, 126912 assertion hits |
| REQ-ERR-004 | TEST-013 | SVA-014, SB-CYCLE, check points | None assigned in the HDS | pass, 2651 assertion hits |
| REQ-INT-001 | TEST-007, TEST-008, TEST-009, TEST-011, TEST-012, TEST-013, TEST-014, TEST-018 | SVA-013, SVA-026, SB-CYCLE, check points | None assigned in the HDS | pass, 27068611 assertion hits |
| REQ-INT-002 | TEST-007, TEST-008, TEST-009, TEST-011, TEST-012, TEST-014 | SVA-013, SB-CYCLE, check points | None assigned in the HDS | pass, 27059175 assertion hits |
| REQ-INT-003 | TEST-014 | SVA-018, SB-CYCLE, check points | None assigned in the HDS | pass, 1689 assertion hits |
| REQ-REG-001 | TEST-002 | SB-CYCLE, check points | None assigned in the HDS | pass |
| REQ-REG-002 | TEST-002 | SB-CYCLE, check points | None assigned in the HDS | pass |
| REQ-IF-001 | TEST-001, TEST-002, TEST-004, TEST-013 | SVA-001, SB-CYCLE, check points | None assigned in the HDS | pass, 21908 assertion hits |
| REQ-IF-002 | TEST-017 | SB-CYCLE, check points | None assigned in the HDS | pass |
| REQ-CLK-001 | None: not a simulation item | Clock inspection | None | Not run in simulation |
| REQ-RESET-001 | TEST-001 | SVA-019, SB-CYCLE, check points | None assigned in the HDS | pass, 8380 assertion hits |
| REQ-PERF-001 | TEST-003 | SB-CYCLE, check points | COV-006 | pass |
| REQ-PERF-002 | TEST-007, TEST-017 | SB-CYCLE, check points | None assigned in the HDS | pass |
| REQ-PPA-001 | None: not a simulation item | Timing review | None | Not run in simulation |
| REQ-RTL-001 | None: not a simulation item | Code review | None | Not run in simulation |
| REQ-DFT-001 | None: not a simulation item | DFT rule check | None | Not run in simulation |
<!-- TRACE END -->

SB-CYCLE and the check points act in every test. "Assertion hits" is the sum over all 90 runs. Requirements without a simulation test: REQ-CLK-001, REQ-PPA-001, REQ-RTL-001 and REQ-DFT-001. The HDS assigns inspection, lint, STA or a DFT check to them.

---

## 3. Environment options and the user's choice (R-249)

### 3.1 Option summaries

#### Option A: plain SystemVerilog with tasks (built)

```text
test task -> driver tasks -> DUT -> reference model, two assertion modules, pin monitor -> verdict
```

- Methodology: a test is a task that calls driver tasks. Checkers are modules that run in every test.
- Reused: nothing from another project.
- New testcase: one file with one task of about 10 to 40 lines, for example `send(8'h55, bt(4), 1); rd(RXD); chk(1, rdata == 32'h155, "byte");`

#### Option B: UVM environment

```text
uvm_test -> sequences -> APB agent and UART agent -> DUT -> monitors -> scoreboard and covergroups
```

- Methodology: class-based agents, constrained random sequences and covergroups.
- Reused: a register model could be generated from the CSR workbook; APB and UART agents could be reused in other projects.
- New testcase: a sequence and a test class.

### 3.2 Comparison

The entries are the author's judgement. Nothing was measured for option B.

| Criterion | Option A | Option B |
|---|---|---|
| Reuse across tests (environment unchanged per test) | Yes | Yes |
| Vertical reuse (block to SoC, passive monitors) | Checkers and model only | Full agents in passive mode |
| Horizontal reuse (other IPs, projects) | Low | High |
| Effort to write one new testcase (lines, hours) | Low | Medium |
| Effort to build the environment (person-weeks) | Low | High |
| Simulation speed | Good for this size | Lower |
| Constrained-random and coverage support | `$random` in tasks, hand-written bins | Constraints and covergroups |
| Reference model integration | Direct, per cycle | Through a scoreboard |
| Debug and waveform visibility | Simple | Needs UVM knowledge |
| Tools and licenses needed | Free, installed | A simulator with full UVM support; none is installed |
| Team learning curve | Low | High |
| Main risk | Does not scale to a large IP | No simulator available here |
| Fit for this DUT | Good: 15 ports, one clock | More than needed |

### 3.3 Recommendation

Option A, because it runs on the installed simulator and the IP is small. Option B is worth its cost when the team has a UVM simulator and wants to reuse the agents.

### 3.4 User's choice

| Decision | Value |
|---|---|
| Chosen option | A: keep the plain SystemVerilog testbench, no UVM |
| User's reason or own idea (verbatim) | "ok chốt đi" (in English: "ok, settle it"), in answer to the proposal to keep this testbench without UVM. No reason was given |
| Date and person | 2026-12-30, the user, in chat; proposed by the AI agent |

---

## 4. Environment architecture

### 4.1 Block diagrams (R-292, R-296)

![Figure 1 - Environment](figures/dv_env.svg)

*Figure 1 - Environment: the DUT, the drivers that act on it, the passive monitor and checkers, and the verdict. Arrows show the direction of the signals. The legend at the bottom explains the colours; dashed parts touch signals inside the DUT.*

![Figure 2 - Testbench structure](figures/dv_structure.svg)

*Figure 2 - Testbench structure: the hierarchy below `tb_uart_top`, the DUT hierarchy, the place of the test layer and the scripts. The legend is at the bottom.*

All parts are in every run. A test selects only stimulus, the check points and the assertions that it must exercise. The clock period is 20 ns. The serial driver works in real time and is not aligned to the clock; when an edge would fall exactly on a clock edge, it moves by 1 ns (`verification/sim/env/tb_tasks.svh:81`).

### 4.2 Layers

| Layer | Contents | Changes when a new test is added? |
|---|---|---|
| Test | `tests/tNNN_*.svh`, one task per file | Yes, and one line for the include and one for the selection in `tests/all_tests.svh` |
| Scenario library | Shared tasks in `env/tb_tasks.svh` | Only for a new reusable action |
| Environment | Model, checkers, monitor | No |
| Interface and DUT wrapper | `tb_uart_top.sv` | No |

### 4.3 File map

| File | Lines | Role |
|---|---|---|
| `tb_uart_top.sv` | 90 | Top: clock, reset, DUT, metastability model, checker instances, verdict |
| `env/tb_tasks.svh` | 102 | Drivers, transmit monitor, check calls, wave window |
| `env/uart_ref_model.sv` | 147 | Cycle reference model and comparison SB-CYCLE |
| `env/apb_checker.sv` | 58 | 26 bus assertions |
| `env/uart_checker.sv` | 129 | 30 IP assertions and the coverage bins |
| `tests/all_tests.svh` | 26 | Includes all tests; selects one by number |
| `tests/wf_scenarios.svh` | 29 | 17 short scenarios for the figures of the HDS |
| `filelist_rtl.f` | 9 | RTL files |
| `filelist_tb.f` | 4 | Testbench files |
| `run.py` | 75 | Build, single run, regression, waves |
| `faults.py` | 40 | Fault check |
| `compare_waves.py` | 125 | Waveform comparison |
| `trace.py` | 52 | Tables 2.6, 9 and 10.1 of this document |
| `figures/make_figures.py` | 74 | Figures 1 and 2 |
| `tests/t001_reset.svh` to `tests/t018_random.svh` | 537 in total | One test per file |

### 4.4 Configuration

| Field, macro or define | Type and range | Default | Where it is set | Effect |
|---|---|---|---|---|
| `+TEST` | 1 to 18, 101 to 117 | 1 | `run.py` | Selects the test or the waveform scenario |
| `+SEED` | Integer | 1 | `run.py --seed` | Start value of all random numbers |
| `+META` | Flag | Off | `run.py --meta` | Turns on the metastability model |
| `+WAVE` | File name | Off | `run.py --waves` | Writes the wave window to a VCD file |
| `+LIMIT` | ns | 60000000 | Command line of `vvp` | Time limit of the run |
| `VLSIT_SYNTHESIS` | Define | Off | `run.py --regress` | Synthesis branch of the RTL |
| `OSS_CAD_SUITE` | Folder | `oss-cad-suite` in the home folder, then `PATH` | Environment variable | Location of the simulator |

### 4.5 Directory layout

```text
verification/sim/
  tb_uart_top.sv  run.py  faults.py  compare_waves.py  trace.py  filelist_*.f
  env/            drivers, model, checkers
  tests/          t001 to t018, wf_scenarios
  figures/        drawings of this document
  logs/           logs of the last regression and fault check
  logs_failed/    logs kept for the bug report
  waves/          one VCD per test
  waveforms_sim/  comparison with the HDS figures
  build/          compiled files, may be deleted
```

### 4.6 Interfaces and signals (R-298)

| Interface | Signals (name[width]) | Direction (from the DUT) | Clock | Reset | Protocol and revision | Driven by | Observed by |
|---|---|---|---|---|---|---|---|
| Clock and reset | i_clk_apb, i_rst_n_apb | in, in | i_clk_apb | i_rst_n_apb, active low | HDS sections 7.1, 7.3 | `tb_uart_top` | All checkers |
| APB request | i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr[15:0], i_apb_pwdata[31:0], i_apb_pstrb[3:0], i_apb_pprot[2:0] | in | i_clk_apb | i_rst_n_apb | APB4 as written in HDS section 6 | `xfer` | `apb_checker`, `uart_ref_model`, `uart_checker` |
| APB response | o_apb_pready, o_apb_prdata[31:0], o_apb_pslverr | out | i_clk_apb | i_rst_n_apb | As above | DUT | `xfer`, `apb_checker`, `uart_ref_model`, `uart_checker` |
| Serial receive | i_pad_uart_rx | in | Asynchronous | No reset; idle value 1 | 8N1 | `line`, `send` | `uart_ref_model` through `rx_resolved` |
| Serial transmit | o_pad_uart_tx | out | i_clk_apb | i_rst_n_apb | 8N1 | DUT | `tx_monitor`, `uart_ref_model`, `uart_checker` |
| Interrupt | o_int_uart | out | i_clk_apb | i_rst_n_apb | Level, HDS section 6.2 | DUT | `uart_ref_model`, `uart_checker`, tests |
| Internal signals | Listed at the instance `u_chk` | Read only | i_clk_apb | i_rst_n_apb | M01, M02 | DUT | `uart_checker` (`verification/sim/tb_uart_top.sv:29`) |

### 4.7 Build flow (R-299)

All commands run in `verification/sim/`. All paths in the filelists are relative to it.

| Configuration | Filelist(s) | Simulator | Command (from a clean checkout) | Output folder |
|---|---|---|---|---|
| Plain | `filelist_rtl.f`, `filelist_tb.f` | Icarus Verilog 14 | `python run.py` | `build/` |
| Metastable | Same | Icarus Verilog 14 | `python run.py --meta --seed 1` | `build/` |
| Plain, synthesis and metastable | Same | Icarus Verilog 14 | `python run.py --regress` | `logs/` |

Prerequisites: Python 3.12 or newer and OSS CAD Suite. Set `OSS_CAD_SUITE` when the suite is not in the home folder and not in `PATH`. On Windows, a very long path of the checkout can exceed the 260-character limit of the simulator.

---

## 5. Component description

### 5.1 tb_uart_top: top and verdict

`tb_uart_top.sv`

**Purpose.** Connects clock, reset, DUT, model and checkers, runs one test and gives the verdict.

**Parameters and defines.** The plusargs and the define of section 4.4.

**Ports or interface.** None: it is the simulation top.

**Clocks and reset.** Clock period 20 ns. The first reset lasts three clock edges.

**Behaviour.** It derives the seeds from `+SEED` and the test number, prints the branch in a `SIM-BRANCH` line, resets the DUT, calls the test, and then `finish_test` (`verification/sim/tb_uart_top.sv:48`) prints all counters and the result. The metastability model decides 1 ns before each rising edge. If the pin changed since the last edge, it keeps the old value for this edge with a chance of one half, never twice in a row (`verification/sim/tb_uart_top.sv:19`). It then forces `reg_sync_0` and releases it (`verification/sim/tb_uart_top.sv:20`).

**API (tasks, functions, knobs).**

| Call or knob | What it does |
|---|---|
| `need(n)` | Marks SVA n as required for this test |
| `needa(n)` | Marks bus assertion n as required |

**Internal diagram.** Not needed: Figure 2 shows its content.

**Observations that are not checks.** The number of late edges is printed and not judged.

**Limitations.** The model delays the first stage by at most one cycle and does not produce X or glitches.

### 5.2 tb_tasks: drivers, monitor and check calls

`env/tb_tasks.svh`

**Purpose.** Holds every action that a test may use.

**Parameters and defines.** Register addresses and control bits as local parameters.

**Ports or interface.** It is included in the top and drives its signals.

**Clocks and reset.** Bus actions start at a rising clock edge. Serial actions use real time.

**Behaviour.** `xfer` drives one bus transfer and returns data, error and the number of cycles. `tx_monitor` starts at a falling edge of the pin, samples each of the ten cells in every clock cycle, and counts a frame as bad when a cell changes in its middle, the start bit is not 0 or the stop bit is not 1 (`verification/sim/env/tb_tasks.svh:52`).

**API (tasks, functions, knobs).** See section 7.3.

**Internal diagram.** Not needed: the tasks are short and independent.

**Observations that are not checks.** `pad_edges`, `rx_edges` and `rcyc` count events. They matter only when a test uses them in `chk`.

**Limitations.** The bus driver always sends legal transfers apart from address and strobe, so it does not test a requester that breaks the protocol. The monitor is off (`mon_en` = 0) in parts of TEST-016 and TEST-018; the reference model still compares the pin there.

### 5.3 uart_ref_model: reference model

`env/uart_ref_model.sv`

**Purpose.** Predicts every DUT output in every cycle and counts differences.

**Parameters and defines.** None.

**Ports or interface.** All DUT inputs, all DUT outputs and `rx_resolved`, the pin value that the first synchronizer stage takes.

**Clocks and reset.** Works at the rising edge of `clk`; takes its reset values while `rst_n` is 0.

**Behaviour.** Compares first, then computes the next state: registers, bus answer, tick counter, transmitter, receiver, FIFOs as arrays with level counters, timeout and flags. Read data are compared when a read completes.

**API (tasks, functions, knobs).**

| Call or knob | What it does |
|---|---|
| `cycles`, `reads`, `bad` | Counters read by `finish_test` |

**Internal diagram.** Not needed: one process, and the blocks are those of the HDS block diagram.

**Observations that are not checks.** `cycles` and `reads`. TEST-018 checks `reads` against a minimum.

**Limitations.** It is written from the HDS by the author of the RTL. A wrong reading of the HDS can be in both.

### 5.4 apb_checker: bus assertions

`env/apb_checker.sv`

**Purpose.** Checks 26 rules of the register bus.

**Parameters and defines.** None.

**Ports or interface.** The APB signals, clock and reset.

**Clocks and reset.** Rising edge of `clk`; history is cleared by reset.

**Behaviour.** Rules 1 to 11 check the requester, that is the bus driver. Rules 12 to 26 check the DUT. Each rule has a hit counter and a fail counter.

**API (tasks, functions, knobs).**

| Call or knob | What it does |
|---|---|
| `hit[n]`, `bad[n]`, `nm[n]` | Counters and text of rule n |

**Internal diagram.** Not needed: a flat list of rules.

**Observations that are not checks.** None.

**Limitations.** The rules come from the HDS and were not compared with IHI 0024. Rules 14 to 19 describe the timing of this register block, not of APB in general.

### 5.5 uart_checker: IP assertions and coverage

`env/uart_checker.sv`

**Purpose.** Checks SVA-001 to SVA-030 and collects COV-001 to COV-006 and the collision bins.

**Parameters and defines.** None.

**Ports or interface.** The pins and the internal signals named in M01 and M02.

**Clocks and reset.** Rising edge of `clk`; off during reset, on again one cycle after release.

**Behaviour.** Stores the values of the previous edge and compares. SVA-003 and SVA-006 use their own frame generator and bit sampler.

**API (tasks, functions, knobs).**

| Call or knob | What it does |
|---|---|
| `hit[n]`, `bad[n]` | Counters of SVA n |
| `c1t` to `c6`, `col` | Coverage bins, printed in the `COVER` line |

**Internal diagram.** Not needed: a flat list of rules.

**Observations that are not checks.** The coverage bins do not change the verdict of a run.

**Limitations.** It uses names inside the DUT, so it must follow a renamed signal. It trusts internal signals such as `tick` and `line` as triggers.

### 5.6 run.py: build and regression

`run.py`

**Purpose.** Builds the testbench, runs tests in parallel, writes logs and the coverage summary.

**Parameters and defines.** `--test`, `--seed`, `--meta`, `--regress`, `--waves`, `--jobs`.

**Ports or interface.** Files of section 4.5.

**Clocks and reset.** Not applicable.

**Behaviour.** A run passes only when the simulator returns 0 and the log holds `RESULT: PASS` (`verification/sim/run.py:30`). `cover` merges the bins of all runs.

**API (tasks, functions, knobs).** See section 7.6.

**Internal diagram.** Not needed: a linear script.

**Observations that are not checks.** Coverage gaps are printed and do not fail the suite.

**Limitations.** Eight runs in parallel by default; a run is stopped after 600 s.

### 5.7 faults.py: fault check

`faults.py`

**Purpose.** Shows that each test can fail.

**Parameters and defines.** Test numbers as arguments; without arguments all 18.

**Ports or interface.** Reads `rtl/`, writes `logs/fault_summary.rpt` and `logs/fault_tNNN.log`.

**Clocks and reset.** Not applicable.

**Behaviour.** Copies the RTL to a temporary folder, plants one fault, runs the matching test and accepts the result only when the test fails at a check named in the table.

**API (tasks, functions, knobs).** The table `FAULTS` at the top of the file.

**Internal diagram.** Not needed: a linear script.

**Observations that are not checks.** Other checks that also failed are listed.

**Limitations.** One fault per test, chosen by the author. It is not a mutation score.

### 5.8 compare_waves.py: waveform comparison

`compare_waves.py`

**Purpose.** Compares the 17 figures of HDS section 10.3 with simulation dumps.

**Parameters and defines.** None.

**Ports or interface.** Reads `build/wf/`, writes `waveforms_sim/`.

**Clocks and reset.** Samples just before each rising clock edge.

**Behaviour.** Searches a window of the dump in which every signal has the value of the figure in every column.

**API (tasks, functions, knobs).** None.

**Internal diagram.** Not needed: a linear script.

**Observations that are not checks.** Cells marked x in a figure are not compared.

**Limitations.** Bit-level figures are compared at one sample per column.

---

## 6. Methodology and reuse design

### 6.1 Methodology

- Stimulus layering: `xfer` -> `wr`, `rd`, `put` -> `init`, `drain`, `tx_done` -> test.
- Directed, constrained-random and fault-injection mix: 16 directed or swept tests, TEST-017 with random phase and rate, TEST-018 with random traffic. Protocol errors are injected in TEST-009, TEST-010 and TEST-013.
- Reference model coupling: inside the simulation, every cycle.
- Formal share: none yet.
- Clocks, resets and reset in the middle of traffic: one clock; TEST-001 asserts reset during a transmit frame, a receive frame and a bus transfer.
- End of test: the test task returns; every wait is bounded by `die`; a global time limit applies.
- Error injection hooks: serial tasks with a free stop bit and bit time, and `xfer` with free strobe and address. The metastability model uses `force` on one flip-flop, because `m_vlsit_sync` has no hook (gap G5).

### 6.2 Reuse design (R-287)

| Mechanism | How it is used here |
|---|---|
| Parameterized interfaces and agents | Not applicable: one instance of each interface |
| Configuration object or macros (no hard-coded values in tests) | Plusargs and the arguments of `init` |
| Scenario API or sequence library | The tasks of section 7.3 |
| Overrides, callbacks or injectors for variants and error injection | Task arguments; `+META` |
| Passive mode for vertical reuse | `apb_checker` and `uart_ref_model` are passive modules with pin-level ports |
| Generators for repetitive files (R-276) | `trace.py`, `figures/make_figures.py` |

Reuse targets: a new testcase changes only the test layer; 40 lines or fewer for a typical test.

| Test | Environment change needed | Reason | Moved into |
|---|---|---|---|
| None | None | All 18 tests use the same build | Not applicable |

### 6.3 Coverage strategy (R-303)

| Metric | Kind | Target | Measured by | Merged over |
|---|---|---|---|---|
| Line, branch, condition, toggle | Code | No target: the user has not asked for it (R-047) | Not supported by Icarus Verilog | Not applicable |
| COV-001 to COV-006 | Functional bins of HDS section 15.3 | All reachable bins | `uart_checker`, `run.py` | All 90 runs |
| COL-001 to COL-012 without COL-011, which the HDS calls unreachable | Collision bins | See section 11 | `uart_checker` | All 90 runs |
| Assertion hits | Every antecedent reached | Each of 56 at least once; the required ones in every run | Hit counters | All 90 runs |
| Requirement coverage | Simulation requirements with a passing test | 100 % | `trace.py` | All 90 runs |

- Merge: `python run.py --regress` merges the `COVER` line of all logs into `logs/coverage_summary.rpt`.
- Exclusions and waivers: the user approves an exclusion; it is recorded in section 11. None is approved yet, and one is proposed there.
- Fast closure: the tests sweep an access over every cycle around a critical event. When a bin is missed, extend the sweep before adding random runs.

### 6.4 Regression and branches (R-304)

| Tier | Tests | Seeds per test | Time budget | When it runs |
|---|---|---|---|---|
| Quick | All 18, plain | 1, fixed | 3 minutes | Every RTL or testbench change |
| Full | All 18 in 5 runs | 1 plain, 1 synthesis, 3 metastable | 10 minutes; the last one took 3 minutes from the first to the last log | Before a delivery |
| Qualification | 18 faults | 1 | 3 minutes | After a change of a test or checker |

| Branch | Applies? | Command | Seeds | Defects it can expose |
|---|---|---|---|---|
| RTL | Yes | `python run.py` | 1 | Functional defects |
| Synthesis define | Yes | `python run.py --regress` | 1 | None today: no RTL file has code under `VLSIT_SYNTHESIS`, so it compiles the same logic |
| Netlist (synthesized or gate level) | No: no library is chosen (OI-006) | Not applicable | Not applicable | Synthesis mismatch, missing reset |
| Metastability (randomized synchronizer delay) | Yes, with a testbench model | `python run.py --regress` or `--meta` | 1, 2, 3 | Logic that depends on one arrival time |
| X-propagation or low power | No: one supply, no such tool | Not applicable | Not applicable | Not applicable |

---

## 7. How to write a test

### 7.1 File template

One file `tests/tNNN_name.svh` with one task `tNNN`. Add the include and the selection in `tests/all_tests.svh`. The fields Trace and Method of the existing headers hold what is called Oracle below.

```systemverilog
// Testcase : TEST-019 (short name)
// Purpose  : behaviour that is checked and why it matters
// Priority : high, medium or low - the effect of a missed defect
// Trace    : HDS version; requirement, OP and COL numbers
// Setup    : divisor, enables, thresholds
// Flow     : the sequence of actions
// Checks   : C1 first check | C2 second check | at least five
// Oracle   : HDS section that gives the expected values; SB-CYCLE runs in every test
// Defect   : the RTL defect that the test must find
// Replay   : python run.py --test 19 --seed 1
task t019;
  begin
    n_chk = 5; need(6);                 // number of check points, required assertions
    init(4, RXON, 4, 8, 0);             // divisor, control, thresholds, interrupt enables
    #3 send(8'h55, bt(4), 1); align;    // one frame on the receive pin
    rd(RXD); chk(1, rdata == 32'h155, "received byte");
    // further checks C2 to C5
  end
endtask
```

### 7.2 Build-time configuration

| Macro, define or plusarg | Where | Effect |
|---|---|---|
| `VLSIT_SYNTHESIS` | `run.py` | Synthesis branch |
| `+TEST`, `+SEED`, `+META`, `+WAVE`, `+LIMIT` | Command line of `vvp`, set by `run.py` | See section 4.4 |

### 7.3 Environment API

| Call | Purpose |
|---|---|
| `chk(n, cond, text)` | Check point Cn: counts it and prints the first five failures |
| `die(text)` | Ends the run as failed when a bounded wait expires |
| `wr(a, d)`, `rd(a)`, `xfer(w, a, d, strobe, prot)` | Bus access; results in `rdata`, `rerr`, `rcyc` |
| `init(div, ctrl, txthr, rxthr, en)` | Stops both engines, clears FIFOs and flags, applies the settings |
| `put(b)`, `tx_done(frames)`, `tx_match(from, n)` | Send a byte and store it as expected; wait for the end; compare monitored with expected bytes |
| `line(v, ns)`, `send(b, bit_ns, stop)`, `bt(div)` | Drive the receive pin; one frame; bit time in ns |
| `drain`, `align`, `clks(n)`, `rnd(lo, hi)` | Read all received bytes; go to a clock edge; wait; random number |
| `wave(on)` | Opens and closes the wave window |

### 7.4 Rules for a test

1. Every expected value is checked with `chk`. A printed value is not a check.
2. Expected values come from the HDS, never from a waveform of the DUT.
3. A test has at least five check points and sets `n_chk`. A check point that is never reached fails the run.
4. A test names with `need` every assertion that it is meant to exercise.
5. A test does not write into the DUT and does not drive a pin of the bus directly. TEST-001 is the exception: it drives the bus itself, because reset must interrupt a transfer.
6. Every wait has a limit.
7. Every random value comes from `$random(seed)` or `rnd`.
8. A new test gets one row in `faults.py`, one row in HDS section 15.2 and one in HDS section 19.

### 7.5 Worked example

TEST-010 combines false start rejection, the error flags, the status register and normal reception:

```systemverilog
// Testcase : TEST-010 (short low pulses)
// Priority : medium - noise on a loose cable
// Trace    : VLSIT_UART_HDS.md 0.1 (approved 2026-12-30): REQ-FUNC-008, REQ-FUNC-006, REQ-ERR-003; OP-009
// Setup    : CFG-BASE, 50 MHz, after reset. Receiver on, divisor 4.
// Flow     : low pulses of 1 to 7 ticks at random phases, then a good frame directly afterwards
// Method   : ref model compares every output in every cycle (SB-CYCLE); pin monitor and check points below
// Defect   : false start accepted, flag set by noise, receiver not ready for the real start bit
// Replay   : python run.py --test 10 --seed <n>     Waveform: waves/t010.vcd (window opened by wave(1))
// Checks   : C1 no byte | C2 no error flag | C3 the pulse was seen (busy) | C4 idle again | C5 good byte after the pulse | C6 a low time of 10 ticks is a start bit
task t010;
  integer p, r, seen; reg [7:0] g;
  begin
    n_chk = 6; need(9); need(6);
    for (r = 0; r < 6; r = r + 1) for (p = 1; p <= 7; p = p + 1) begin
      init(4, RXON, 4, 8, 0); g = $random(seed); if (r == 0 && p == 7) wave(1); #(rnd(1, 90) + 0.5);
      fork line(0, p * 80); begin seen = 0; repeat (70) begin align; if (`C.o_rx_busy) seen = 1; end end join_any
      pin_rx = 1; wait fork; align; if (p > 1) chk(3, seen, "pulse seen"); rd(STS); chk(1, rdata[12:8] == 0, "no byte"); chk(4, !rdata[17], "idle again"); rd(RAW); chk(2, rdata[4:3] == 0, "no error flag");
      if (r == 0 && p == 7) wave(0); #(rnd(1, 90) + 0.5); send(g, bt(4), 1); align; rd(RXD); chk(5, rdata == {24'd1, g}, "good byte after the pulse");
    end
    init(4, RXON, 4, 8, 0); #3; line(0, 800); pin_rx = 1; #(11 * bt(4)); align; rd(RXD); chk(6, rdata == 32'h1FF, "10 ticks low is a start bit, data all 1");
  end
endtask
```

### 7.6 Running a test

```powershell
python run.py --test 10 --seed 7
```

```powershell
python run.py --regress
```

`run.py` prints one line per run and `SUITE: PASS` or `SUITE: FAIL`. A single run writes `build/tNNN.log`, the regression writes `logs/`.

### 7.7 Review checklist for a new or changed test

| # | Question |
|---|---|
| 1 | Does the header state setup, flow, checks, defect and replay command? |
| 2 | Does every check point of the header have a `chk` call with the expected value? |
| 3 | Can each expected value be found in the HDS? |
| 4 | Does the test fail on its fault in `faults.py`, at the named check? |
| 5 | Does `need` list every assertion that the test is meant to exercise? |
| 6 | Is the test free of writes into the DUT? |
| 7 | Does the log show zero mismatches and a useful number of compared cycles and reads? |
| 8 | Does the test pass in the metastable runs with three seeds? |

### 7.8 Testcase structure, randomization and self-checking (R-300)

- Structure: reset by the top, `init`, stimulus, checks, return; the top adds the final checks and the verdict.
- Reusable sequences and tasks: section 7.3.
- Randomization and seeds: `+SEED` and the test number give the start value. The seed is printed in the `RESULT` line, and in the `SIM-BRANCH` line of a metastable run.
- Replay a seed: `python run.py --test 18 --seed 3`, with `--meta` for a metastable run.
- Self-checking: every comparison is made during the run. No test needs a look at a log or a waveform to pass.

---

## 8. How correctness is ensured

### 8.1 Oracles

| Oracle | Source of the expected behaviour | What it reads | What it detects | What it cannot detect |
|---|---|---|---|---|
| Reference model | HDS sections 9 to 12, M01 | Pins and `rx_resolved` | Any wrong output value or cycle | A mistake in the HDS or the same misreading in model and RTL |
| `tx_monitor` with `tx_match` | HDS section 9, bytes written by the test | `o_pad_uart_tx` | Wrong bit, order, length or shape of a frame | Anything while `mon_en` is 0 |
| Check points | Step description of each test | Bus reads, pins | Wrong software-visible result | What the author did not think of |
| `apb_checker` | HDS sections 6.2, 6.3, 11.4 | APB signals | Wrong handshake or error response | A difference between the HDS and IHI 0024 |
| `uart_checker` | HDS section 15.3 | Pins and internal signals | Wrong internal behavior close to its cause | A defect in a signal that it uses as its trigger, unless another oracle sees it |

### 8.2 Qualification of the oracles

| Oracle part | Qualification (without the DUT where possible) | Result and date |
|---|---|---|
| All tests | One planted RTL fault per test; the test must fail at its named check | 18 of 18 found, `logs/fault_summary.rpt`, 2026-12-30 |
| Reference model | Compared with the RTL in 90 runs; each planted fault caused a mismatch | 0 mismatches on the RTL, 2026-12-30 |
| `apb_checker` | The fault of TEST-013 made rules 17 and 19 fail | The other 24 rules have not been shown to fail |
| `uart_checker` | The faults made 14 of the 30 assertions fail, listed in `logs/fault_summary.rpt` | The other 16 have not been shown to fail |

### 8.3 Allowance rule

No allowance mechanism. Every finding in every test counts.

### 8.4 Pass rule

A run passes when all of these are true (`verification/sim/tb_uart_top.sv:68`): no assertion failed; every required assertion was active; every check point was reached and none failed; no wait expired; the reference model found no mismatch; no frame had a bad shape; and the test has at least five check points. `run.py` also needs exit code 0. The suite passes when all runs pass.

### 8.5 Evidence and reproducibility

`logs/` holds one log per run of the last regression, with branch, seed, all counters and the result. A new regression overwrites it. The logs do not hold the tool version or a hash of the RTL; the hash of the RTL is in `bug_report/vlsit_uart_rtl_generation.md`.

### 8.6 Fail-before / pass-after for bug fixes

No RTL bug has been found, so no fix has been tested. Section 8.2 uses planted faults instead. The two testbench defects are in the bug report as BUG-001 and BUG-002; the first failing logs of BUG-002 are in `logs_failed/`, those of BUG-001 were not kept.

### 8.7 Residual risk of the method

- One author wrote the RTL, the model, the assertions and the tests. This is the largest risk.
- The bus rules are only as good as the HDS.
- No code coverage shows whether RTL lines were never executed.
- Some critical coincidences were hit only a few times, for example SVA-021 (5 hits in 90 runs) and SVA-025 (10 hits).

### 8.8 Assertions and checkers (R-301)

| Checker (file) | Protocol or interface | Bind target | Parameters | Assertion IDs | Requirements | Reset and disable | Hit count method |
|---|---|---|---|---|---|---|---|
| `apb_checker` (`env/apb_checker.sv`) | APB | Instance `u_apb` in the top; the module has pin-level ports, so another simulator can bind it to `m_uart_top` | None | A-APB-1 to A-APB-26 | REQ-IF-001, REQ-ERR-004 | Off while `rst_n` is 0 | Counter per rule, printed at the end |
| `uart_checker` (`env/uart_checker.sv`) | IP behavior | Instance `u_chk` in the top with hierarchical connections, because Icarus Verilog 14 rejects `bind` with a syntax error | None | SVA-001 to SVA-030 | See section 2.6 | Off while `rst_n` is 0; on one cycle after release | Counter per SVA, printed at the end |

The checks are clocked `if` statements, not concurrent assertions, because Icarus Verilog has none. Unexercised checkers: a required assertion with zero hits fails the run. A test marks its required SVAs with `need`. Bus rules are required in every test except 16, 17, 18 and 23, which only some tests can reach (`verification/sim/tb_uart_top.sv:7`).

### 8.9 Scoreboard and reference model (R-302)

| Scoreboard or model | Transactions compared | Expected side (source) | Actual side (sample point) | Matching rule | End-of-test check | Error count read by the pass rule |
|---|---|---|---|---|---|---|
| SB-CYCLE | All DUT outputs; read data at read completion | `uart_ref_model` | DUT pins at the rising clock edge | Same cycle | `bad` is 0 | `u_ref.bad` |
| Transmit bytes | Frames on the pin | Bytes stored by `put` | `tx_monitor` | In order | Number of frames and `tx_match`, by check points of the tests that use it | `c_bad`, `shape_bad` |
| Receive bytes | Bytes read from `uart_rxdata` | Bytes sent by the test | `rd`, `drain` | In order | Number of bytes, by check points | `c_bad` |

---

## 9. Test inventory

<!-- TRACE tests -->
| Test | Scenario IDs | Purpose | Checks listed in the header | Requirements | Environment parts | Disturbance or injection | Waveform | Result and date |
|---|---|---|---|---|---|---|---|---|
| TEST-001 `tests/t001_reset.svh` | OP-019 | Reset during traffic; targets: a flip-flop without reset or with a wrong reset value | C1 to C7 (144 evaluations in the plain run); needs SVA-019, SVA-003, SVA-013, SVA-001 | REQ-FUNC-001, REQ-IF-001, REQ-RESET-001 | All (same build) | reset between clock edges; late synchronizer in the metastable runs | `waves/t001.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-002 `tests/t002_registers.svh` | None | Registers and status; targets: wrong address decode, wrong bit position, status sampled in the wrong cycle | C1 to C9 (255 evaluations in the plain run); needs SVA-001, SVA-016 | REQ-FUNC-002, REQ-IF-001, REQ-REG-001, REQ-REG-002 | All (same build) | None; late synchronizer in the metastable runs | `waves/t002.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-003 `tests/t003_tx_rates.svh` | OP-003 | Transmit rates; targets: divisor off by one, wrong bit order, wrong cell length, tick with divisor 0 | C1 to C6 (57 evaluations in the plain run); needs SVA-003, SVA-004, SVA-013 | REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-005, REQ-PERF-001 | All (same build) | None; late synchronizer in the metastable runs | `waves/t003.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-004 `tests/t004_tx_full.svh` | OP-001, OP-002, OP-004, COL-005, COL-012 | Transmit FIFO full; targets: write accepted on full, wrong acceptance when a byte leaves in the same cycle, gap between frames | C1 to C7 (297 evaluations in the plain run); needs SVA-001, SVA-002, SVA-004, SVA-030, SVA-024 | REQ-ERR-001, REQ-FUNC-002, REQ-FUNC-003, REQ-IF-001 | All (same build) | None; late synchronizer in the metastable runs | `waves/t004.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-005 `tests/t005_tx_disable.svh` | OP-005, COL-009 | Transmitter off in every position; targets: frame cut off, frame started after the switch, waiting bytes lost | C1 to C6 (312 evaluations in the plain run); needs SVA-005, SVA-028, SVA-003 | REQ-FUNC-001, REQ-FUNC-002, REQ-FUNC-004 | All (same build) | None; late synchronizer in the metastable runs | `waves/t005.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-006 `tests/t006_rx_bytes.svh` | OP-006, OP-010, OP-011, COL-001, COL-003 | Receive all bytes; targets: wrong bit order, lost byte, read that removes two bytes, stale data on empty | C1 to C6 (2353 evaluations in the plain run); needs SVA-006, SVA-010, SVA-011, SVA-020, SVA-022 | REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-009 | All (same build) | None; late synchronizer in the metastable runs | `waves/t006.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-007 `tests/t007_rx_tolerance.svh` | None | Receive rate tolerance; targets: wrong sample point, sample point that drifts, no new start detection right after the stop bit | C1 to C6 (222 evaluations in the plain run); needs SVA-006, SVA-013, SVA-010 | REQ-FUNC-006, REQ-INT-001, REQ-INT-002, REQ-PERF-002 | All (same build) | bit rate 3 % off; late synchronizer in the metastable runs | `waves/t007.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-008 `tests/t008_rx_overrun.svh` | OP-007, COL-002 | Receive overrun; targets: old byte overwritten, missing flag, wrong result when read and sample coincide | C1 to C7 (96 evaluations in the plain run); needs SVA-007, SVA-021, SVA-026 | REQ-ERR-002, REQ-FUNC-009, REQ-INT-001, REQ-INT-002 | All (same build) | None; late synchronizer in the metastable runs | `waves/t008.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-009 `tests/t009_framing_break.svh` | OP-008 | Framing error and break; targets: bad byte stored, flag set again and again in a break, receiver stuck after the break | C1 to C7 (262 evaluations in the plain run); needs SVA-008, SVA-006, SVA-013 | REQ-ERR-003, REQ-FUNC-007, REQ-INT-001, REQ-INT-002 | All (same build) | low stop bit, break; late synchronizer in the metastable runs | `waves/t009.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-010 `tests/t010_glitch.svh` | OP-009 | Short low pulses; targets: false start accepted, flag set by noise, receiver not ready for the real start bit | C1 to C6 (205 evaluations in the plain run); needs SVA-009, SVA-006 | REQ-ERR-003, REQ-FUNC-006, REQ-FUNC-008 | All (same build) | short low pulses; late synchronizer in the metastable runs | `waves/t010.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-011 `tests/t011_timeout.svh` | OP-012, COL-010 | Receive timeout; targets: wrong limit, counter not restarted, flag that cannot be cleared or comes back | C1 to C7 (81 evaluations in the plain run); needs SVA-012, SVA-029, SVA-016, SVA-017 | REQ-FUNC-010, REQ-FUNC-012, REQ-FUNC-013, REQ-INT-001, REQ-INT-002 | All (same build) | None; late synchronizer in the metastable runs | `waves/t011.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-012 `tests/t012_thresholds.svh` | OP-013, COL-007 | Threshold interrupts; targets: compare with the wrong sign or off by one, clear that wins over the event, mask that blocks the flag | C1 to C6 (1607 evaluations in the plain run); needs SVA-013, SVA-026, SVA-015 | REQ-FUNC-002, REQ-FUNC-011, REQ-INT-001, REQ-INT-002 | All (same build) | None; late synchronizer in the metastable runs | `waves/t012.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-013 `tests/t013_bus_error.svh` | OP-014 | Rejected bus accesses; targets: side effect of a rejected access, missing error, error that stays for the next access | C1 to C7 (540 evaluations in the plain run); needs SVA-014 | REQ-ERR-004, REQ-FUNC-009, REQ-IF-001, REQ-INT-001 | All (same build) | partial strobes, misaligned addresses; late synchronizer in the metastable runs | `waves/t013.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-014 `tests/t014_injection.svh` | OP-018, COL-011 | Interrupt injection; targets: injection by level instead of edge, wrong bit mapping, side effect on a FIFO | C1 to C6 (281 evaluations in the plain run); needs SVA-018, SVA-013, SVA-026 | REQ-INT-001, REQ-INT-002, REQ-INT-003 | All (same build) | interrupt injection register; late synchronizer in the metastable runs | `waves/t014.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-015 `tests/t015_loopback.svh` | None | Loopback; targets: pin not isolated, transmit pin active, loopback path inverted | C1 to C6 (261 evaluations in the plain run); needs SVA-015, SVA-006, SVA-010 | REQ-ERR-003, REQ-FUNC-001, REQ-FUNC-007, REQ-FUNC-011 | All (same build) | random activity on the receive pin; late synchronizer in the metastable runs | `waves/t015.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-016 `tests/t016_clear_disable.svh` | OP-016, OP-017, COL-004, COL-006, COL-008 | FIFO clear and receiver off; targets: wrong FIFO cleared, running frame damaged, false byte or flag after switching off | C1 to C7 (962 evaluations in the plain run); needs SVA-016, SVA-017, SVA-025, SVA-027, SVA-023 | REQ-ERR-002, REQ-FUNC-004, REQ-FUNC-012, REQ-FUNC-013 | All (same build) | None; late synchronizer in the metastable runs | `waves/t016.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-017 `tests/t017_async_pin.svh` | CDC-001 | Asynchronous receive pin; targets: logic before the synchronizer, dependence on one arrival time | C1 to C6 (305 evaluations in the plain run); needs SVA-006, SVA-010, SVA-004 | REQ-FUNC-003, REQ-FUNC-006, REQ-IF-002, REQ-PERF-002 | All (same build) | random edge phase and rate; late synchronizer in the metastable runs | `waves/t017.vcd` | pass, 5 of 5 runs, 2026-12-30 |
| TEST-018 `tests/t018_random.svh` | None | Random full duplex; targets: any interaction that the directed tests miss | C1 to C6 (1889 evaluations in the plain run); needs SVA-001, SVA-006, SVA-010, SVA-013, SVA-014, SVA-016, SVA-024 | REQ-ERR-001, REQ-ERR-002, REQ-FUNC-002, REQ-FUNC-007, REQ-FUNC-009, REQ-INT-001 | All (same build) | None; late synchronizer in the metastable runs | `waves/t018.vcd` | pass, 5 of 5 runs, 2026-12-30 |
<!-- TRACE END -->

---

## 10. Results

### 10.1 Summary

<!-- TRACE results -->
| Campaign | Date | Tests or rows | Pass | Fail | Not evidenced |
|---|---|---|---|---|---|
| plain, seed 1 (`logs/plain_seed1_tNNN.log`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| synthesis, seed 1 (`logs/synthesis_seed1_tNNN.log`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| metastable, seed 1 (`logs/metastable_seed1_tNNN.log`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| metastable, seed 2 (`logs/metastable_seed2_tNNN.log`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| metastable, seed 3 (`logs/metastable_seed3_tNNN.log`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| Fault check (`logs/fault_summary.rpt`) | 2026-12-30 | 18 | 18 | 0 | 0 |
| Waveform comparison (`waveforms_sim/waveform_compare.md`) | 2026-12-30 | 17 | 17 | 0 | 0 |
<!-- TRACE END -->

### 10.2 Failing tests

| Test | First failure line (`run.log:line`) | Checker | Triage status |
|---|---|---|---|
| None in the last regression | Not applicable | Not applicable | Not applicable |
| Earlier: TEST-016, metastable seed 1 | `verification/sim/logs_failed/bug002_t016_seed1.log:57` | SVA-023 never exercised | BUG-002, testbench defect, fixed; decision of the engineer pending |
| Earlier: TEST-006, metastable seed 2 | `verification/sim/logs_failed/bug002_t006_seed2.log:53` | SVA-020 never exercised | BUG-002 |
| Earlier: TEST-006, 016, 018, metastable | Log not kept | Check points on received bytes | BUG-001, testbench defect, fixed; decision of the engineer pending |

---

## 11. Coverage and assertion status

| Kind | Status | Evidence |
|---|---|---|
| Code coverage | Not measured, not requested | No output exists |
| Functional coverage | Implemented and measured, one empty bin | `logs/coverage_summary.rpt` |
| Assertions | 56 active, all hit, 0 failures | `logs/coverage_summary.rpt` |
| Requirement coverage | All 27 requirements with a simulation test pass; 4 have none by plan | Section 2.6 |

| Bin group | Content | Hit | Empty bins |
|---|---|---|---|
| COV-001 | transmit level | 17/17 | [] |
| COV-001 | receive level | 17/17 | [] |
| COV-002 | transmit push+pop | 2/3 | [0] |
| COV-002 | receive push+pop | 3/3 | [] |
| COV-003 | transmit states | 4/4 | [] |
| COV-003 | receive states | 5/5 | [] |
| COV-003 | transmit transitions | 5/5 | [] |
| COV-003 | receive transitions | 8/8 | [] |
| COV-004 | set | 5/5 | [] |
| COV-004 | masked | 5/5 | [] |
| COV-004 | cleared | 5/5 | [] |
| COV-004 | injected | 5/5 | [] |
| COV-005 | event and clear | 5/5 | [] |
| COV-006 | divisors | 7/7 | [] |
| COL-001 to COL-012 |  | 11/11 | [] |

The empty bin of COV-002 is a push and a pop of the transmit FIFO at level 0. The transmitter takes a byte only when the FIFO is not empty (`rtl/m_uart_core.sv:167`), so the case cannot occur. The HDS asks for the reachable cases only. The user has not yet approved this exclusion.

---

## 12. Known gaps and inconsistencies

### 12.1 Inconsistencies between files

Compared: HDS sections 15 and 19, the test files, `run.py` and the logs.

1. HDS section 19 pairs SVA-020 with TEST-018. The plain run of TEST-018 never reaches SVA-020, and the metastable runs reach it 1 to 3 times. TEST-006 reaches it in every run and requires it (`verification/sim/tests/t006_rx_bytes.svh:14`, `verification/sim/logs/plain_seed1_t018.log`). The requirement is covered; the HDS row should name TEST-006.
2. HDS section 15.3 asks for a "bound SVA file". The testbench has a checker module with hierarchical connections (`verification/sim/tb_uart_top.sv:29`).
3. HDS section 15.2 asks for a metastability model in the synchronizer for TEST-017. The model is in the testbench (`verification/sim/tb_uart_top.sv:20`).
4. The test headers have no Purpose and Oracle fields; Priority, Method and Trace hold this information (`verification/sim/tests/t010_glitch.svh:6`).
5. The first comment of `env/tb_tasks.svh` says that a test never drives a pin directly. TEST-001 drives the bus, and some receive tests set `pin_rx` back to 1. TEST-010 and TEST-011 also read a signal inside the DUT (`verification/sim/tests/t010_glitch.svh:16`).

### 12.2 Gaps of the method

| # | Gap | Effect |
|---|---|---|
| G1 | RTL, model and tests have the same author, who knew the RTL (R-023) | The same misreading of the HDS can stay hidden |
| G2 | Bus rules not compared with Arm IHI 0024 (OI-001) | An APB protocol error in the HDS stays hidden |
| G3 | No code coverage | Unexecuted RTL is not visible |
| G4 | Formal proof and CDC tool run of HDS section 15.4 not done | Rare state sequences and an unexpected crossing are not excluded |
| G5 | `m_vlsit_sync` has no metastability model (OI-011); the testbench uses `force` | The model works only in this testbench |
| G6 | No netlist simulation in this testbench | Synthesis mismatch not covered here |
| G7 | One seed for the plain branch; most tests are directed | Little random variety |
| G8 | No engineer has reviewed the tests and waveforms (R-097) | The tests are not accepted yet |
| G9 | No design issue of this document before the testbench was built | The method was not reviewed before the work |
| G10 | Only 14 of 30 SVAs and 2 of 26 bus rules were shown to fail | A wrongly written assertion could pass always |

---

## 13. Risks, open questions and recommendations

| Item | Risk, question or recommendation | Options | Owner |
|---|---|---|---|
| 1 | Independent review of model and tests against the HDS (G1, G8) | Another engineer; or a new session that sees only the HDS | User |
| 2 | Supply IHI 0024 and compare the bus rules (G2) | Provide the document; or accept the risk in writing | User |
| 3 | Code coverage (G3) | None; line coverage with Verilator, which needs a C++ compiler; a commercial simulator | User |
| 4 | Formal proof of the FIFO and both state machines (G4) | Not done; or with the tools of OSS CAD Suite | User |
| 5 | Environment option: closed, option A chosen on 2026-12-30 (section 3.4) | None | Closed |
| 6 | Decide BUG-001 and BUG-002 and the exclusion of section 11 | Accept; request more information | User |
| 7 | More seeds for TEST-018 (G7) | Ten seeds per delivery | Verification |
| 8 | One planted fault per assertion (G10) | Extend `faults.py` | Verification |

---

## 14. Approval

| Issue | Version | Reviewer (name, role) | Date | Disposition | Comments |
|---|---|---|---|---|---|
| as-built | 0.1 | Pending | Pending | Pending | No review yet |

---

## Appendix A - Reproduction

Run in `verification/sim/`:

```powershell
python run.py --regress
```

```powershell
python faults.py
```

```powershell
python run.py --waves
```

```powershell
python compare_waves.py
```

```powershell
python trace.py --write
```
