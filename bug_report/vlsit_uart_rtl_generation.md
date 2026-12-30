# uart - Bug Report - rtl_generation

| Item | Value |
|---|---|
| Document | `bug_report/vlsit_uart_rtl_generation.md` |
| IP | uart |
| Top module and RTL baseline | m_uart_top, SHA-256 of all .sv files in sorted order starts with 7f04d2a088e9bcbf |
| Version | 0.1 |
| Date | 2026-12-30 |
| Author | AI agent, Claude Opus 5.6 |
| Evidence documents | verification/sim/logs, VLSIT_UART_HDS/VLSIT_UART_HDS.md |

**How to read this report.** It holds the bugs found by the step `rtl_generation`. Each bug has one table and appears in no other step report. The overall report in the `spec/` folder lists the bugs of all steps with their history. The author fills the analysis rows, writes `Pending` in `Engineer Confirmation` and leaves `Engineer`, `Date` and `Resolution` empty; only the engineer who decides fills them.

Allowed `Engineer Confirmation` values: `Pending` (author), `Fix RTL`, `Fix SDC`, `Fix setup`, `Update document`, `Waive`, `Need more info`.

Allowed `Classification` values: `RTL defect`, `Specification defect`, `Specification ambiguity`, `Constraint defect`, `Testbench defect`, `Tool or flow issue`, `Not a defect`.

Allowed `Status` values: `Open`, `Fixed - awaiting regression`, `Closed`.

## 1. Index

| Bug ID | Title | Severity | Classification | Proposed action | Engineer Confirmation | Status |
|---|---|---|---|---|---|---|
| BUG-001 | Testbench synchronizer delay lasts several cycles | Low | Testbench defect | Fix setup | Pending | Fixed - awaiting regression |
| BUG-002 | Timing sweep too short for the delayed synchronizer runs | Low | Testbench defect | Fix setup | Pending | Fixed - awaiting regression |

## 2. Summary

| Item | Count |
|---|---|
| Bugs | 2 |
| Critical | 0 |
| High | 0 |
| Medium | 0 |
| Low | 2 |
| Pending confirmation | 2 |
| Engineer confirmed | 0 |
| Closed | 0 |

## 3. Bugs

### BUG-001 Testbench synchronizer delay lasts several cycles

| Field | Value |
|---|---|
| ID | BUG-001 |
| Title | Testbench synchronizer delay lasts several cycles |
| Source ID | none |
| Found on | 2026-12-30 |
| Level | system |
| Found by | check points T006.C1, T006.C2, T016.C6 in the metastable runs |
| Testcase | TEST-006, TEST-016, TEST-018 with +META |
| Seed | TEST-006: 1, 2, 3; TEST-016: 1, 3; TEST-018: 2 |
| Log | not kept: the logs of the failing regression were replaced by the rerun after the fix |
| Reproduction | restore the old line 19 of `verification/sim/tb_uart_top.sv` (without `was_late`), then `python run.py --test 6 --meta` |
| Symptom | Received bytes missing or wrong at divisor 1; the reference model, which uses the same delayed pin, showed no mismatch |
| Expected | The first synchronizer stage may take a changed input one clock cycle late (specification section 7.2, TEST-017), not later |
| Root-cause analysis | `verification/sim/tb_uart_top.sv:19` drew a new random value in every cycle in which the pin still differed, so the delay could repeat without limit. At divisor 1 seven cycles are almost half a bit, so the receiver sampled the wrong bit |
| Evidence | A probe printed 7 late cycles in a row several times in each failing run |
| Classification | Testbench defect |
| Confidence | FACT (shown by a run) |
| Severity | Low: false failures in the metastable runs; no effect on the RTL |
| Proposed action | Fix setup: `was_late` in `verification/sim/tb_uart_top.sv` forbids two late cycles in a row; the metastable regression shows the result |
| Conclusion | The delay model of the testbench was wrong. The RTL was not changed. The author made this testbench fix before an engineer decision, because the cause was clear |
| Engineer Confirmation | Pending |
| Engineer |  |
| Date |  |
| Resolution |  |
| Status | Fixed - awaiting regression |

### BUG-002 Timing sweep too short for the delayed synchronizer runs

| Field | Value |
|---|---|
| ID | BUG-002 |
| Title | Timing sweep too short for the delayed synchronizer runs |
| Source ID | none |
| Found on | 2026-12-30 |
| Level | system |
| Found by | SVA-020 and SVA-023 reported as never exercised |
| Testcase | TEST-006, TEST-016 with +META |
| Seed | TEST-006: 2; TEST-016: 1 |
| Log | `verification/sim/logs_failed/bug002_t016_seed1.log:57`, `verification/sim/logs_failed/bug002_t006_seed2.log:53` |
| Reproduction | change the sweep counts 128 in `tests/t006_rx_bytes.svh` and 192 in `t016_clear_disable.svh` back to 16 and 24, then run with `--meta` |
| Symptom | No check failed, but one required assertion was never active, so the run failed |
| Expected | Every required assertion is active at least once in every run (R-025) |
| Root-cause analysis | `verification/sim/tests/t006_rx_bytes.svh:21`, `verification/sim/tests/t016_clear_disable.svh:25`: each test swept a register access once over the cycles around the stop sample. Exactly one step hits the needed cycle. The random synchronizer delay can move the stop sample by one cycle, so the single hit can be missed |
| Evidence | The two logs: 0 hits, 0 mismatches. The plain runs had only 1 hit each |
| Classification | Testbench defect |
| Confidence | INFERENCE (reasoned from the hit counts; supported by the rerun) |
| Severity | Low: a stimulus gap; no effect on the RTL |
| Proposed action | Fix setup: run each sweep eight times; the assertions stay required |
| Conclusion | The stimulus was too thin. The RTL was not changed. The author made this testbench fix before an engineer decision, because the cause was clear |
| Engineer Confirmation | Pending |
| Engineer |  |
| Date |  |
| Resolution |  |
| Status | Fixed - awaiting regression |

## 4. Closing rules

- `Fix RTL`: the bug closes when the Resolution names the commit and the run IDs of the test failing before and passing after the fix.
- `Fix SDC`, `Fix setup`: the bug closes when the Resolution names the commit and the run or report that is clean after the change.
- `Update document`: the bug closes when the Resolution names the document and its new revision.
- `Waive`: the bug closes when the Resolution names the waiver ID with its reason, risk and the condition that would reopen it.
- `Need more info`: the bug stays open; the Resolution states the question and to whom it was asked.
