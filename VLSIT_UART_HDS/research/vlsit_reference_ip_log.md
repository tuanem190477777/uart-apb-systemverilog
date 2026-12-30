# Reference IP research log: UART

Date: 2026-12-30. Tool: `scripts/vlsit_ip_search.py` of the skill `vlsit-asic-ip-microspec`, followed by manual reading of README files and repository trees. Rule R-010: a reference needs silicon or FPGA evidence, verification evidence and a licence. No RTL was downloaded and no code was copied.

## Queries

| Query | Source | Result |
|---|---|---|
| `apb uart` | GitHub | 10 candidates |
| `uart 16550 verilog` | GitHub | Failed: HTTP 403, rate limit without a token. Not repeated |
| `uart fifo` | Gitee | 0 candidates |

The automatic verdicts of the search tool were not reliable, so each decision below rests on the README and the repository tree.

## Candidates

| Candidate | Evidence found | Licence | Decision |
|---|---|---|---|
| [lowRISC OpenTitan UART](https://github.com/lowRISC/opentitan/tree/master/hw/ip/uart) | README: part of the Earl Grey chip, version 1.0.0 taped out; design stage D2S, verification stage V2S | Apache-2.0 | USED for ideas |
| Divyajyotipatra10/APB_UART_SLAVE | Simulation script and elaborated design only; no board evidence | MIT | EXCLUDED: no silicon or FPGA evidence |
| zlsjtj/apb-uart-fifo-uvm (Chinese documents) | UVM testbench; its documents say that it is not production IP and has no board demonstration | MIT | EXCLUDED: no silicon or FPGA evidence. Read for the lesson below |
| RoaLogic/apb4_uart16550 | No FPGA or tapeout evidence in the README or the tree | BSD-2-Clause | EXCLUDED: evidence missing |
| pulp-platform/apb_uart_sv | No testbench in the tree | GitHub shows no recognized licence | EXCLUDED: verification evidence and licence unclear |
| Ammar-Wahidi/NPU | Not a UART IP; README not read | Not checked | EXCLUDED: other function |
| Other results without a licence | Not studied | None | EXCLUDED: no licence |

## Findings that shaped the specification

| Finding | Source | Used in |
|---|---|---|
| 16 times oversampling, start bit check after half a bit, one sample near the bit centre | OpenTitan UART | REQ-FUNC-006, REQ-FUNC-008 |
| The sampling point allows about 8/144 = 5.5 % rate difference in theory | OpenTitan UART | REQ-PERF-002; section 9 has the own calculation for this design |
| FIFO level interrupts are level conditions; a new byte is dropped when the receive FIFO is full | OpenTitan UART | REQ-INT-001, REQ-ERR-002 (the user confirmed the drop rule) |
| A receive timeout tells software about bytes below the threshold | OpenTitan UART | REQ-FUNC-010 |
| An empty transmit FIFO does not mean that the line is idle; the busy flag must last to the end of the stop bit | zlsjtj/apb-uart-fifo-uvm, transmit completion test case | Section 5.3, `uart_sts.tx_busy` |

## Chinese-language source: summary

zlsjtj/apb-uart-fifo-uvm (quick start page and transmit completion test case were read). Architecture: APB registers, two FIFOs, transmitter and receiver without 16 times oversampling. Verification: UVM environment in simulation. Silicon evidence: none. Confidence: low for silicon, medium for the verification lesson.

## Not done

- The second GitHub query failed and was not repeated; 16550-type cores are covered only by the first query.
- OpenCores was not searched, because a download needs the user's approval.
- No simulation of a reference IP was run.
