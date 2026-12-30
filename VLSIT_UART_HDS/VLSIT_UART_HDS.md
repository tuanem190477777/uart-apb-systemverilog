---
document_type: asic_ip_design_specification
document_id: "VLSIT-UART-SPEC"
title: "UART Design Specification"
ip_name: "m_uart_top"
version: "0.1"
status: "Draft"
language: "SystemVerilog IEEE 1800-2017"
rtl_rules: "VLSIT_RTL_Design_Rule.md"
csr_spec: "VLSIT_UART_CSR.xlsx"
---

# UART Design Specification

> **Purpose:** Normative design contract for architecture, RTL, verification, DFT and physical integration of the VLSIT UART (Universal Asynchronous Receiver/Transmitter), a debug port for a microcontroller.
>
> Requirement terms: **shall** = mandatory and testable; **should** = recommended; **may** = optional. Section 20 holds every assumption and every open item.

## Document map

1. [Purpose, scope, and product context](#1-purpose-scope-and-product-context)
2. [Normative references and precedence](#2-normative-references-and-precedence)
3. [Requirements and traceability](#3-requirements-and-traceability)
4. [Features and configurations](#4-features-and-configurations)
5. [Architecture](#5-architecture)
6. [External interfaces and ports](#6-external-interfaces-and-ports)
7. [Clock, reset, and power](#7-clock-reset-and-power)
8. [Parameters and elaboration configurations](#8-parameters-and-elaboration-configurations)
9. [Data representation and arithmetic](#9-data-representation-and-arithmetic)
10. [Detailed functional behavior](#10-detailed-functional-behavior)
11. [Register and programming model (CSR from workbook)](#11-register-and-programming-model)
12. [Error handling and recovery](#12-error-handling-and-recovery)
13. [Performance, power, and area](#13-performance-power-and-area)
14. [RTL implementation contract](#14-rtl-implementation-contract)
15. [Verification specification](#15-verification-specification)
16. [DFT and testability](#16-dft-and-testability)
17. [Physical design and timing integration](#17-physical-design-and-timing-integration)
18. [Security, safety, and reliability](#18-security-safety-and-reliability)
19. [Requirement-to-verification traceability](#19-requirement-to-verification-traceability)
20. [Assumptions, dependencies, and decisions](#20-assumptions-dependencies-and-decisions)
21. [Glossary](#21-glossary)
22. [References used to shape this template](#22-references-used-to-shape-this-template)

## 1. Purpose, scope, and product context

### 1.1 Purpose and scope

This IP connects a microcontroller bus to a serial line. Software writes bytes to a register and the IP sends them as serial frames; the IP receives serial frames and software reads the bytes from a register. The main use is the debug port of a microcontroller: the chip prints its boot log and an engineer types commands on a PC terminal.

**Included:** 8N1 transmit and receive (8 data bits, no parity, 1 stop bit), a 16-byte transmit FIFO, a 16-byte receive FIFO, a programmable baud rate, five interrupt events with one interrupt output, a loopback self-test, an APB4 register interface, and the register workbook.

**Excluded:** parity, 9-bit data, two stop bits, automatic baud detection, hardware flow control (RTS and CTS), IrDA, RS-485 direction control, Direct Memory Access (DMA) requests, wake-up from sleep, and the pad cells. The SoC owns the pads, the pull-up of the receive pin, the reset synchronizer and the interrupt controller.

### 1.2 Deployment assumptions

| Item | Specification |
|---|---|
| Target SoC / product class | Microcontroller with an APB4 peripheral bus, used on a development board with a USB-UART bridge (user, 2026-12-30) |
| Technology / library assumptions | No technology chosen; depth is given in FO4 delays (OI-006) |
| Operating modes and workload | Boot log at 115200 baud, about 11.5 kB/s at most; typed commands at a few bytes per second |
| Security / privilege context | No protection check inside the IP: `i_protect_en` is tied to 0 (ASM-013). The SoC decides who can reach the address range |
| External dependencies | APB4 requester, 50 MHz clock, synchronized reset release, interrupt controller, pads, library modules `m_vlsit_sync` and `m_vlsit_tie` |

### 1.3 Feature summary

| Feature ID | Feature | Required / optional | Configuration condition | Requirements |
|---|---|---|---|---|
| FEAT-001 | Serial 8N1 transmit and receive, 9600 to 115200 baud | Required | Always present | REQ-FUNC-001, REQ-FUNC-005, REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-PERF-001, REQ-PERF-002, REQ-IF-002 |
| FEAT-002 | 16-byte transmit FIFO | Required | Always present | REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-012, REQ-ERR-001 |
| FEAT-003 | 16-byte receive FIFO with threshold and timeout | Required | Always present | REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-012, REQ-FUNC-013 |
| FEAT-004 | One interrupt output with five maskable events | Required | Always present | REQ-INT-001, REQ-INT-002, REQ-INT-003 |
| FEAT-005 | Overrun and framing error detection | Required | Always present | REQ-ERR-002, REQ-ERR-003 |
| FEAT-006 | Loopback self-test | Required | Always present | REQ-FUNC-011 |
| FEAT-007 | APB4 register interface with version register | Required | Always present | REQ-IF-001, REQ-REG-001, REQ-REG-002, REQ-ERR-004 |

### 1.4 Real-world applications of the features

| Feature ID | Real-world application (named system, example product) | What the application needs from the feature | Typical values | Consequence if missing or wrong | Requirements | Source |
|---|---|---|---|---|---|---|
| FEAT-001 | Debug console of a microcontroller development board that reaches a PC through a USB-UART bridge chip, for example FT232R or CP2102N | A bit rate that both sides accept without a shared clock | 9600 to 115200 baud; bit time 8.68 us at 115200; IP rate error 0.47 % | The PC terminal shows wrong characters or nothing | REQ-FUNC-001, REQ-FUNC-005, REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-PERF-001, REQ-PERF-002, REQ-IF-002 | User, 2026-12-30 |
| FEAT-002 | Boot log printed by the boot loader of the same development board | Software writes a burst and continues while the line sends it | 16 bytes = 1.39 ms of line time at 115200 baud | The CPU waits 86.8 us for every character and the boot takes longer | REQ-FUNC-002, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-012, REQ-ERR-001 | User, 2026-12-30; buffer size from the user |
| FEAT-003 | Command line on the development board: an engineer types or pastes a command in a PC terminal program | Buffer for a pasted burst while the CPU runs another interrupt | Threshold 8 bytes leaves 8 free places = 0.69 ms at 115200 baud; timeout 40 bit times = 0.35 ms | Characters of a pasted command disappear, or a short command waits in the FIFO and gets no answer | REQ-FUNC-009, REQ-FUNC-010, REQ-FUNC-012, REQ-FUNC-013 | User, 2026-12-30; ASM-006 |
| FEAT-004 | Firmware of the development board that blinks an LED and reads sensors while the command line stays active | The CPU gets a call only when there is work | At 115200 baud about 1440 calls per second with threshold 8 instead of 11520 with one call per byte | The CPU must poll the port and loses time for the application | REQ-INT-001, REQ-INT-002, REQ-INT-003 | User, 2026-12-30 |
| FEAT-005 | Command line over a loose jumper wire, or with a PC terminal set to a different baud rate | Software can tell a line fault from a wrong command | One flag per error; total rate mismatch above about 5 % causes framing errors | The firmware executes a damaged command, or the user cannot find the cause | REQ-ERR-002, REQ-ERR-003 | User, 2026-12-30 |
| FEAT-006 | Factory test of the development board and first software test of a new chip | A test of the UART without a cable or a PC | 256 byte values at 115200 baud take 22.2 ms | A fault in the chip cannot be separated from a fault of the cable or the bridge chip | REQ-FUNC-011 | User, 2026-12-30 |
| FEAT-007 | Driver library of the microcontroller, which one firmware image uses on several chip versions | The driver reads the version and uses the same register names | Version 1.0; 3 clock cycles = 60 ns for each access at 50 MHz | A driver for another version writes wrong registers | REQ-IF-001, REQ-REG-001, REQ-REG-002, REQ-ERR-004 | User, 2026-12-30; ASM-010 |

## 2. Normative references and precedence

### 2.1 Normative references

| Ref ID | Document and revision | Applicable clauses | Authority / notes |
|---|---|---|---|
| REF-001 | AMBA APB Protocol Specification, Arm IHI 0024 (revision to be chosen when the document is supplied) | APB4 transfers, PSTRB, PPROT, PSLVERR | Protocol authority. **The document was not available**; every APB statement here comes from REF-005 and REF-007 and is open in OI-001 |
| REF-002 | User requirements and answers, 2026-12-30 | All | Product behavior |
| REF-003 | VLSIT RTL Design Rules v2, `VLSIT_RTL_Design_Rule.md` (folder `reference/templates` of the skill `vlsit-asic-ip-microspec`) | All applicable rules; section 2 for names | Mandatory RTL coding, hierarchy, reset, CDC and naming baseline |
| REF-004 | IEEE 1800-2017 SystemVerilog | Synthesizable subset | Subject to REF-003 |
| REF-005 | `VLSIT_UART_CSR.xlsx`, sheet `CSR`, made from the VLSIT CSR Specification Template workbook | Configuration and register definition | Sole authority for registers, fields, access types, offsets and reset values (section 11) |
| REF-006 | Reference IP log, [research/vlsit_reference_ip_log.md](research/vlsit_reference_ip_log.md) | OpenTitan UART entry | Informative: ideas only, no code copied |
| REF-007 | APB-CSR-Generator, `spec/CSR_Generator_Specification.md`, version 3.6 (`https://github.com/nguyenquanicd/APB-CSR-Generator`) | Register module timing, errors, event sideband | Behavior of the generated register module |

### 2.2 Source-of-truth and conflict handling

1. The selected external protocol revision defines protocol behavior for the declared interface profile.
2. Approved product requirements and decisions define product-specific behavior.
3. This specification defines the IP contract and shall remain consistent with the selected protocol and the VLSIT RTL Design Rules v2.
4. REF-003 is the mandatory RTL coding, hierarchy, reset, CDC, and naming baseline. If a proposed requirement conflicts with it, revise the specification requirement or choose a compliant implementation; do not create a local RTL exception.
5. REF-005 is the only place where CSRs are specified. Do not declare registers, fields, offsets, access types, or reset values in this specification.
6. Record the exact protocol revision, role, and optional-signal configuration. Do not include protocol signals absent from the selected revision/profile.
7. Resolve conflicts through an explicit product decision; do not guess or weaken a requirement.

**Naming rule:** the default naming rule of vlsit-rtl-generator, `VLSIT_RTL_Design_Rule.md` v2, section 2; path `reference/templates/VLSIT_RTL_Design_Rule.md` in the skill `vlsit-asic-ip-microspec`; version 2 (rule R-026; named in the user's task).

### 2.3 Compliance declaration

| Standard | Revision / profile | Role implemented | Options | Deviations |
|---|---|---|---|---|
| AMBA APB | APB4, 32-bit data, 16-bit address | Completer | PSTRB, PPROT and PSLVERR ports present; PPROT not checked | Not claimed before OI-001 is closed; a partial-strobe write is rejected with an error (REF-005 tool limit) |
| UART line format | 8N1, no formal standard | Transmitter and receiver | Loopback | None: format defined in section 9 |

## 3. Requirements and traceability

| ID | Requirement using shall/should/may | Source | Applies to | Verification method |
|---|---|---|---|---|
| REQ-FUNC-001 | The transmitter shall send each byte as one 8N1 frame on `o_pad_uart_tx`: one start bit at 0, eight data bits with the least significant bit first, one stop bit at 1, each bit lasting 16 baud ticks. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-FUNC-002 | A full-word write to `uart_txdata` while the transmit FIFO holds fewer than 16 bytes shall append the byte to the FIFO, and the transmitter shall send bytes in the order in which they were written. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-FUNC-003 | When `uart_ctrl.tx_en` is 1 and the transmit FIFO is not empty at the end of a stop bit, the start bit of the next frame shall follow without an idle bit. | ASM-001 | All configurations | Simulation, assertion |
| REQ-FUNC-004 | When software writes 0 to `uart_ctrl.tx_en` during a frame, the transmitter shall finish that frame, start no further frame and keep the bytes that wait in the transmit FIFO. | ASM-002 | All configurations | Simulation, assertion |
| REQ-FUNC-005 | While `uart_baud.div` is not 0 and the transmitter or the receiver is enabled or a frame is being sent, the baud generator shall give one tick of one clock cycle every `uart_baud.div` cycles of `i_clk_apb`; with `uart_baud.div` equal to 0 it shall give no tick. | ASM-003 | All configurations | Simulation, assertion |
| REQ-FUNC-006 | The receiver shall confirm the start bit 8 ticks after it detects a low line and shall sample every following bit once, 16 ticks after the previous sample. | ASM-004; idea from the reference IP in REF-006 | All configurations | Simulation, assertion |
| REQ-FUNC-007 | When the stop bit is sampled at 1 and the receive FIFO holds fewer than 16 bytes, the receiver shall append the received byte to the receive FIFO. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-FUNC-008 | When the line is high at the start bit confirmation, the receiver shall return to idle without storing a byte and without setting an event flag. | ASM-004 | All configurations | Simulation, assertion |
| REQ-FUNC-009 | A read of `uart_rxdata` shall return the oldest received byte with `uart_rxdata.valid` = 1 and remove that byte from the receive FIFO; a read while the FIFO is empty shall return `uart_rxdata.data` = 0 and `uart_rxdata.valid` = 0 and change nothing. | ASM-005 | All configurations | Simulation, assertion |
| REQ-FUNC-010 | When the receive FIFO is not empty and neither a new byte is stored nor a byte is read for 640 ticks (40 bit times), the receiver shall raise the receive timeout condition and hold it until a byte is stored, a byte is read, the FIFO is cleared or the receiver is disabled. | User, 2026-12-30; length ASM-006 | All configurations | Simulation, assertion |
| REQ-FUNC-011 | While `uart_ctrl.loopback_en` is 1, the receiver shall take its line from the transmitter, `o_pad_uart_tx` shall stay at 1 and `i_pad_uart_rx` shall have no effect. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-FUNC-012 | A write of 1 to `uart_cmd.tx_clear` or `uart_cmd.rx_clear` shall empty the addressed FIFO and the command field shall return to 0 by itself. | ASM-007 | All configurations | Simulation, assertion |
| REQ-FUNC-013 | When software writes 0 to `uart_ctrl.rx_en`, the receiver shall drop a partly received frame without storing a byte and without setting an error flag, and shall keep the bytes in the receive FIFO. | ASM-008 | All configurations | Simulation, assertion |
| REQ-ERR-001 | A write to `uart_txdata` while the transmit FIFO holds 16 bytes shall be dropped without a bus error and without changing the stored bytes. | ASM-009 | All configurations | Simulation, assertion |
| REQ-ERR-002 | When a good frame ends while the receive FIFO holds 16 bytes, the receiver shall drop the new byte, keep the 16 stored bytes and set `uart_irq_raw.rxlost`. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-ERR-003 | When the stop bit is sampled at 0, the receiver shall drop the byte, set `uart_irq_raw.frmerr` once and wait for a high line before it accepts a new start bit. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-ERR-004 | A write with a partial strobe or an access to a misaligned address shall end with `o_apb_pslverr` = 1 and shall change no register, FIFO or event flag. | REF-005; ASM-010 | All configurations | Simulation, assertion |
| REQ-INT-001 | The fields of `uart_irq_raw` shall be set by their events (receive threshold, receive timeout, transmit threshold, overrun, framing error) and shall be cleared by a software write of 1, and an event in the same cycle as the clear shall win. | User, 2026-12-30; REF-005 | All configurations | Simulation, assertion |
| REQ-INT-002 | `o_int_uart` shall be 1 one clock cycle after any field is 1 in both `uart_irq_raw` and `uart_irq_en`, and shall be 0 one clock cycle after no such field remains. | User, 2026-12-30 | All configurations | Simulation, assertion |
| REQ-INT-003 | A change from 0 to 1 of a field of `uart_irq_inj` shall set the field with the same name in `uart_irq_raw` once. | ASM-011 | All configurations | Simulation, assertion |
| REQ-REG-001 | The registers shall be the ones defined in the CSR workbook, and `uart_version` shall read the constant IP version 1.0. | User, 2026-12-30; REF-005 | All configurations | Simulation, inspection |
| REQ-REG-002 | A read of `uart_sts` shall return the FIFO levels, the empty and full flags and the busy flags as they are in the first ACCESS cycle of the read. | ASM-005; REF-005 | All configurations | Simulation |
| REQ-IF-001 | The IP shall be an APB4 completer with 32-bit data and 16-bit address that completes every error-free access with exactly one wait state. | User, 2026-12-30; REF-005; protocol wording open in OI-001 | All configurations | Simulation, protocol checker |
| REQ-IF-002 | `i_pad_uart_rx` shall pass a two-flop synchronizer that resets to 1 before any other logic uses it. | REF-003 | All configurations | CDC analysis, simulation |
| REQ-CLK-001 | All flip-flops of the IP shall use the rising edge of the single clock `i_clk_apb`, with no internally generated or gated clock. | User, 2026-12-30 | All configurations | Inspection, lint |
| REQ-RESET-001 | While `i_rst_n_apb` is 0, all control flip-flops shall hold their reset values: `o_pad_uart_tx` = 1, `o_int_uart` = 0, both FIFOs empty, both engines idle. | REF-003 | All configurations | Simulation, assertion |
| REQ-PERF-001 | At a clock of 50 MHz with the divisors of section 9, the average transmit bit rate error shall be at most 0.5 % for 9600, 19200, 38400, 57600 and 115200 baud. | User, 2026-12-30; limit ASM-003 | All configurations | Analysis, simulation |
| REQ-PERF-002 | The receiver shall receive back-to-back frames without error when the sender bit rate differs by up to 3 % (faster or slower) from the bit rate of the receiver. | ASM-004 | All configurations | Simulation, analysis |
| REQ-PPA-001 | The IP shall meet a 50 MHz clock with at most 40 FO4 of combinational logic between two flip-flops. | User, 2026-12-30 | All configurations | STA, analysis |
| REQ-RTL-001 | The RTL shall follow REF-003, and the top module shall contain only the interface, interconnect and instances. | User, 2026-12-30 | All configurations | Lint, inspection |
| REQ-DFT-001 | All flip-flops shall be scannable, and no functional logic shall gate a clock or override the reset. | ASM-012 | All configurations | Inspection, DFT rule check |

## 4. Features and configurations

| Configuration ID | Enabled features | Disabled features | Interfaces / widths | Intended use | Verification target |
|---|---|---|---|---|---|
| CFG-BASE | FEAT-001 to FEAT-007 | None: the IP has one configuration | APB4 32-bit data, 16-bit address; two serial pins; one interrupt | Debug port of a microcontroller | All tests of section 15.2 |

The IP has no optional hardware. Loopback, interrupts and both engines are always present and are switched by register fields. No parameter can be overridden, so no illegal elaboration combination exists.

## 5. Architecture

### 5.1 Overview and block responsibilities

The top module only connects four instances of three modules. The register module answers the bus. The core module holds all UART logic. The tie module gives constants. Inside the core, one baud tick serves the transmitter and the receiver, and one FIFO module is used twice.

| Block | Responsibility | Inputs / outputs | Clock/reset domain | State or storage |
|---|---|---|---|---|
| `u_vlsit_csr_uart` | Bus access, configuration fields, sticky event flags, register event pulses | APB / fields and events to the core | CLK-APB, RST-APB | Register fields, bus response |
| `u_uart_core` | Baud tick, transmitter, receiver, FIFO access, timeout, interrupt | Fields and events / pins, status, `o_int_uart` | CLK-APB, RST-APB | Two FSMs, counters, two FIFOs |
| `u_vlsit_tie_0`, `u_vlsit_tie_1` | Constant version (instance 0) and constant bus check settings (instance 1) | None: constants only / inputs of the register module | None: no clock | None: no state |

Fixed choices: one clock domain, so no asynchronous FIFO is needed; 16 ticks per bit, so the receiver samples near the bit centre; one centre sample per bit instead of a majority vote (ASM-004); flip-flop FIFOs, because 2 x 128 bits are too small for a memory macro.

### 5.2 Block diagram

![Block diagram of m_uart_top](figures/uart_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "uart_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 220,
    "gap_v": 110,
    "margin": 80,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "TOP",
      "(m_uart_top)"
    ],
    "block_label": [
      "TOP",
      "(m_uart_top)"
    ],
    "block_row": [
      "m_uart_top",
      "Structural top of the UART: interface, interconnect and instances only.",
      "Section 14.2"
    ]
  },
  "frame_row": [
    "m_uart_top frame",
    "Structural top of the UART: interface, interconnect and instances only.",
    "Section 14.2"
  ],
  "frame_interfaces": [
    "APB",
    "CRAPB",
    "i_pad_uart_rx",
    "o_pad_uart_tx",
    "o_int_uart"
  ],
  "blocks": [
    {
      "key": "CSR",
      "label": [
        "u_vlsit_csr_uart",
        "(m_vlsit_csr_uart)"
      ],
      "width": 240,
      "row": 0,
      "col": 0,
      "row_name": "u_vlsit_csr_uart (m_vlsit_csr_uart)",
      "function": "Register block generated from the workbook. It answers the bus, stores the configuration and the event flags, and reports register accesses to the core.",
      "source": "Sections 11, 14.2"
    },
    {
      "key": "CORE",
      "label": [
        "u_uart_core",
        "(m_uart_core)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "u_uart_core (m_uart_core)",
      "function": "All UART logic: baud tick, transmitter, receiver, both FIFOs, idle timer and interrupt logic.",
      "source": "Section 14.2, M01"
    },
    {
      "key": "TIE",
      "label": [
        "u_vlsit_tie_0, u_vlsit_tie_1",
        "(m_vlsit_tie)"
      ],
      "width": 280,
      "row": 1,
      "col": 0,
      "row_name": "u_vlsit_tie_0, u_vlsit_tie_1 (m_vlsit_tie)",
      "function": "Library tie cells, two instances: instance 0 gives the constant version number, instance 1 gives the constant access-check settings.",
      "source": "Sections 11.3, 14.2"
    }
  ],
  "connectors": [
    {
      "id": "CFG",
      "src": "CSR",
      "src_side": "R",
      "dst": "CORE",
      "dst_side": "L"
    },
    {
      "id": "STS",
      "src": "CORE",
      "src_side": "L",
      "dst": "CSR",
      "dst_side": "R"
    },
    {
      "id": "TIE",
      "src": "TIE",
      "src_side": "T",
      "dst": "CSR",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "APB",
      "block": "CSR",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "APB",
        "i_apb_*, o_apb_*"
      ]
    },
    {
      "id": "CRAPB",
      "block": "CSR",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRAPB",
        "i_clk_apb, i_rst_n_apb"
      ]
    },
    {
      "id": "i_pad_uart_rx",
      "block": "CORE",
      "side": "R",
      "dir": "in",
      "pos": -20,
      "text": [
        "i_pad_uart_rx"
      ]
    },
    {
      "id": "o_pad_uart_tx",
      "block": "CORE",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_pad_uart_tx"
      ]
    },
    {
      "id": "o_int_uart",
      "block": "CORE",
      "side": "B",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_int_uart"
      ]
    }
  ],
  "nets": [
    {
      "entry": "CRAPB",
      "sinks": [
        {
          "id": "CK1",
          "block": "CORE",
          "side": "T",
          "pos": 0
        }
      ]
    }
  ],
  "interfaces": [
    {
      "id": "APB",
      "name": "APB4 register access",
      "category": "handshake",
      "active": "external -> TOP",
      "signals": "external -> TOP: i_apb_psel, i_apb_penable, i_apb_pwrite, i_apb_paddr, i_apb_pwdata, i_apb_pstrb, i_apb_pprot; TOP -> external: o_apb_pready, o_apb_prdata, o_apb_pslverr"
    },
    {
      "id": "CRAPB",
      "name": "Clock and reset",
      "category": "custom",
      "active": "SoC -> TOP",
      "signals": "i_clk_apb, i_rst_n_apb"
    },
    {
      "id": "i_pad_uart_rx",
      "name": "Serial receive pin",
      "category": "custom",
      "active": "external -> TOP",
      "signals": "i_pad_uart_rx"
    },
    {
      "id": "o_pad_uart_tx",
      "name": "Serial transmit pin",
      "category": "custom",
      "active": "TOP -> external",
      "signals": "o_pad_uart_tx"
    },
    {
      "id": "o_int_uart",
      "name": "Interrupt request",
      "category": "custom",
      "active": "TOP -> external",
      "signals": "o_int_uart"
    },
    {
      "id": "CFG",
      "name": "Configuration, register access events, transmit data and interrupt flags",
      "category": "custom",
      "active": "u_vlsit_csr_uart -> u_uart_core",
      "signals": "i_reg_wr_en, i_reg_wr_addr, i_reg_rd_en, i_reg_rd_addr, i_tx_data, i_irq_raw, i_irq_en, i_irq_inj, i_ctrl_tx_en, i_ctrl_rx_en, i_ctrl_loopback_en, i_baud_div, i_tx_thr, i_rx_thr, i_tx_clear, i_rx_clear"
    },
    {
      "id": "STS",
      "name": "Status, receive data and interrupt events",
      "category": "custom",
      "active": "u_uart_core -> u_vlsit_csr_uart",
      "signals": "o_irq_event, o_irq_sts, o_tx_level, o_rx_level, o_tx_empty, o_tx_full, o_rx_empty, o_rx_full, o_tx_busy, o_rx_busy, o_rx_data, o_rx_valid, o_tx_clear_done, o_rx_clear_done"
    },
    {
      "id": "TIE",
      "name": "Constant values",
      "category": "custom",
      "active": "u_vlsit_tie_0, u_vlsit_tie_1 -> u_vlsit_csr_uart",
      "signals": "i_uart_version_ver_major, i_uart_version_ver_minor, i_protect_en, i_slverr_en"
    }
  ],
  "legend_note": "The enclosing frame is the top module; blocks inside are its instances.",
  "library_sha256": "D1631ACF98A920526B235E8970FEDDC9305EA2F0D6A35C6529CD220D62AFABB6"
}
```

*Figure 5-1. Block diagram of m_uart_top. Source: `figures/uart_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

### 5.3 Transaction and dataflow

**Transmit.** A write to `uart_txdata` is accepted in the first ACCESS cycle. One cycle later the core pushes the byte into the transmit FIFO. On a baud tick the idle transmitter takes the oldest byte and sends the frame. The byte leaves the FIFO at the start of its frame, so an empty FIFO does not mean that the line is idle: software shall use `uart_sts.tx_busy` for that.

**Receive.** The pin passes a two-flop synchronizer. The receiver finds the start bit, samples the bits and pushes a good byte into the receive FIFO. A read of `uart_rxdata` returns the oldest byte and removes it. A debugger that reads this register also removes a byte.

The figure shows one byte in each direction.

<!-- SEQ-DIAGRAM:uart-byte -->
![One byte in each direction](figures/uart_byte_sequence.svg)

```json
{
  "title": "Transmit and receive of one byte",
  "out_name": "uart_byte_sequence.drawio",
  "participants": [
    {
      "id": "SW",
      "label": "Software"
    },
    {
      "id": "CSR",
      "label": "u_vlsit_csr_uart"
    },
    {
      "id": "CORE",
      "label": "u_uart_core"
    },
    {
      "id": "PC",
      "label": "Remote terminal"
    }
  ],
  "messages": [
    {
      "src": "SW",
      "dst": "CSR",
      "text": "write uart_txdata"
    },
    {
      "src": "CSR",
      "dst": "CORE",
      "text": "write event, byte"
    },
    {
      "src": "CSR",
      "dst": "SW",
      "text": "access complete",
      "kind": "reply"
    },
    {
      "src": "CORE",
      "dst": "PC",
      "text": "8N1 frame"
    },
    {
      "src": "PC",
      "dst": "CORE",
      "text": "8N1 frame"
    },
    {
      "src": "CORE",
      "dst": "CSR",
      "text": "event flag"
    },
    {
      "src": "CORE",
      "dst": "SW",
      "text": "interrupt request"
    },
    {
      "src": "SW",
      "dst": "CSR",
      "text": "read uart_rxdata"
    },
    {
      "src": "CSR",
      "dst": "CORE",
      "text": "read event"
    },
    {
      "src": "CSR",
      "dst": "SW",
      "text": "byte and valid flag",
      "kind": "reply"
    }
  ]
}
```

*Figure 5-2. One byte in each direction. Source: `figures/uart_byte_sequence.drawio` (draw.io, VLSIT library, generated by `vlsit_sequence_diagram.py`).*
<!-- /SEQ-DIAGRAM:uart-byte -->

### 5.4 Invariants

- Each FIFO level is 0 to 16; a push at 16 and a pop at 0 change nothing.
- `uart_sts.tx_empty` is 1 exactly when `uart_sts.tx_level` is 0, and `uart_sts.tx_full` is 1 exactly when it is 16; the same holds for the receive side.
- One frame removes exactly one byte from the transmit FIFO, and one good frame adds at most one byte to the receive FIFO.
- One end of a received frame gives at most one of these results: byte stored, overrun, framing error.
- `o_pad_uart_tx` is 1 whenever the transmitter is idle or loopback is on.
- `uart_rxdata.data` has a meaning only when `uart_rxdata.valid` is 1; otherwise it is 0.
- Bytes leave a FIFO in the order in which they entered.

## 6. External interfaces and ports

### 6.1 Interface inventory

| Interface ID | Type and revision | Role | Direction at IP boundary | Clock domain | Required / optional | Configurations |
|---|---|---|---|---|---|---|
| IF-001 | APB4 (REF-001 open, OI-001) | Completer | Request in, response out | CLK-APB | Required | CFG-BASE |
| IF-002 | UART receive line, 8N1 | Receiver | In | Asynchronous, synchronized to CLK-APB | Required | CFG-BASE |
| IF-003 | UART transmit line, 8N1 | Transmitter | Out | CLK-APB | Required | CFG-BASE |
| IF-004 | Interrupt, level | Source | Out | CLK-APB | Required | CFG-BASE |
| IF-005 | Clock and reset | Sink | In | CLK-APB, RST-APB | Required | CFG-BASE |

### 6.2 Complete port list

| Port | Direction | Width | Meaning (function) | Clock domain | Signal type | Reset / idle value | Timing / sampling | Configurations |
|---|---|---|---|---|---|---|---|---|
| i_clk_apb | Input | 1 | Clock of the whole IP, 50 MHz | CLK-APB | clock | N/A: clock | Rising edge is active | CFG-BASE |
| i_rst_n_apb | Input | 1 | Reset of the whole IP, active low | CLK-APB | reset | 0 during reset | Asserted at any time; release synchronous to `i_clk_apb`, done by the SoC (OI-007) | CFG-BASE |
| i_apb_psel | Input | 1 | Selects this completer | CLK-APB | level | 0 idle | Sampled at the rising edge | CFG-BASE |
| i_apb_penable | Input | 1 | 1 in the ACCESS cycles of a transfer | CLK-APB | level | 0 idle | Sampled at the rising edge | CFG-BASE |
| i_apb_pwrite | Input | 1 | 1 = write, 0 = read | CLK-APB | data (valid with `i_apb_psel`) | No requirement in idle | Stable for the whole transfer | CFG-BASE |
| i_apb_paddr | Input | 16 | Byte address inside the IP | CLK-APB | data (valid with `i_apb_psel`) | No requirement in idle | Stable for the whole transfer | CFG-BASE |
| i_apb_pwdata | Input | 32 | Write data | CLK-APB | data (valid with `i_apb_psel` and `i_apb_pwrite`) | No requirement in idle | Stable for the whole transfer | CFG-BASE |
| i_apb_pstrb | Input | 4 | Write byte strobes; all four shall be 1 | CLK-APB | data (valid with `i_apb_psel` and `i_apb_pwrite`) | No requirement in idle | Stable for the whole transfer | CFG-BASE |
| i_apb_pprot | Input | 3 | Protection information; not checked, because `i_protect_en` is 0 | CLK-APB | data (valid with `i_apb_psel`) | No requirement in idle | Stable for the whole transfer | CFG-BASE |
| o_apb_pready | Output | 1 | Transfer ends in this cycle | CLK-APB | pulse (1 cycle) | 0 | Register output; second ACCESS cycle, or the first one for an error | CFG-BASE |
| o_apb_prdata | Output | 32 | Read data | CLK-APB | data (valid with `o_apb_pready` in a read without error) | 0 | Register output | CFG-BASE |
| o_apb_pslverr | Output | 1 | Transfer was rejected | CLK-APB | level (valid with `o_apb_pready`) | 0 | Register output; keeps its value until the next SETUP cycle | CFG-BASE |
| i_pad_uart_rx | Input | 1 | Serial receive line; 1 when idle | Asynchronous | level | 1 idle | Two-flop synchronizer, CDC-001; a change is visible to the receiver after 2 clock edges | CFG-BASE |
| o_pad_uart_tx | Output | 1 | Serial transmit line; 1 when idle | CLK-APB | level | 1 | Register output, no glitches | CFG-BASE |
| o_int_uart | Output | 1 | Interrupt request, active high | CLK-APB | level | 0 | Register output; high until all enabled flags are cleared | CFG-BASE |

The IP has no test port: it has no clock gate and no reset override (section 16). `i_apb_pprot` is unused inside the IP because the check is off; the port stays so that the bus connection is complete.

### 6.3 Protocol behavior

**APB4 (IF-001).** The wording below follows REF-007. It shall be compared with REF-001 before RTL release (OI-001).

- A transfer has one SETUP cycle (`i_apb_psel` = 1, `i_apb_penable` = 0) and ACCESS cycles (`i_apb_penable` = 1) until `o_apb_pready` = 1. An access without error takes 3 clock cycles in total.
- One transfer is active at a time. There are no bursts, no identifiers and no reordering.
- Addresses shall be multiples of 4 and writes shall set all strobes. The IP has no transfer timeout, because the response time is fixed.
- A reset during a transfer ends it; the requester shall be reset together with the IP.

**Serial lines (IF-002, IF-003).** The line format is in section 9. There is no handshake on the line: if software does not read the bytes in time, the overrun rule applies.

| Case | Legal behavior | Illegal / unsupported case | IP response | Requirement IDs |
|---|---|---|---|---|
| APB write | All strobes 1, address multiple of 4 | Partial strobe or misaligned address | `o_apb_pslverr` = 1, no change | REQ-IF-001, REQ-ERR-004 |
| APB read | Address multiple of 4 | Misaligned address | `o_apb_pslverr` = 1, no byte removed from the receive FIFO | REQ-IF-001, REQ-ERR-004 |
| APB access to a free address | None: not useful | Aligned address without a register | No error; read returns 0, write is ignored | REQ-IF-001 |
| Transmit write | `uart_sts.tx_full` = 0 | FIFO full | Byte dropped, no bus error | REQ-ERR-001 |
| Receive line | 8N1 frame, rate within 3 % | Low stop bit or break | Byte dropped, framing error flag | REQ-FUNC-007, REQ-ERR-003 |
| Receive line | Low for more than half a bit | Short low pulse | Ignored | REQ-FUNC-008 |

### 6.4 Interrupts and events

| Signal/event | Polarity | Assert condition | Clear/deassert condition | Mask/priority | Crossing | Reset state |
|---|---|---|---|---|---|---|
| `uart_irq_raw.rx_thr` | High | `uart_sts.rx_level` at or above `uart_fifo_thr.rx_thr` | Read bytes until the level is lower, then write 1 | `uart_irq_en` field with the same name; no priority | None: one clock | 0 |
| `uart_irq_raw.rxidle` | High | Receive FIFO not empty and no byte stored or read for 40 bit times | Read a byte, then write 1 | `uart_irq_en` field with the same name; no priority | None: one clock | 0 |
| `uart_irq_raw.tx_thr` | High | `uart_sts.tx_level` at or below `uart_fifo_thr.tx_thr` | Write bytes until the level is higher, then write 1; or disable the field when there is nothing to send | `uart_irq_en` field with the same name; no priority | None: one clock | 0 |
| `uart_irq_raw.rxlost` | High | Good frame while the receive FIFO is full | Write 1 | `uart_irq_en` field with the same name; no priority | None: one clock | 0 |
| `uart_irq_raw.frmerr` | High | Stop bit sampled at 0 | Write 1 | `uart_irq_en` field with the same name; no priority | None: one clock | 0 |
| `o_int_uart` | High, level | Any field 1 in both `uart_irq_raw` and `uart_irq_en` | No such field remains | OR of the five masked flags | None: one clock; the SoC synchronizes it if its interrupt controller uses another clock | 0 |

The first three events are level conditions: the flag is set again in every cycle in which the condition is true, so software shall remove the condition before it clears the flag. The last two are one-cycle events. After reset the transmit FIFO is empty, so `uart_irq_raw.tx_thr` becomes 1 one cycle after reset release; `o_int_uart` stays 0 because all enable fields are 0. With `uart_fifo_thr.rx_thr` = 0 the receive threshold condition is always true, so software should use 1 to 16.

## 7. Clock, reset, and power

### 7.1 Clock domains

| Domain | Clock port | Edge | Frequency range | Source | Relationship to other clocks | Gating policy |
|---|---|---|---|---|---|---|
| CLK-APB | i_clk_apb | Rising | 50 MHz nominal and maximum; a lower clock works with a new divisor (section 9) | SoC clock controller | Single clock; the receive line is asynchronous to it | No gating inside the IP. The SoC may stop the clock only when both engines are idle |

### 7.2 CDC and RDC

| Crossing ID | From → to | Signals | Structure | Reset handling | Constraints / verification |
|---|---|---|---|---|---|
| CDC-001 | External line → CLK-APB | `i_pad_uart_rx` | Two-flop synchronizer `m_vlsit_sync`, no logic before it | Both stages reset to 1, so that no false start bit appears after reset | EXC-001; CDC analysis, TEST-017 |

The latency is 2 clock edges with an uncertainty of 1 cycle, which is at most 1/432 of a bit at 115200 baud. The IP has one reset, so there is no reset domain crossing inside it. `i_clk_reg` and `i_rst_n_reg` of the register module are connected to `i_clk_apb` and `i_rst_n_apb`.

### 7.3 Reset domains and sequencing

| Reset ID | Port | Polarity / assertion | Sync or async | Scope | Deassertion | Reset value |
|---|---|---|---|---|---|---|
| RST-APB | i_rst_n_apb | Active-low | Async assertion / synchronized release | All flip-flops except the FIFO storage and the shift registers | Synchronous to `i_clk_apb`, by the SoC (OI-007) | Register fields: REF-005; pins: section 6.2; FSMs: idle |

- A reset during a frame puts `o_pad_uart_tx` to 1 at once; the receiver on the other side may see a damaged byte.
- The FIFO storage has no reset. Its content is hidden while the FIFO is empty, because the read data is then forced to 0.
- No software reset exists. Software reaches a clean state with the disable and clear sequence of section 11.2.2.
- After release the IP needs no waiting time. Both engines are off until software enables them.

### 7.4 Power intent (if applicable)

N/A: the IP has one power domain, no isolation, no retention and no power-down mode of its own. When both engines are off, the baud counter, the FSMs and the FIFOs do not change, so the dynamic power is only that of the clock tree.

## 8. Parameters and elaboration configurations

The IP has no overridable parameter: the user fixed the FIFO depth, the frame and the bus. The RTL uses local parameters for the fixed sizes.

| Parameter | Purpose | Default | Legal values / range | Dependencies / invalid combinations | Effect |
|---|---|---|---|---|---|
| LPARA_FIFO_DEPTH | Bytes in each FIFO | 16 | 16 only (local parameter) | None: fixed | Level width 5 bits, pointer width 5 bits |
| LPARA_IDLE_TICKS | Length of the receive timeout in ticks | 640 | 640 only (local parameter) | None: fixed | Counter width 10 bits |
| PARA_ASYNCHRONOUS (of `m_vlsit_csr_uart`) | Separate register clock | 0 | 0 only in this IP | 1 is illegal here: the core uses `i_clk_apb` | Top connects the constant 0 |

| Configuration | Parameter overrides | Features/interfaces | Expected hierarchy | Elaboration/lint/synthesis target |
|---|---|---|---|---|
| CFG-BASE | None: no overridable parameter | All features, section 6 | Section 14.2 | No lint error, 50 MHz |

## 9. Data representation and arithmetic

**Frame.** The line is 1 when idle. A frame is 10 bits: start bit (0), data bits 0 to 7 (bit 0 first), stop bit (1). One bit lasts 16 ticks.

**Baud rate.** For a clock frequency $f$ and a wanted baud rate $B$, software writes the nearest integer to

$$D = \frac{f}{16 \cdot B}$$

into `uart_baud.div`. The real baud rate is $f/(16 D)$. The hardware divides nothing: it only counts down from $D-1$ to 0.

| Baud rate | `uart_baud.div` at 50 MHz | Real baud rate | Error |
|---|---|---|---|
| 9600 | 326 | 9585.9 | -0.147 % |
| 19200 | 163 | 19171.8 | -0.147 % |
| 38400 | 81 | 38580.2 | +0.469 % |
| 57600 | 54 | 57870.4 | +0.469 % |
| 115200 | 27 | 115740.7 | +0.469 % |

| Quantity | Width | Encoding / range | Extension / truncation | Overflow / invalid behavior |
|---|---|---|---|---|
| Divisor | 16 | Unsigned, 1 to 65535 | None: used in full | 0 stops the tick; no frame moves |
| Baud counter | 16 | Unsigned, 0 to D-1 | None | Counts down and reloads at 0; never below 0 |
| Tick counter in a bit | 4 | Unsigned, 0 to 15 | None | Returns to 0 after 15 by an explicit reload |
| Data bit counter | 3 | Unsigned, 0 to 7 | None | Returns to 0 at the start of the data bits |
| FIFO pointer | 5 | Unsigned, 0 to 31; low 4 bits are the storage address | Upper bit only marks the wrap | 5-bit addition; returns from 31 to 0 because the carry is dropped |
| FIFO level | 5 | Unsigned, 0 to 16 | Write pointer minus read pointer, low 5 bits | Values 17 to 31 cannot occur |
| Thresholds | 5 | Unsigned, 0 to 31; useful 1 to 16 for receive and 0 to 15 for transmit | None | Receive value above 16: condition never true. Transmit value 16 or more: condition always true |
| Timeout counter | 10 | Unsigned, 0 to 640 | None | Stops at 640 |
| Data byte in a register | 8 | Register bits 7:0 | Written bits 31:8 are ignored; other read bits as in REF-005 | None |

**Receiver tolerance (REQ-PERF-002).** The stop bit sample lies 152 ticks after the detected start edge, and the detection is up to 1 tick late. The sample must fall inside the stop bit, which spans ticks 144 to 160 of the sender. This gives a limit of about +4.6 % (sender faster) and -5.3 % (sender slower) for the total difference. A cycle model of this specification received all frames from -5.0 % to +4.5 % for divisors 3, 6 and 27. The requirement of 3 % keeps a reserve for line edges and jitter; the IP itself uses 0.47 %.

## 10. Detailed functional behavior

### 10.1 Modes and state transitions

<!-- FSM-DIAGRAM:transmit -->
![FSM state diagram of the transmitter](figures/uart_tx_fsm.svg)

```json
{
  "page_name": "FSM_TRANSMIT",
  "out_name": "uart_tx_fsm.drawio",
  "function": "transmit FSM",
  "initial": "ENUM_ST_TX_IDLE",
  "reset": {
    "signal": "i_rst_n_apb",
    "active_level": "low"
  },
  "state_pattern": "^ENUM_ST_[A-Z_]+$",
  "states": [
    {
      "name": "ENUM_ST_TX_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TX_START",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TX_DATA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_TX_STOP",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_TX_IDLE",
      "dst": "ENUM_ST_TX_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TX_START",
      "dst": "ENUM_ST_TX_START",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TX_DATA",
      "dst": "ENUM_ST_TX_DATA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TX_STOP",
      "dst": "ENUM_ST_TX_STOP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_TX_IDLE",
      "dst": "ENUM_ST_TX_START",
      "label": "byte ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TX_START",
      "dst": "ENUM_ST_TX_DATA",
      "label": "bit end",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TX_DATA",
      "dst": "ENUM_ST_TX_STOP",
      "label": "last bit end",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TX_STOP",
      "dst": "ENUM_ST_TX_START",
      "label": "next byte ready",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_TX_STOP",
      "dst": "ENUM_ST_TX_IDLE",
      "label": "no next byte",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "byte ready",
      "expression": "w_tick & i_ctrl_tx_en & ~w_tx_empty"
    },
    {
      "label": "bit end",
      "expression": "w_tick & (reg_tx_tick_cnt == 4'd15)"
    },
    {
      "label": "last bit end",
      "expression": "w_tick & (reg_tx_tick_cnt == 4'd15) & (reg_tx_bit_cnt == 3'd7)"
    },
    {
      "label": "next byte ready",
      "expression": "w_tick & (reg_tx_tick_cnt == 4'd15) & i_ctrl_tx_en & ~w_tx_empty"
    },
    {
      "label": "no next byte",
      "expression": "w_tick & (reg_tx_tick_cnt == 4'd15) & ~(i_ctrl_tx_en & ~w_tx_empty)"
    }
  ],
  "layout": {
    "margin": 160
  }
}
```

*Figure 10-1. FSM state diagram of the transmitter. Source: `figures/uart_tx_fsm.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:transmit -->

<!-- FSM-DIAGRAM:receive -->
![FSM state diagram of the receiver](figures/uart_rx_fsm.svg)

```json
{
  "page_name": "FSM_RECEIVE",
  "out_name": "uart_rx_fsm.drawio",
  "function": "receive FSM",
  "initial": "ENUM_ST_RX_IDLE",
  "reset": {
    "signal": "i_rst_n_apb",
    "active_level": "low"
  },
  "state_pattern": "^ENUM_ST_[A-Z_]+$",
  "states": [
    {
      "name": "ENUM_ST_RX_IDLE",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_RX_START",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_RX_DATA",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_RX_STOP",
      "conditional_exit": true,
      "hold_conditions": []
    },
    {
      "name": "ENUM_ST_RX_WAIT",
      "conditional_exit": true,
      "hold_conditions": []
    }
  ],
  "transitions": [
    {
      "src": "ENUM_ST_RX_IDLE",
      "dst": "ENUM_ST_RX_IDLE",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_START",
      "dst": "ENUM_ST_RX_START",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_DATA",
      "dst": "ENUM_ST_RX_DATA",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_STOP",
      "dst": "ENUM_ST_RX_STOP",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_WAIT",
      "dst": "ENUM_ST_RX_WAIT",
      "label": "",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_IDLE",
      "dst": "ENUM_ST_RX_START",
      "label": "line low",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_START",
      "dst": "ENUM_ST_RX_IDLE",
      "label": "false start",
      "route_type": "curved"
    },
    {
      "src": "ENUM_ST_RX_START",
      "dst": "ENUM_ST_RX_DATA",
      "label": "start confirmed",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_RX_DATA",
      "dst": "ENUM_ST_RX_STOP",
      "label": "last bit sampled",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_RX_STOP",
      "dst": "ENUM_ST_RX_IDLE",
      "label": "stop bit good",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_RX_STOP",
      "dst": "ENUM_ST_RX_WAIT",
      "label": "stop bit bad",
      "route_type": "straight"
    },
    {
      "src": "ENUM_ST_RX_WAIT",
      "dst": "ENUM_ST_RX_IDLE",
      "label": "line high",
      "route_type": "straight"
    }
  ],
  "condition_aliases": [
    {
      "label": "line low",
      "expression": "i_ctrl_rx_en & w_tick & ~w_rx_line"
    },
    {
      "label": "false start",
      "expression": "w_tick & (reg_rx_tick_cnt == 4'd7) & w_rx_line"
    },
    {
      "label": "start confirmed",
      "expression": "w_tick & (reg_rx_tick_cnt == 4'd7) & ~w_rx_line"
    },
    {
      "label": "last bit sampled",
      "expression": "w_tick & (reg_rx_tick_cnt == 4'd15) & (reg_rx_bit_cnt == 3'd7)"
    },
    {
      "label": "stop bit good",
      "expression": "w_tick & (reg_rx_tick_cnt == 4'd15) & w_rx_line"
    },
    {
      "label": "stop bit bad",
      "expression": "w_tick & (reg_rx_tick_cnt == 4'd15) & ~w_rx_line"
    },
    {
      "label": "line high",
      "expression": "w_tick & w_rx_line"
    }
  ],
  "layout": {
    "margin": 160,
    "node_gap": 240,
    "rank_gap": 200
  },
  "global_overrides": [
    {
      "id": "G1",
      "source": "ANY STATE",
      "destination": "ENUM_ST_RX_IDLE",
      "expression": "~i_ctrl_rx_en",
      "note": "Highest priority; the partial frame is discarded"
    }
  ]
}
```

*Figure 10-2. FSM state diagram of the receiver. Source: `figures/uart_rx_fsm.drawio` (draw.io, VLSIT library, generated by `vlsit_fsm_diagram.py`).*
<!-- /FSM-DIAGRAM:receive -->

The IP has two FSMs, both in `m_uart_core`. The FIFOs, the baud counter and the timeout counter have no FSM.


#### FSM transmit

Purpose: sends one frame per byte. Owner: `m_uart_core`, function block Transmit engine. State register: `reg_fsm_tx_current_state`. Clock `i_clk_apb`, reset `i_rst_n_apb` to ENUM_ST_TX_IDLE.

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_TX_IDLE | Reset, or end of a frame without a next byte | Waits for a byte | Holds while no transition condition is true | Line 1; `uart_sts.tx_busy` = 0 |
| ENUM_ST_TX_START | Byte taken from the FIFO | Sends the start bit | Holds for 16 ticks | Line 0; `uart_sts.tx_busy` = 1 |
| ENUM_ST_TX_DATA | End of the start bit | Sends data bits 0 to 7 | Holds for 8 x 16 ticks | Line = current data bit; `uart_sts.tx_busy` = 1 |
| ENUM_ST_TX_STOP | End of data bit 7 | Sends the stop bit | Holds for 16 ticks | Line 1; `uart_sts.tx_busy` = 1 |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| ENUM_ST_TX_IDLE | ENUM_ST_TX_START | byte ready | `w_tick & i_ctrl_tx_en & ~w_tx_empty` |
| ENUM_ST_TX_START | ENUM_ST_TX_DATA | bit end | `w_tick & (reg_tx_tick_cnt == 4'd15)` |
| ENUM_ST_TX_DATA | ENUM_ST_TX_STOP | last bit end | `w_tick & (reg_tx_tick_cnt == 4'd15) & (reg_tx_bit_cnt == 3'd7)` |
| ENUM_ST_TX_STOP | ENUM_ST_TX_START | next byte ready | `w_tick & (reg_tx_tick_cnt == 4'd15) & i_ctrl_tx_en & ~w_tx_empty`; checked before the next row |
| ENUM_ST_TX_STOP | ENUM_ST_TX_IDLE | no next byte | `w_tick & (reg_tx_tick_cnt == 4'd15) & ~(i_ctrl_tx_en & ~w_tx_empty)` |

The four codes use all values of a 2-bit register, so no invalid code exists. `i_tx_clear` does not change the state.

#### FSM receive

Purpose: finds and samples one frame. Owner: `m_uart_core`, function block Receive engine. State register: `reg_fsm_rx_current_state`. Clock `i_clk_apb`, reset `i_rst_n_apb` to ENUM_ST_RX_IDLE.

| Mode/state | Entry condition | State function | Hold behavior | Outputs / side effects |
|---|---|---|---|---|
| ENUM_ST_RX_IDLE | Reset, frame end, false start, high line after an error, or receiver disabled | Looks for a low line on a tick | Holds while no transition condition is true | `uart_sts.rx_busy` = 0 |
| ENUM_ST_RX_START | Low line on a tick | Checks the start bit after 8 ticks | Holds for 8 ticks | `uart_sts.rx_busy` = 1 |
| ENUM_ST_RX_DATA | Start bit confirmed | Samples data bits 0 to 7 | Holds for 8 x 16 ticks | `uart_sts.rx_busy` = 1 |
| ENUM_ST_RX_STOP | Data bit 7 sampled | Samples the stop bit | Holds for 16 ticks | At the sample: push, overrun or framing error |
| ENUM_ST_RX_WAIT | Stop bit sampled at 0 | Waits until the line is high again | Holds while no transition condition is true | `uart_sts.rx_busy` = 1; no new error |

| Source state | Destination state | Abstract transition event | Exact condition / priority |
|---|---|---|---|
| Any state | ENUM_ST_RX_IDLE | receiver disabled (G1) | `~i_ctrl_rx_en`; highest priority, no tick needed |
| ENUM_ST_RX_IDLE | ENUM_ST_RX_START | line low | `i_ctrl_rx_en & w_tick & ~w_rx_line` |
| ENUM_ST_RX_START | ENUM_ST_RX_IDLE | false start | `w_tick & (reg_rx_tick_cnt == 4'd7) & w_rx_line` |
| ENUM_ST_RX_START | ENUM_ST_RX_DATA | start confirmed | `w_tick & (reg_rx_tick_cnt == 4'd7) & ~w_rx_line` |
| ENUM_ST_RX_DATA | ENUM_ST_RX_STOP | last bit sampled | `w_tick & (reg_rx_tick_cnt == 4'd15) & (reg_rx_bit_cnt == 3'd7)` |
| ENUM_ST_RX_STOP | ENUM_ST_RX_IDLE | stop bit good | `w_tick & (reg_rx_tick_cnt == 4'd15) & w_rx_line` |
| ENUM_ST_RX_STOP | ENUM_ST_RX_WAIT | stop bit bad | `w_tick & (reg_rx_tick_cnt == 4'd15) & ~w_rx_line` |
| ENUM_ST_RX_WAIT | ENUM_ST_RX_IDLE | line high | `w_tick & w_rx_line` |

The three unused codes of the 3-bit state register go to ENUM_ST_RX_IDLE in the next cycle through the default branch. `i_rx_clear` does not change the state.

### 10.2 Operations

D is the value of `uart_baud.div`. Cycle n is the cycle named in the row. A field not named in a row does not change.

| Operation / scenario ID | Feature / TOP REQ IDs | Inputs, configuration and prior DUT state | Sampled trigger / acceptance and processing | Expected changes and new values | Expected holds | Clock edge, latency and ordering | SVA applicability |
|---|---|---|---|---|---|---|---|
| OP-001 | Transmit FIFO write / REQ-FUNC-002, REQ-IF-001 | CFG-BASE; transmit FIFO level 0 to 15 | Full-word APB write to `uart_txdata`; accepted in the first ACCESS cycle | `uart_txdata.data` = written byte; `uart_sts.tx_level` + 1; byte appended at the tail | Bytes already stored; `uart_irq_raw` fields other than tx_thr | First ACCESS cycle n; field visible n+1; level and `uart_sts` source n+2; one wait state | Required |
| OP-002 | Transmit FIFO write when full / REQ-ERR-001 | CFG-BASE; transmit FIFO level 16 when the push arrives | Full-word APB write to `uart_txdata`; byte rejected by the FIFO | `uart_txdata.data` = written byte | `uart_sts.tx_level` = 16, all stored bytes, `o_apb_pslverr` = 0, no event flag | First ACCESS cycle n; rejection at the end of cycle n+1 | Required |
| OP-003 | Transmit one frame / REQ-FUNC-001, REQ-FUNC-005 | CFG-BASE; `uart_ctrl.tx_en` = 1; `uart_ctrl.loopback_en` = 0; transmitter idle; transmit FIFO not empty; `uart_baud.div` = D, not 0 | First baud tick with these conditions | Oldest byte leaves the FIFO; `o_pad_uart_tx` = 0, then data bits 0 to 7, then 1; `uart_sts.tx_busy` = 1 during the frame | Other FIFO bytes; receiver state | Start bit begins 1 cycle after the tick, at most D cycles after the level shows the byte; frame length exactly 160 x D cycles | Required |
| OP-004 | Back-to-back transmit / REQ-FUNC-003 | CFG-BASE; `uart_ctrl.tx_en` = 1; `uart_ctrl.loopback_en` = 0; transmit FIFO not empty in the last tick of a stop bit | Tick that ends the stop bit | Next byte leaves the FIFO; `o_pad_uart_tx` = 0; `uart_sts.tx_level` - 1 | `uart_sts.tx_busy` = 1 | Next start bit begins 1 cycle after the tick, 160 x D cycles after the previous start bit | Required |
| OP-005 | Transmitter disable / REQ-FUNC-004 | CFG-BASE; frame being sent; `uart_ctrl.tx_en` changes from 1 to 0 | Tick that ends the stop bit of the running frame | State returns to idle; `uart_sts.tx_busy` = 0 after the stop bit | Waiting bytes and `uart_sts.tx_level`; `o_pad_uart_tx` = 1 after the frame | Frame length unchanged; no new start bit while `uart_ctrl.tx_en` = 0 | Required |
| OP-006 | Receive a good frame / REQ-FUNC-006, REQ-FUNC-007 | CFG-BASE; `uart_ctrl.rx_en` = 1; receiver idle; receive FIFO level 0 to 15 | Tick with a low line starts the frame; the byte is accepted at the stop bit sample at 1 | Byte appended to the receive FIFO; `uart_sts.rx_level` + 1; `uart_sts.rx_busy` = 1 during the frame | Stored bytes; error flags | Samples 8, 24, 40 to 136 and 152 ticks after detection; level visible 1 cycle after the stop bit sample | Required |
| OP-007 | Receive overrun / REQ-ERR-002 | CFG-BASE; `uart_ctrl.rx_en` = 1; receive FIFO level 16 | Stop bit sampled at 1 | `uart_irq_raw.rxlost` = 1; `o_int_uart` = 1 if `uart_irq_en.rxlost` = 1 | `uart_sts.rx_level` = 16 and all stored bytes | Sample cycle n; flag n+1; `o_int_uart` n+2 | Required |
| OP-008 | Framing error / REQ-ERR-003 | CFG-BASE; `uart_ctrl.rx_en` = 1; receiver in the stop bit | Stop bit sampled at 0 | `uart_irq_raw.frmerr` = 1 once; receiver waits until a tick sees a high line | `uart_sts.rx_level` and stored bytes; no second error during the same low period | Sample cycle n; flag n+1; `o_int_uart` n+2 when enabled | Required |
| OP-009 | False start / REQ-FUNC-008 | CFG-BASE; `uart_ctrl.rx_en` = 1; receiver in the start bit check | Line high at the 8th tick after detection | Receiver returns to idle | `uart_sts.rx_level`; `uart_irq_raw.rxlost` and `uart_irq_raw.frmerr` | Decision 8 ticks after detection; idle in the next cycle | Required |
| OP-010 | Read a received byte / REQ-FUNC-009 | CFG-BASE; receive FIFO level 1 to 16 | APB read of `uart_rxdata`; accepted in the first ACCESS cycle | Read data = oldest byte with `uart_rxdata.valid` = 1; `uart_sts.rx_level` - 1; timeout counter = 0 | Remaining bytes and their order | First ACCESS cycle n; `o_apb_prdata` and new level n+1; one wait state | Required |
| OP-011 | Read while empty / REQ-FUNC-009 | CFG-BASE; receive FIFO level 0 | APB read of `uart_rxdata` | Read data 0 with `uart_rxdata.valid` = 0 | `uart_sts.rx_level` = 0, pointers, all event flags; `o_apb_pslverr` = 0 | Same timing as OP-010 | Required |
| OP-012 | Receive timeout / REQ-FUNC-010 | CFG-BASE; `uart_ctrl.rx_en` = 1; receive FIFO level 1 to 16; no accepted byte and no read | 640th tick after the last accepted byte or read | `uart_irq_raw.rxidle` = 1 and held; `o_int_uart` = 1 if enabled | Stored bytes and `uart_sts.rx_level` | Condition 1 cycle after the 640th tick, flag 1 cycle later, `o_int_uart` 1 cycle later; 345.6 us at D = 27 | Required |
| OP-013 | Threshold interrupts / REQ-INT-001, REQ-INT-002 | CFG-BASE; receive level reaches `uart_fifo_thr.rx_thr`, or transmit level is at or below `uart_fifo_thr.tx_thr`; matching `uart_irq_en` field = 1 | Every cycle in which the level condition is true | `uart_irq_raw.rx_thr` or `uart_irq_raw.tx_thr` = 1; `o_int_uart` = 1 | FIFO contents; the other flags | Level in cycle n; flag n+1; `o_int_uart` n+2; after the condition ends and a write of 1, flag 0 in the next cycle and `o_int_uart` 0 one cycle later | Required |
| OP-014 | Rejected APB access / REQ-ERR-004 | CFG-BASE; any register state | APB write with a strobe bit at 0, or any access with a non-zero value in address bits 1:0 | `o_apb_pready` = 1 and `o_apb_pslverr` = 1 in the first ACCESS cycle | All register fields, both FIFOs, all event flags; no register event pulse | No wait state; `o_apb_pslverr` is updated in the next SETUP cycle | Required |
| OP-015 | Loopback / REQ-FUNC-011 | CFG-BASE; both engines idle, then `uart_ctrl.loopback_en` = 1, `uart_ctrl.tx_en` = 1, `uart_ctrl.rx_en` = 1 | Byte written to `uart_txdata` | The same byte appears in the receive FIFO | `o_pad_uart_tx` = 1; `i_pad_uart_rx` has no effect | Byte stored 153 ticks after the tick that starts the frame | Required |
| OP-016 | FIFO clear / REQ-FUNC-012 | CFG-BASE; any FIFO level | Full-word APB write of 1 to `uart_cmd.tx_clear` or `uart_cmd.rx_clear` | Selected level = 0; command field returns to 0; for the receive FIFO the timeout counter = 0 | The FIFO that is not selected; a frame already being sent or received | First ACCESS cycle n; field 1 in n+1; level 0 and field 0 in n+2 | Required |
| OP-017 | Receiver disable / REQ-FUNC-013 | CFG-BASE; frame partly received; `uart_ctrl.rx_en` changes from 1 to 0 | First clock edge with `i_ctrl_rx_en` = 0 | Receiver idle; timeout counter = 0; `uart_sts.rx_busy` = 0 | `uart_sts.rx_level`, stored bytes, `uart_irq_raw.rxlost`, `uart_irq_raw.frmerr` | Next cycle, without waiting for a tick | Required |
| OP-018 | Interrupt injection / REQ-INT-003 | CFG-BASE; a field of `uart_irq_inj` is 0 | Software writes 1 to that field | The field with the same name in `uart_irq_raw` = 1; `o_int_uart` = 1 if enabled | FIFOs, engines, the other flags | First ACCESS cycle n; injection field n+1; raw flag n+2; `o_int_uart` n+3 | Required |
| OP-019 | Reset / REQ-RESET-001 | CFG-BASE; any state | `i_rst_n_apb` = 0 | `o_pad_uart_tx` = 1, `o_int_uart` = 0, `o_apb_pready` = 0, `o_apb_pslverr` = 0, both levels 0, both engines idle | None: reset has the highest priority | Immediately at assertion, without a clock edge; first active edge after release starts normal operation | Required |

### 10.3 Cycle-level behavior

**Waveform plan (rule R-024).** The user confirmed the list of 17 figures on 2026-12-30.

| Waveform ID | Function / operation | Scenario (success / error / corner) | Signals shown | Figure | Confirmed by user |
|---|---|---|---|---|---|
| WF-001 | OP-019 - reset | Reset during a frame | Clock, reset, outputs, states, levels, transmit threshold flag | [figures/wf_001_reset.svg](figures/wf_001_reset.svg) | 2026-12-30 |
| WF-002 | OP-001 - transmit fifo write | Success | APB write, push, tick, transmit level, state, pin | [figures/wf_002_tx_write.svg](figures/wf_002_tx_write.svg) | 2026-12-30 |
| WF-003 | OP-002 - transmit fifo write when full | Error: FIFO full | APB write, push, full, level | [figures/wf_003_tx_full.svg](figures/wf_003_tx_full.svg) | 2026-12-30 |
| WF-004 | OP-003 - transmit one frame | Success, bit level | Transmit level, state, pin, busy | [figures/wf_004_tx_frame.svg](figures/wf_004_tx_frame.svg) | 2026-12-30 |
| WF-005 | OP-004, OP-005 - back-to-back transmit, transmitter disable | Corner: no gap, then disable | Enable, level, state, pin, busy | [figures/wf_005_tx_back_to_back.svg](figures/wf_005_tx_back_to_back.svg) | 2026-12-30 |
| WF-006 | OP-006 - receive a good frame | Success, bit level | Receive pin, state, level, flag, interrupt | [figures/wf_006_rx_frame.svg](figures/wf_006_rx_frame.svg) | 2026-12-30 |
| WF-007 | OP-007 - receive overrun | Error: FIFO full | Tick, line, state, push, lost, level, flag, interrupt | [figures/wf_007_rx_overrun.svg](figures/wf_007_rx_overrun.svg) | 2026-12-30 |
| WF-008 | OP-008 - framing error | Error: low stop bit | Receive pin, state, level, flag, interrupt | [figures/wf_008_rx_framing.svg](figures/wf_008_rx_framing.svg) | 2026-12-30 |
| WF-009 | OP-009 - false start | Corner: short low pulse | Receive pin, line, state, tick count, events | [figures/wf_009_rx_false_start.svg](figures/wf_009_rx_false_start.svg) | 2026-12-30 |
| WF-010 | OP-010, OP-011 - read a received byte, read while empty | Success, then empty read | APB read, pop, valid, level | [figures/wf_010_rx_read.svg](figures/wf_010_rx_read.svg) | 2026-12-30 |
| WF-011 | OP-012 - receive timeout | Corner: timeout limit | Push, pop, level, idle counter, event, flag, interrupt | [figures/wf_011_rx_timeout.svg](figures/wf_011_rx_timeout.svg) | 2026-12-30 |
| WF-012 | OP-013 - threshold interrupts | Success: set, service, clear | Push, pop, level, event, flag, interrupt | [figures/wf_012_threshold_irq.svg](figures/wf_012_threshold_irq.svg) | 2026-12-30 |
| WF-013 | OP-014 - rejected apb access | Error, then success | APB signals, strobe, error, write event, divisor | [figures/wf_013_apb_error.svg](figures/wf_013_apb_error.svg) | 2026-12-30 |
| WF-014 | OP-015 - loopback | Success, bit level | Loopback enable, internal line, pin, state, level | [figures/wf_014_loopback.svg](figures/wf_014_loopback.svg) | 2026-12-30 |
| WF-015 | OP-016 - fifo clear | Success | APB write, clear commands, clear done, levels | [figures/wf_015_fifo_clear.svg](figures/wf_015_fifo_clear.svg) | 2026-12-30 |
| WF-016 | OP-017 - receiver disable | Corner: disable in a frame | Receive enable, pin, state, level, busy, error flag | [figures/wf_016_rx_disable.svg](figures/wf_016_rx_disable.svg) | 2026-12-30 |
| WF-017 | OP-018 - interrupt injection | Success: inject and clear | APB writes, injection bit, event, flag, interrupt | [figures/wf_017_irq_inject.svg](figures/wf_017_irq_inject.svg) | 2026-12-30 |

State labels in the figures leave out the prefix ENUM_ST_TX_ or ENUM_ST_RX_. The figures come from a cycle model of this specification, not from RTL.

Cycle table of an APB write to `uart_txdata` (n = first ACCESS cycle):

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| n-1 | `i_apb_psel` = 1, `i_apb_penable` = 0 | Address and controls are checked | `o_apb_pready` = 0 |
| n | `i_apb_penable` = 1 | `i_reg_wr_en` = 1 for one cycle | `o_apb_pready` = 0 (one wait state) |
| n+1 | Transfer still held | `reg_tx_push` = 1 and `i_tx_data` = byte | `o_apb_pready` = 1, `o_apb_pslverr` = 0 |
| n+2 | None: transfer has ended | Byte is in the FIFO | `o_tx_level` is 1 higher |

Cycle table of the end of a received frame (n = cycle of the stop bit sample):

| Cycle / event | Input condition | State/action | Output condition |
|---|---|---|---|
| n | `w_tick` = 1, `w_rx_line` = 1 | `w_rx_push` = 1 | No change yet |
| n+1 | None: internal | State ENUM_ST_RX_IDLE; `o_irq_event[0]` = 1 if the threshold is reached | `o_rx_level` is 1 higher |
| n+2 | None: internal | `uart_irq_raw.rx_thr` = 1 | `uart_irq_sts.rx_thr` = 1 if enabled |
| n+3 | None: internal | None | `o_int_uart` = 1 |

**WF-001** (OP-019): reset during a frame.

![WF-001 Reset](figures/wf_001_reset.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p........"
  },
  {
   "name": "i_rst_n_apb",
   "wave": "1.0...1..",
   "phase": 0
  },
  [
   "Outputs",
   {
    "name": "o_pad_uart_tx",
    "wave": "0.1......"
   },
   {
    "name": "o_int_uart",
    "wave": "1.0......"
   },
   {
    "name": "o_apb_pready",
    "wave": "0........"
   }
  ],
  [
   "Core",
   {
    "name": "reg_fsm_tx_current_state",
    "wave": "=.=......",
    "data": [
     "DATA",
     "IDLE"
    ]
   },
   {
    "name": "o_tx_level",
    "wave": "=.=......",
    "data": [
     "3",
     "0"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=.=......",
    "data": [
     "9",
     "0"
    ]
   },
   {
    "name": "i_irq_raw[2] (tx_thr)",
    "wave": "1.0....1."
   },
   {
    "name": "i_irq_en[4:0]",
    "wave": "=.=......",
    "data": [
     "0x1F",
     "0x00"
    ]
   }
  ]
 ],
 "head": {
  "text": "Asynchronous reset and release (OP-019)"
 },
 "foot": {
  "text": "Reset acts at once, without a clock edge; after release only the tx_thr condition is true (level 0 is below the threshold)"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-002** (OP-001): success.

![WF-002 Transmit FIFO write](figures/wf_002_tx_write.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p..........."
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01..0......."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.0......."
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x1..x......."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..x.......",
    "data": [
     "uart_txdata"
    ]
   },
   {
    "name": "i_apb_pwdata",
    "wave": "x=..x.......",
    "data": [
     "0x4B"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0..10......."
   }
  ],
  [
   "Core",
   {
    "name": "i_reg_wr_en",
    "wave": "0.10........"
   },
   {
    "name": "reg_tx_push",
    "wave": "0..10......."
   },
   {
    "name": "w_tick",
    "wave": "0.......10.."
   }
  ],
  [
   "Transmitter",
   {
    "name": "o_tx_level",
    "wave": "=...=....=..",
    "data": [
     "0",
     "1",
     "0"
    ]
   },
   {
    "name": "reg_fsm_tx_current_state",
    "wave": "=........=..",
    "data": [
     "IDLE",
     "START"
    ]
   },
   {
    "name": "o_pad_uart_tx",
    "wave": "1........0.."
   }
  ]
 ],
 "head": {
  "text": "Write one byte to the transmit FIFO (OP-001)"
 },
 "foot": {
  "text": "One wait state; the byte enters the FIFO two edges after the first ACCESS cycle; the start bit begins after the next w_tick"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-003** (OP-002): error: FIFO full.

![WF-003 Transmit FIFO write when full](figures/wf_003_tx_full.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p......."
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01..0..."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.0..."
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x1..x..."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..x...",
    "data": [
     "uart_txdata"
    ]
   },
   {
    "name": "i_apb_pwdata",
    "wave": "x=..x...",
    "data": [
     "0x4B"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0..10..."
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0......."
   }
  ],
  [
   "Core",
   {
    "name": "i_reg_wr_en",
    "wave": "0.10...."
   },
   {
    "name": "reg_tx_push",
    "wave": "0..10..."
   },
   {
    "name": "o_tx_full",
    "wave": "1......."
   },
   {
    "name": "o_tx_level",
    "wave": "=.......",
    "data": [
     "16"
    ]
   }
  ]
 ],
 "head": {
  "text": "Write to a full transmit FIFO is dropped (OP-002)"
 },
 "foot": {
  "text": "No bus error; the level stays 16 and the stored bytes do not change"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-004** (OP-003): success, bit level.

![WF-004 Transmit one frame](figures/wf_004_tx_frame.svg)

```wavedrom
{
 "signal": [
  {
   "name": "bit on the line",
   "wave": "x.==========x.",
   "data": [
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "stop"
   ]
  },
  [
   "Transmitter",
   {
    "name": "o_tx_level",
    "wave": "=.............",
    "data": [
     "0"
    ]
   },
   {
    "name": "reg_fsm_tx_current_state",
    "wave": "=.==.......==.",
    "data": [
     "IDLE",
     "START",
     "DATA",
     "STOP",
     "IDLE"
    ]
   },
   {
    "name": "o_pad_uart_tx",
    "wave": "1.01.010.101.."
   }
  ],
  {
   "name": "o_tx_busy",
   "wave": "0.1.........0."
  }
 ],
 "head": {
  "text": "One 8N1 frame, byte 0x4B, least significant bit first (OP-003)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; o_tx_busy lasts to the end of the stop bit"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-005** (OP-004, OP-005): corner: no gap, then disable.

![WF-005 Back-to-back transmit](figures/wf_005_tx_back_to_back.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_ctrl_tx_en",
   "wave": "01.|......0|...."
  },
  {
   "name": "bit on the line",
   "wave": "x==|=======|==x.",
   "data": [
    "start",
    "d0",
    "d7",
    "stop",
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d7",
    "stop"
   ]
  },
  [
   "Transmitter",
   {
    "name": "o_tx_level",
    "wave": "==.|..=....|....",
    "data": [
     "3",
     "2",
     "1"
    ]
   },
   {
    "name": "reg_fsm_tx_current_state",
    "wave": "===|.===...|.==.",
    "data": [
     "IDLE",
     "START",
     "DATA",
     "STOP",
     "START",
     "DATA",
     "STOP",
     "IDLE"
    ]
   },
   {
    "name": "o_pad_uart_tx",
    "wave": "101|0101010|1..."
   }
  ],
  {
   "name": "o_tx_busy",
   "wave": "01.|.......|..0."
  }
 ],
 "head": {
  "text": "Back-to-back frames, then transmitter off (OP-004, OP-005)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; no gap between frames; the running frame ends, the third byte stays in the FIFO"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-006** (OP-006): success, bit level.

![WF-006 Receive a good frame](figures/wf_006_rx_frame.svg)

```wavedrom
{
 "signal": [
  {
   "name": "bit on the line",
   "wave": "x==========x.",
   "data": [
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "stop"
   ]
  },
  [
   "Receiver",
   {
    "name": "i_pad_uart_rx",
    "wave": "101.010.101.."
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "==.......==..",
    "data": [
     "IDLE",
     "DATA",
     "STOP",
     "IDLE"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=.........=..",
    "data": [
     "7",
     "8"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "i_irq_raw[0] (rx_thr)",
    "wave": "0.........1.."
   },
   {
    "name": "o_int_uart",
    "wave": "0.........1.."
   }
  ]
 ],
 "head": {
  "text": "Receive a good frame, byte 0x4B (OP-006)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; the byte is stored at the middle of the stop bit; the level reaches the threshold 8"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-007** (OP-007): error: FIFO full.

![WF-007 Receive overrun](figures/wf_007_rx_overrun.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p........."
  },
  {
   "name": "w_tick",
   "wave": "10.10.10.1"
  },
  [
   "Receiver",
   {
    "name": "w_rx_line",
    "wave": "1........."
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "=...=.....",
    "data": [
     "STOP",
     "IDLE"
    ]
   },
   {
    "name": "w_rx_push",
    "wave": "0........."
   },
   {
    "name": "w_rx_lost",
    "wave": "0..10....."
   },
   {
    "name": "o_rx_level",
    "wave": "=.........",
    "data": [
     "16"
    ]
   }
  ],
  {
   "name": "o_irq_event[3]",
   "wave": "0..10....."
  },
  [
   "Interrupt",
   {
    "name": "i_irq_raw[3] (rxlost)",
    "wave": "0...1....."
   },
   {
    "name": "o_int_uart",
    "wave": "0....1...."
   }
  ]
 ],
 "head": {
  "text": "Good frame while the receive FIFO is full (OP-007)"
 },
 "foot": {
  "text": "Divisor 3 is used for the drawing; the new byte is dropped and the 16 stored bytes stay"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-008** (OP-008): error: low stop bit.

![WF-008 Framing error](figures/wf_008_rx_framing.svg)

```wavedrom
{
 "signal": [
  {
   "name": "bit on the line",
   "wave": "x==========x...",
   "data": [
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "stop=0"
   ]
  },
  [
   "Receiver",
   {
    "name": "i_pad_uart_rx",
    "wave": "101.010.10...1."
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "==.......==..=.",
    "data": [
     "IDLE",
     "DATA",
     "STOP",
     "WAIT",
     "IDLE"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=..............",
    "data": [
     "0"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "i_irq_raw[4] (frmerr)",
    "wave": "0.........1...."
   },
   {
    "name": "o_int_uart",
    "wave": "0.........1...."
   }
  ]
 ],
 "head": {
  "text": "Low stop bit: framing error, then wait for a high line (OP-008)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; one error for the whole low period; the byte is dropped"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-009** (OP-009): corner: short low pulse.

![WF-009 False start](figures/wf_009_rx_false_start.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p................."
  },
  [
   "Receiver",
   {
    "name": "i_pad_uart_rx",
    "wave": "1.0....1.........."
   },
   {
    "name": "w_rx_line",
    "wave": "1...0....1........"
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "=....=.......=....",
    "data": [
     "IDLE",
     "START",
     "IDLE"
    ]
   },
   {
    "name": "reg_rx_tick_cnt",
    "wave": "=.....========....",
    "data": [
     "0",
     "1",
     "2",
     "3",
     "4",
     "5",
     "6",
     "7",
     "0"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=.................",
    "data": [
     "0"
    ]
   }
  ],
  {
   "name": "o_irq_event[4:0]",
   "wave": "=.................",
   "data": [
    "0x00"
   ]
  }
 ],
 "head": {
  "text": "Short low pulse is rejected (OP-009)"
 },
 "foot": {
  "text": "Divisor 1 is used, so one column is one tick (1/16 bit); no byte and no event result"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-010** (OP-010, OP-011): success, then empty read.

![WF-010 Read a received byte](figures/wf_010_rx_read.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p........"
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01..01..0"
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.0.1.0"
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x0..x0..x"
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..x=..x",
    "data": [
     "uart_rxdata",
     "uart_rxdata"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0..10..10"
   },
   {
    "name": "o_apb_prdata",
    "wave": "x..=x..=x",
    "data": [
     "valid,0x4B",
     "0"
    ]
   }
  ],
  [
   "Core",
   {
    "name": "i_reg_rd_en",
    "wave": "0.10..10."
   },
   {
    "name": "w_rx_pop",
    "wave": "0.10..10."
   },
   {
    "name": "o_rx_valid",
    "wave": "1..0....."
   },
   {
    "name": "o_rx_level",
    "wave": "=..=.....",
    "data": [
     "1",
     "0"
    ]
   }
  ]
 ],
 "head": {
  "text": "Read the last byte, then read an empty FIFO (OP-010, OP-011)"
 },
 "foot": {
  "text": "The second read returns valid = 0 and data = 0 and removes nothing"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-011** (OP-012): corner: timeout limit.

![WF-011 Receive timeout](figures/wf_011_rx_timeout.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p....|...|........."
  },
  {
   "name": "w_rx_push",
   "wave": "010..|...|........."
  },
  {
   "name": "w_rx_pop",
   "wave": "0....|...|.10......"
  },
  {
   "name": "o_rx_level",
   "wave": "=.=..|...|..=......",
   "data": [
    "0",
    "1",
    "0"
   ]
  },
  {
   "name": "reg_rx_idle_cnt",
   "wave": "=..==|===|..=......",
   "data": [
    "0",
    "1",
    "2",
    "638",
    "639",
    "640",
    "0"
   ]
  },
  {
   "name": "o_irq_event[1]",
   "wave": "0....|..1|..0......"
  },
  {
   "name": "i_reg_wr_en (uart_irq_raw)",
   "wave": "0....|...|....10..."
  },
  [
   "Interrupt",
   {
    "name": "i_irq_raw[1] (rxidle)",
    "wave": "0....|...|1....0..."
   },
   {
    "name": "o_int_uart",
    "wave": "0....|...|1.....0.."
   }
  ]
 ],
 "head": {
  "text": "Receive idle timeout after 40 bit times (OP-012)"
 },
 "foot": {
  "text": "Divisor 1 is used, so one column is one tick; reading the byte removes the condition, then software clears the flag"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-012** (OP-013): success: set, service, clear.

![WF-012 Threshold interrupts](figures/wf_012_threshold_irq.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p.....|........."
  },
  {
   "name": "w_rx_push",
   "wave": "010...|........."
  },
  {
   "name": "w_rx_pop",
   "wave": "0.....|.10......"
  },
  {
   "name": "o_rx_level",
   "wave": "=.=...|..=......",
   "data": [
    "7",
    "8",
    "7"
   ]
  },
  {
   "name": "o_irq_event[0]",
   "wave": "0.1...|..0......"
  },
  {
   "name": "i_reg_wr_en (uart_irq_raw)",
   "wave": "0.....|....10..."
  },
  [
   "Interrupt",
   {
    "name": "i_irq_raw[0] (rx_thr)",
    "wave": "0..1..|.....0..."
   },
   {
    "name": "o_int_uart",
    "wave": "0...1.|......0.."
   }
  ]
 ],
 "head": {
  "text": "Receive threshold interrupt, service and clear (OP-013)"
 },
 "foot": {
  "text": "The flag can be cleared only after the level is below the threshold (8 in this figure)"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-013** (OP-014): error, then success.

![WF-013 Rejected APB access](figures/wf_013_apb_error.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p..........."
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01.01.01..0."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.10.10.1.0."
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x1.x1.x1..x."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=.x=.x=..x.",
    "data": [
     "uart_baud",
     "uart_baud+2",
     "uart_baud"
    ]
   },
   {
    "name": "i_apb_pstrb",
    "wave": "x=.x=.x=..x.",
    "data": [
     "0011",
     "1111",
     "1111"
    ]
   },
   {
    "name": "i_apb_pwdata",
    "wave": "x=.x=.x=..x.",
    "data": [
     "0x36",
     "0x36",
     "0x36"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0.10.10..10."
   },
   {
    "name": "o_apb_pslverr",
    "wave": "0.1.....0..."
   }
  ],
  {
   "name": "i_reg_wr_en",
   "wave": "0.......10.."
  },
  {
   "name": "i_baud_div",
   "wave": "=........=..",
   "data": [
    "27",
    "54"
   ]
  }
 ],
 "head": {
  "text": "Rejected accesses change nothing; a full-word access works (OP-014)"
 },
 "foot": {
  "text": "Partial strobe and misaligned address: error without wait state; o_apb_pslverr keeps its value until the next SETUP cycle"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-014** (OP-015): success, bit level.

![WF-014 Loopback](figures/wf_014_loopback.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_ctrl_loopback_en",
   "wave": "1............"
  },
  {
   "name": "bit on the line",
   "wave": "x==========x.",
   "data": [
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "stop"
   ]
  },
  {
   "name": "reg_tx_serial",
   "wave": "101.010.101.."
  },
  {
   "name": "o_pad_uart_tx",
   "wave": "1............"
  },
  {
   "name": "w_rx_line",
   "wave": "101.010.101.."
  },
  {
   "name": "reg_fsm_rx_current_state",
   "wave": "==.......==..",
   "data": [
    "IDLE",
    "DATA",
    "STOP",
    "IDLE"
   ]
  },
  {
   "name": "o_rx_level",
   "wave": "=.........=..",
   "data": [
    "0",
    "1"
   ]
  }
 ],
 "head": {
  "text": "Loopback of byte 0x4B (OP-015)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; the transmit pin stays high and the receive pin is ignored"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-015** (OP-016): success.

![WF-015 FIFO clear](figures/wf_015_fifo_clear.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p......."
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01..0..."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.0..."
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x1..x..."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..x...",
    "data": [
     "uart_cmd"
    ]
   },
   {
    "name": "i_apb_pwdata",
    "wave": "x=..x...",
    "data": [
     "0x03"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0..10..."
   }
  ],
  [
   "Core",
   {
    "name": "i_tx_clear",
    "wave": "0..10..."
   },
   {
    "name": "i_rx_clear",
    "wave": "0..10..."
   },
   {
    "name": "o_tx_clear_done",
    "wave": "0..10..."
   },
   {
    "name": "o_rx_clear_done",
    "wave": "0..10..."
   },
   {
    "name": "o_tx_level",
    "wave": "=...=...",
    "data": [
     "5",
     "0"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=...=...",
    "data": [
     "9",
     "0"
    ]
   }
  ]
 ],
 "head": {
  "text": "Clear both FIFOs (OP-016)"
 },
 "foot": {
  "text": "The command bits return to 0 by themselves after one cycle"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-016** (OP-017): corner: disable in a frame.

![WF-016 Receiver disable](figures/wf_016_rx_disable.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_ctrl_rx_en",
   "wave": "1.....0....."
  },
  {
   "name": "bit on the line",
   "wave": "x==========x",
   "data": [
    "start",
    "d0",
    "d1",
    "d2",
    "d3",
    "d4",
    "d5",
    "d6",
    "d7",
    "stop"
   ]
  },
  [
   "Receiver",
   {
    "name": "i_pad_uart_rx",
    "wave": "101.010.101."
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "==....=.....",
    "data": [
     "IDLE",
     "DATA",
     "IDLE"
    ]
   },
   {
    "name": "o_rx_level",
    "wave": "=...........",
    "data": [
     "2"
    ]
   }
  ],
  {
   "name": "o_rx_busy",
   "wave": "01....0....."
  },
  {
   "name": "i_irq_raw[4] (frmerr)",
   "wave": "0..........."
  }
 ],
 "head": {
  "text": "Receiver switched off inside a frame (OP-017)"
 },
 "foot": {
  "text": "Each column is one bit time and shows the values at its end; the partial frame is dropped without a flag and the stored bytes stay"
 },
 "config": {
  "hscale": 2
 }
}
```

**WF-017** (OP-018): success: inject and clear.

![WF-017 Interrupt injection](figures/wf_017_irq_inject.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p.............."
  },
  [
   "APB4",
   {
    "name": "i_apb_psel",
    "wave": "01..0..1..0...."
   },
   {
    "name": "i_apb_penable",
    "wave": "0.1.0...1.0...."
   },
   {
    "name": "i_apb_pwrite",
    "wave": "x1..x..1..x...."
   },
   {
    "name": "i_apb_paddr",
    "wave": "x=..x..=..x....",
    "data": [
     "uart_irq_inj",
     "uart_irq_raw"
    ]
   },
   {
    "name": "i_apb_pwdata",
    "wave": "x=..x..=..x....",
    "data": [
     "0x08",
     "0x08"
    ]
   },
   {
    "name": "o_apb_pready",
    "wave": "0..10....10...."
   }
  ],
  [
   "Core",
   {
    "name": "i_irq_inj[3] (rxlost)",
    "wave": "0..1..........."
   },
   {
    "name": "o_irq_event[3]",
    "wave": "0..10.........."
   }
  ],
  [
   "Interrupt",
   {
    "name": "i_irq_raw[3] (rxlost)",
    "wave": "0...1....0....."
   },
   {
    "name": "o_int_uart",
    "wave": "0....1....0...."
   }
  ]
 ],
 "head": {
  "text": "Software injects an event, then clears the flag (OP-018)"
 },
 "foot": {
  "text": "Only the rising edge of the injection bit sets the flag, so the clear works while the bit is still 1"
 },
 "config": {
  "hscale": 2
 }
}
```

### 10.4 Arbitration, buffering, and throughput

- There is no arbitration: the FIFOs have one writer and one reader each.
- Transmit: one byte every 160 x D cycles without gaps, which is 86.4 us or 11574 bytes per second at D = 27. Software must write a new byte within that time after the FIFO becomes empty to keep the line full.
- Receive: the same rate. With `uart_fifo_thr.rx_thr` = 8, software has the time of 8 further frames (691 us at D = 27) until the FIFO is full, and one further frame before a byte is lost.
- The bus can write or read one byte every 3 cycles, which is 1440 times faster than the line at D = 27.
- FIFO acceptance uses the level before the clock edge. A push at level 16 is rejected even when a pop happens on the same edge.

| Collision ID | Events and coincidence condition | State, configuration and clock edge | Priority / combined action | Final values, holds and observation cycle | Governing requirement / section | SVA applicability |
|---|---|---|---|---|---|---|
| COL-001 | Receive byte stored and byte read | CFG-BASE; Receive level 1 to 15; same edge | Both take effect | Level unchanged; new byte at the tail, oldest byte removed; next cycle | REQ-FUNC-009 | Required |
| COL-002 | Good frame ends and byte is read | CFG-BASE; Receive level 16; same edge | Read takes effect; new byte is dropped, because acceptance uses the level before the edge | Level 15; `uart_irq_raw.rxlost` = 1; next cycle | REQ-ERR-002 | Required |
| COL-003 | Receive byte stored and byte read | CFG-BASE; Receive level 0; same edge | New byte is stored; the read returns empty | Level 1; read returned valid = 0 and data = 0; next cycle | REQ-FUNC-009 | Required |
| COL-004 | Receive byte stored and `uart_cmd.rx_clear` | CFG-BASE; Any receive level; same edge | Clear wins; the new byte is discarded without an overrun flag, except that a full FIFO before the edge still reports the overrun | Level 0; next cycle | REQ-FUNC-012 | Required |
| COL-005 | Transmit byte written and byte taken by the transmitter | CFG-BASE; Transmit level 1 to 15; same edge | Both take effect | Level unchanged; order kept; next cycle | REQ-FUNC-002 | Required |
| COL-006 | Frame start and `uart_cmd.tx_clear` | CFG-BASE; Transmit level 1 to 16; same edge | The frame starts with the byte at the head; all other bytes are discarded | Transmitter busy with that byte; level 0; next cycle | REQ-FUNC-012 | Required |
| COL-007 | Event and software clear of the same `uart_irq_raw` field | CFG-BASE; Any state; same edge | The event wins | Field stays 1; next cycle; software clears again later | REQ-INT-001 | Required |
| COL-008 | Receiver disabled and stop bit sample | CFG-BASE; `i_ctrl_rx_en` = 0 in the sample cycle; same edge | Disable wins | No byte stored, no error flag, receiver idle; next cycle | REQ-FUNC-013 | Required |
| COL-009 | Transmitter disabled and tick that would start a frame | CFG-BASE; `i_ctrl_tx_en` = 0 in the tick cycle; same edge | Disable wins | No frame starts; the byte stays in the FIFO; next cycle | REQ-FUNC-004 | Required |
| COL-010 | 640th idle tick and accepted byte or read | CFG-BASE; Receive level above 0, counter at 639; same edge | The accepted byte or the read wins; both also win over a counter that already holds 640 | Counter 0 and no new timeout; next cycle | REQ-FUNC-010 | Required |
| COL-011 | Injection edge and software clear of the same flag | CFG-BASE; Unreachable: both come from separate APB writes, and an APB write takes at least 3 clock cycles, so the injection edge ends before the next write event | Unreachable by this invariant | The flag is set first; the later write clears it | REQ-INT-003 | Alternative: TEST-014 - the coincidence is unreachable, so the test shows the order of the two writes |
| COL-012 | Byte written while full and byte taken by the transmitter | CFG-BASE; Transmit level 16; same edge | The transmitter takes its byte; the written byte is dropped, because acceptance uses the level before the edge | Level 15; next cycle | REQ-ERR-001 | Required |

Three events on one edge follow from the same rules: `i_ctrl_rx_en` = 0 is applied first, then the FIFO clear, then push and pop. A read of `uart_rxdata` and a write to `uart_cmd` cannot coincide, because both use the one APB port.

### 10.5 Memories and storage

| Storage ID | Kind | Depth × width | Ports | Read latency | Write mask | Reset/init | ECC/parity | Implementation |
|---|---|---|---|---|---|---|---|---|
| MEM-001 | Transmit FIFO array | 16 x 8 | 1 write, 1 read | 0 cycles (combinational read) | None: whole byte | No reset; hidden while empty | None: not required | Flip-flops |
| MEM-002 | Receive FIFO array | 16 x 8 | 1 write, 1 read | 0 cycles (combinational read) | None: whole byte | No reset; hidden while empty | None: not required | Flip-flops |

A read of the place that is written on the same edge cannot happen: at level 0 the read data is forced to 0, and at level 1 to 15 the two addresses differ. No memory compiler and no wrapper is needed.

## 11. Register and programming model

### 11.1 CSR specification source

The registers are defined only in the workbook. This document uses register and field names and does not repeat offsets, widths, access types or reset values.

| Item | Specification |
|---|---|
| CSR workbook file | [VLSIT_UART_CSR.xlsx](VLSIT_UART_CSR.xlsx), made from [src/uart_csr.json](src/uart_csr.json) |
| Sheet used for this IP | `CSR` |
| Workbook revision / date | 2026-12-30 |
| CSR generator | APB-CSR-Generator, canonical version 3.0 or later, or embedded version 2.5 or later, because the register event sideband is on (`https://github.com/nguyenquanicd/APB-CSR-Generator`); the source code of version 3.7 was read for the timing in this document (OI-004) |
| CSR module name | `m_vlsit_csr_uart` |
| Register prefix | `uart` (user, 2026-12-30) |
| IP version | 1.0 (user, 2026-12-30) |
| Asynchronous | 0 = one clock |
| APB clock and register clock | Both `i_clk_apb` (CLK-APB); `i_clk_reg` and `i_rst_n_reg` are connected to `i_clk_apb` and `i_rst_n_apb` |
| Register event sideband | 1 = `o_reg_wr_en`, `o_reg_wr_addr`, `o_reg_rd_en`, `o_reg_rd_addr` are present; set in the workbook cell `Register Event Sideband`, sheet `CSR`, row 9 |
| Source of `i_protect_en` and `i_slverr_en` | Constants from `u_vlsit_tie_1`: 0 and 1 (ASM-013, ASM-010) |

### 11.2 Software sequences

In all tables the interface is the APB4 port, and every write is a full 32-bit write. M = mandatory, O = optional or conditional. Baud values are for a 50 MHz clock.

#### 11.2.1 Basic programming and use flow

**Scope and prerequisites:** the complete life of the port from reset to switch-off. The clock runs and reset is released.

**Limitations:** one software thread uses the port. A second thread needs a lock in software.

<!-- FLOW-DIAGRAM:uart-use -->
![Basic programming and use flow](figures/uart_programming_flow.svg)

```json
{
  "title": "Programming flow of m_uart_top",
  "out_name": "uart_programming_flow.drawio",
  "nodes": [
    {
      "id": "S01",
      "kind": "step",
      "option": "M",
      "text": "Read the version register"
    },
    {
      "id": "S02",
      "kind": "step",
      "option": "M",
      "text": "Disable both engines and wait for transmit idle"
    },
    {
      "id": "S03",
      "kind": "step",
      "option": "M",
      "text": "Write the baud rate divisor"
    },
    {
      "id": "S04",
      "kind": "step",
      "option": "M",
      "text": "Clear both FIFOs"
    },
    {
      "id": "S05",
      "kind": "decision",
      "option": "M",
      "text": "Interrupts wanted?"
    },
    {
      "id": "S06",
      "kind": "step",
      "option": "O",
      "text": "Set thresholds, clear flags, enable interrupts"
    },
    {
      "id": "S07",
      "kind": "step",
      "option": "M",
      "text": "Enable transmitter and receiver"
    },
    {
      "id": "S08",
      "kind": "decision",
      "option": "M",
      "text": "Byte to send?"
    },
    {
      "id": "S09",
      "kind": "step",
      "option": "O",
      "text": "Check room and write the byte"
    },
    {
      "id": "S10",
      "kind": "decision",
      "option": "M",
      "text": "Byte received?"
    },
    {
      "id": "S11",
      "kind": "step",
      "option": "O",
      "text": "Read the byte"
    },
    {
      "id": "S12",
      "kind": "decision",
      "option": "M",
      "text": "Stop the UART?"
    },
    {
      "id": "S13",
      "kind": "step",
      "option": "O",
      "text": "Wait for transmit end and disable"
    }
  ],
  "edges": [
    {
      "src": "S01",
      "dst": "S02"
    },
    {
      "src": "S02",
      "dst": "S03"
    },
    {
      "src": "S03",
      "dst": "S04"
    },
    {
      "src": "S04",
      "dst": "S05"
    },
    {
      "src": "S05",
      "dst": "S06",
      "label": "yes",
      "exit": "right",
      "entry": "left"
    },
    {
      "src": "S05",
      "dst": "S07",
      "label": "no"
    },
    {
      "src": "S06",
      "dst": "S07",
      "exit": "bottom",
      "entry": "right"
    },
    {
      "src": "S07",
      "dst": "S08"
    },
    {
      "src": "S08",
      "dst": "S09",
      "label": "yes",
      "exit": "right",
      "entry": "left"
    },
    {
      "src": "S08",
      "dst": "S10",
      "label": "no"
    },
    {
      "src": "S09",
      "dst": "S10",
      "exit": "bottom",
      "entry": "right"
    },
    {
      "src": "S10",
      "dst": "S11",
      "label": "yes",
      "exit": "left",
      "entry": "right"
    },
    {
      "src": "S10",
      "dst": "S12",
      "label": "no"
    },
    {
      "src": "S11",
      "dst": "S12",
      "exit": "bottom",
      "entry": "left"
    },
    {
      "src": "S12",
      "dst": "S13",
      "label": "yes"
    },
    {
      "src": "S12",
      "dst": "S08",
      "label": "no",
      "exit": "right",
      "entry": "left"
    }
  ],
  "layout": {
    "columns": {
      "S01": 1,
      "S02": 1,
      "S03": 1,
      "S04": 1,
      "S05": 1,
      "S06": 2,
      "S07": 1,
      "S08": 1,
      "S09": 2,
      "S10": 1,
      "S11": 0,
      "S12": 1,
      "S13": 1
    },
    "ranks": {
      "S01": 0,
      "S02": 1,
      "S03": 2,
      "S04": 3,
      "S05": 4,
      "S06": 4,
      "S07": 5,
      "S08": 6,
      "S09": 6,
      "S10": 7,
      "S11": 7,
      "S12": 8,
      "S13": 9
    },
    "row_gap": 80
  }
}
```

*Figure 11-1. Basic programming and use flow. Source: `figures/uart_programming_flow.drawio` (draw.io, VLSIT library, generated by `vlsit_flow_diagram.py`).*
<!-- /FLOW-DIAGRAM:uart-use -->

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| S01 | Read the version register | M | APB read | `uart_version`; read 1.0 | Checks that the driver fits the hardware |
| S02 | Disable both engines and wait for transmit idle | M | APB write, then APB read | `uart_ctrl.tx_en` = 0, `uart_ctrl.rx_en` = 0; poll `uart_sts.tx_busy` until 0 | A divisor change during a frame would damage it |
| S03 | Write the baud rate divisor | M | APB write | `uart_baud.div` = 27 for 115200 baud (other rates: section 9) | Sets the tick rate |
| S04 | Clear both FIFOs | M | APB write | `uart_cmd.tx_clear` = 1, `uart_cmd.rx_clear` = 1 | Removes old bytes; the fields return to 0 by themselves |
| S05 | Interrupts wanted? | M | Software decision | N/A: no register access | Chooses interrupt or polled use |
| S06 | Set thresholds, clear flags, enable interrupts | O | APB write | `uart_fifo_thr`, then `uart_irq_raw` = 1 in all event fields, then the wanted `uart_irq_en` fields = 1 | Only for interrupt use; leave `uart_irq_en.tx_thr` = 0 until there is data to send |
| S07 | Enable transmitter and receiver | M | APB write | `uart_ctrl.tx_en` = 1, `uart_ctrl.rx_en` = 1 | The port is ready |
| S08 | Byte to send? | M | Software decision | N/A: no register access | Start of the main loop |
| S09 | Check room and write the byte | O | APB read, then APB write | `uart_sts.tx_full` = 0, then `uart_txdata.data` = byte | Only when there is a byte; a write to a full FIFO is lost |
| S10 | Byte received? | M | APB read | `uart_sts.rx_empty` = 0 means yes | Checks the receive FIFO |
| S11 | Read the byte | O | APB read | `uart_rxdata`; use `uart_rxdata.data` if `uart_rxdata.valid` = 1 | Only when a byte is there; the read removes it |
| S12 | Stop the UART? | M | Software decision | N/A: no register access | No: back to S08 |
| S13 | Wait for transmit end and disable | O | APB read, then APB write | poll `uart_sts.tx_empty` = 1 and `uart_sts.tx_busy` = 0, then `uart_ctrl.tx_en` = 0, `uart_ctrl.rx_en` = 0 | Only for switch-off; makes sure that the last byte is sent |

#### 11.2.2 Initialization

**Scope and prerequisites:** brings the port from reset or from any earlier use to the ready state. The clock runs.

**Limitations:** the wait in I02 takes up to one frame (86.4 us at 115200 baud). A receiver that is enabled in the middle of a frame of the other side can report a framing error or a wrong first byte.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| I01 | Read the version | M | APB read | `uart_version`; read 1.0 | Checks the hardware version |
| I02 | Disable and wait | M | APB write, then APB read | `uart_ctrl` fields = 0; poll `uart_sts.tx_busy` until 0 | Safe state for a divisor change |
| I03 | Set the baud rate | M | APB write | `uart_baud.div` = value from section 9 | Bit time of both directions |
| I04 | Clear the FIFOs | M | APB write | `uart_cmd.tx_clear` = 1, `uart_cmd.rx_clear` = 1 | Empty FIFOs |
| I05 | Set thresholds | O | APB write | `uart_fifo_thr.rx_thr` = 8, `uart_fifo_thr.tx_thr` = 4 | Only when other values are needed or interrupts are used |
| I06 | Clear old flags | M | APB write | `uart_irq_raw`: write 1 to all event fields | No old event starts an interrupt; `uart_irq_raw.tx_thr` is set again at once because the FIFO is empty |
| I07 | Enable | M | APB write | `uart_ctrl.tx_en` = 1, `uart_ctrl.rx_en` = 1, `uart_ctrl.loopback_en` = 0 | Port ready 1 cycle later; the first start bit follows on a tick |

#### 11.2.3 Interrupt service

**Scope and prerequisites:** setup and service of `o_int_uart`. Initialization is complete and the interrupt controller of the SoC is set up.

**Limitations:** a level event stays active until its cause is removed, so the order serve, then clear is mandatory. The service routine has 691 us at 115200 baud and threshold 8 before the receive FIFO is full.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| V01 | Enable the events | M | APB write | `uart_irq_en.rx_thr`, `uart_irq_en.rxidle`, `uart_irq_en.rxlost`, `uart_irq_en.frmerr` = 1 | `uart_irq_en.tx_thr` is set only while there is data to send |
| V02 | Find the cause | M | APB read | `uart_irq_sts` | Shows only enabled events |
| V03 | Read received bytes | O | APB read | `uart_rxdata` until `uart_rxdata.valid` = 0 | For `uart_irq_sts.rx_thr` or `uart_irq_sts.rxidle`; removes the condition |
| V04 | Write bytes to send | O | APB write | `uart_txdata.data` while `uart_sts.tx_full` = 0; `uart_irq_en.tx_thr` = 0 when nothing is left | For `uart_irq_sts.tx_thr`; removes the condition or masks it |
| V05 | Report errors | O | Software action | N/A: software counters only | For `uart_irq_sts.rxlost` or `uart_irq_sts.frmerr` |
| V06 | Clear the served flags | M | APB write | `uart_irq_raw`: write 1 to the fields served in V03 to V05 | An event that comes later sets its flag again, so none is lost |
| V07 | Check again | M | APB read | `uart_irq_sts`; return when it is 0, otherwise go to V03 | `o_int_uart` goes to 0 one cycle after the last flag |

#### 11.2.4 DMA

The IP has no DMA request signal and no DMA registers (user, 2026-12-30: debug port, no DMA mode). At 115200 baud the CPU handles at most about 11574 bytes per second, which the two FIFOs and the threshold interrupts cover. A SoC that has a DMA controller with software-triggered transfers can move up to 16 bytes at a time through `uart_txdata`; this use is outside this specification. If DMA becomes necessary, a new IP version shall add request signals.

#### 11.2.5 Mode 1: polled transmit

**Scope and prerequisites:** sends a text without interrupts, for example the first lines of a boot loader. Initialization is complete with `uart_ctrl.tx_en` = 1.

**Limitations:** the CPU waits while the FIFO is full, up to 86.4 us for each byte at 115200 baud.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| A01 | Check room | M | APB read | poll `uart_sts.tx_full` until 0 | A write to a full FIFO is lost |
| A02 | Write the byte | M | APB write | `uart_txdata.data` = byte | Repeat from A01 for all bytes |
| A03 | Wait for the end | O | APB read | poll `uart_sts.tx_empty` = 1 and `uart_sts.tx_busy` = 0 | Needed before a reset, a clock stop or a baud change |

#### 11.2.6 Mode 2: polled receive

**Scope and prerequisites:** reads bytes in a main loop. Initialization is complete with `uart_ctrl.rx_en` = 1.

**Limitations:** the loop shall come back within 1.38 ms at 115200 baud (16 frames), otherwise bytes are lost.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| B01 | Read data | M | APB read | `uart_rxdata` | One access gives the byte and its valid bit |
| B02 | Use the byte | O | Software action | N/A: the value comes from B01 | Only when `uart_rxdata.valid` = 1; then repeat B01 |
| B03 | Check errors | O | APB read, then APB write | `uart_irq_raw.rxlost`, `uart_irq_raw.frmerr`; write 1 to clear | Shows lost or damaged bytes; works without enabled interrupts |

#### 11.2.7 Mode 3: interrupt transmit

**Scope and prerequisites:** sends a long text while the CPU does other work. Initialization is complete and the service routine of 11.2.3 is active.

**Limitations:** the text buffer belongs to the driver until the last byte is written.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| D01 | Fill the FIFO | M | APB write | `uart_txdata.data`, up to 16 bytes while `uart_sts.tx_full` = 0 | First part of the text |
| D02 | Enable the transmit event | O | APB write | `uart_irq_en.tx_thr` = 1 | Only when bytes remain |
| D03 | Refill in the service routine | O | APB write | `uart_txdata.data`, then `uart_irq_raw.tx_thr`: write 1 | Runs at each threshold event; with threshold 4 there are 4 frames (346 us) left to react |
| D04 | Stop the event | M | APB write | `uart_irq_en.tx_thr` = 0 | Mandatory after the last byte, otherwise the interrupt stays active with an empty FIFO |

#### 11.2.8 Mode 4: interrupt receive

**Scope and prerequisites:** receives typed commands and pasted text while the CPU does other work. Initialization is complete with `uart_ctrl.rx_en` = 1.

**Limitations:** the bytes arrive in software at the threshold or 40 bit times after the last byte, not one by one.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| E01 | Set the threshold | M | APB write | `uart_fifo_thr.rx_thr` = 8 | Half of the FIFO; the other half covers the reaction time |
| E02 | Enable the receive events | M | APB write | `uart_irq_en.rx_thr`, `uart_irq_en.rxidle`, `uart_irq_en.rxlost`, `uart_irq_en.frmerr` = 1 | The timeout event covers fewer than 8 bytes |
| E03 | Read all bytes | M | APB read | `uart_rxdata` until `uart_rxdata.valid` = 0 | In the service routine |
| E04 | Clear the flags | M | APB write | `uart_irq_raw`: write 1 to the served fields | After E03, because the conditions must be gone |
| E05 | Leave the mode | O | APB write | `uart_irq_en` receive fields = 0 | For a change to polled use |

#### 11.2.9 Mode 5: loopback self-test

**Scope and prerequisites:** tests the port without a cable. Both engines are idle and disabled.

**Limitations:** `o_pad_uart_tx` stays at 1 and the receive pin is ignored, so the test does not cover the pads and the synchronizer. Do not change `uart_ctrl.loopback_en` during a frame.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| L01 | Clear the FIFOs | M | APB write | `uart_cmd.tx_clear` = 1, `uart_cmd.rx_clear` = 1 | Known start |
| L02 | Enable loopback and both engines | M | APB write | `uart_ctrl.loopback_en` = 1, `uart_ctrl.tx_en` = 1, `uart_ctrl.rx_en` = 1 | One write sets all three fields |
| L03 | Send a test byte | M | APB write | `uart_txdata.data` = 0x55, then 0xAA, 0x00, 0xFF | Covers all bit values |
| L04 | Wait and read | M | APB read | poll `uart_sts.rx_empty` until 0, then `uart_rxdata` | Wait at most 2 frames for each byte; a longer time is a fault |
| L05 | Compare | M | Software action | N/A: software comparison | A difference is a fault of the IP or of the clock setting |
| L06 | Leave loopback | M | APB read, then APB write | poll `uart_sts.tx_busy` until 0, then `uart_ctrl` fields = 0 and both FIFOs cleared | Continue with 11.2.2 |

#### 11.2.10 Baud rate change

**Scope and prerequisites:** changes the rate while the port is in use. The other side changes its rate at an agreed time.

**Limitations:** bytes that arrive during the change are lost.

| No. | Step | Option (M/O) | Interface | CSR | Description |
|---|---|---|---|---|---|
| C01 | Finish sending | M | APB read | poll `uart_sts.tx_empty` = 1 and `uart_sts.tx_busy` = 0 | The last frame keeps the old rate |
| C02 | Disable | M | APB write | `uart_ctrl.tx_en` = 0, `uart_ctrl.rx_en` = 0 | Both engines idle |
| C03 | Write the divisor | M | APB write | `uart_baud.div` = new value | Takes effect with the next enable |
| C04 | Clear received bytes | O | APB write | `uart_cmd.rx_clear` = 1 | Only when unread bytes shall be dropped |
| C05 | Enable | M | APB write | `uart_ctrl.tx_en` = 1, `uart_ctrl.rx_en` = 1 | New rate active |

### 11.3 CSR connection to the design

| Workbook register.field | Direction at the CSR | Design signal | Clock domain of the signal | Behavior notes |
|---|---|---|---|---|
| `uart_version.ver_major`, `uart_version.ver_minor` | status in | Constants from `u_vlsit_tie_0` (`m_vlsit_tie`) | CLK-APB | Library tie cells drive both fields; no flip-flop |
| `uart_ctrl.tx_en` | control out | `i_ctrl_tx_en` | CLK-APB | 0 lets a running frame end |
| `uart_ctrl.rx_en` | control out | `i_ctrl_rx_en` | CLK-APB | 0 drops a running frame at once |
| `uart_ctrl.loopback_en` | control out | `i_ctrl_loopback_en` | CLK-APB | Change only when both engines are idle |
| `uart_baud.div` | control out | `i_baud_div` | CLK-APB | Change only when both engines are idle |
| `uart_fifo_thr.tx_thr`, `uart_fifo_thr.rx_thr` | control out | `i_tx_thr`, `i_rx_thr` | CLK-APB | Can change at any time; the condition follows in the same cycle |
| `uart_cmd.tx_clear`, `uart_cmd.rx_clear` | control out and hardware load | `i_tx_clear`, `i_rx_clear`; load enable `o_tx_clear_done`, `o_rx_clear_done`; load value constant 0 | CLK-APB | 1 for one cycle. The load happens one cycle after the write, and the next bus write is at least 3 cycles later, so load and write never meet |
| `uart_sts` (all fields) | status in | `o_tx_level`, `o_rx_level`, `o_tx_busy`, `o_rx_busy`, `o_tx_empty`, `o_tx_full`, `o_rx_empty`, `o_rx_full` | CLK-APB | All fields are sampled in the same cycle, so they belong together |
| `uart_txdata.data` | control out | `i_tx_data`; pushed one cycle after the register write event | CLK-APB | A read returns the last written byte, not a received byte |
| `uart_rxdata.data`, `uart_rxdata.valid` | status in | `o_rx_data`, `o_rx_valid`; popped by the register read event | CLK-APB | The sampled value is the one before the pop |
| `uart_irq_raw.rx_thr`, `uart_irq_raw.rxidle`, `uart_irq_raw.tx_thr`, `uart_irq_raw.rxlost`, `uart_irq_raw.frmerr` | hardware load and control out | `o_irq_event[4:0]` drives load value and load enable; flags return on `i_irq_raw[4:0]` | CLK-APB | Bit order 4 to 0: frmerr, rxlost, tx_thr, rxidle, rx_thr. The load wins over a software clear |
| `uart_irq_en` (all event fields) | control out | `i_irq_en[4:0]` | CLK-APB | Same bit order; masks only `o_int_uart` and `uart_irq_sts` |
| `uart_irq_inj` (all event fields) | control out | `i_irq_inj[4:0]` | CLK-APB | Same bit order; the core uses the rising edge |
| `uart_irq_sts` (all event fields) | status in | `o_irq_sts[4:0]` | CLK-APB | `uart_irq_raw` AND `uart_irq_en` |

The event sideband connects `o_reg_wr_en`, `o_reg_wr_addr`, `o_reg_rd_en` and `o_reg_rd_addr` to the inputs `i_reg_wr_en`, `i_reg_wr_addr`, `i_reg_rd_en` and `i_reg_rd_addr` of the core. The core compares the address with the workbook offsets of `uart_txdata` and `uart_rxdata`. The inputs `i_protect_en` (0) and `i_slverr_en` (1) come from the instance `u_vlsit_tie_1` of `m_vlsit_tie`: bit 0 is `i_protect_en`, bit 1 is `i_slverr_en`, so its value is 2.

### 11.4 APB access behavior of the CSR

| Case | Behavior |
|---|---|
| Normal read or write | `o_apb_pready` after 1 wait state |
| Write with PSTRB not all ones | `o_apb_pslverr` = 1, no wait state, no change |
| Address not word aligned | `o_apb_pslverr` = 1, no wait state, no change and no register event |
| Aligned address that is not a register | No error; read returns 0; write is ignored |
| Non-secure access (PPROT[1] = 1) | Accepted, because `i_protect_en` = 0 |
| Reserved bits | Read as 0; write ignored |
| Reset | Registers take the reset value of the workbook; asynchronous assertion, release synchronous to `i_clk_apb` |

## 12. Error handling and recovery

| Error ID | Detection condition | Observable response/status | Interrupt | Clear/recovery | Reset behavior |
|---|---|---|---|---|---|
| ERR-001 | Write to `uart_txdata` with a full transmit FIFO | Byte dropped; `uart_sts.tx_full` = 1 before the write | None: software checks `uart_sts.tx_full` first | Write again when there is room | FIFO empty |
| ERR-002 | Good frame with a full receive FIFO | New byte dropped; `uart_irq_raw.rxlost` = 1 | Yes, if `uart_irq_en.rxlost` = 1 | Read bytes, then write 1 to the flag | Flag 0 |
| ERR-003 | Stop bit sampled at 0 (wrong baud rate, noise or break) | Byte dropped; `uart_irq_raw.frmerr` = 1; receiver waits for a high line | Yes, if `uart_irq_en.frmerr` = 1 | Automatic at a high line; write 1 to the flag | Flag 0, receiver idle |
| ERR-004 | APB write with a partial strobe, or misaligned address | `o_apb_pslverr` = 1; no change | None: the bus reports it | Repeat as a full-word access | `o_apb_pslverr` = 0 |
| ERR-005 | Read of `uart_rxdata` with an empty FIFO | `uart_rxdata.valid` = 0, data 0 | None: not a fault | Read later | FIFO empty |

One frame end sets at most one error flag: a low stop bit is a framing error even when the FIFO is full. The IP repeats nothing by itself. There is no fatal error; every error leaves the IP usable. A line that stays low forever keeps the receiver in ENUM_ST_RX_WAIT until the line is high or software disables the receiver. There is no parity bit, so a wrong data bit is not detected.

## 13. Performance, power, and area

| Metric ID | Metric | Target / limit | Conditions | Measurement method | Hard / goal |
|---|---|---|---|---|---|
| PPA-001 | Maximum frequency | 50 MHz | CFG-BASE; slow corner of the library that is chosen later | STA with the SDC of section 17 | Hard |
| PPA-002 | Area | 8 k NAND2-equivalent gates; estimate about 500 flip-flops, 256 of them FIFO storage | CFG-BASE; no scan | Cell area after synthesis | Goal (OI-008) |
| PPA-003 | Dynamic/leakage power | No number before the library is known | 50 MHz, continuous traffic in both directions at 115200 baud | Gate-level power analysis | Goal (OI-008) |
| PERF-001 | Bit rate error | At most 0.5 % | Five divisors of section 9 | Analysis and TEST-003 | Hard |
| PERF-002 | Receive rate tolerance | At least 3 % in both directions | Back-to-back frames | TEST-007 | Hard |
| PERF-003 | Register access time | 3 clock cycles | Access without error | TEST-002 | Hard |
| PERF-004 | Interrupt latency | 3 clock cycles from the stop bit sample to `o_int_uart` for a stored byte; 2 for an error | Event enabled | TEST-012 | Hard |

### 13.1 Frequency and combinational logic depth targets

| Target ID | Clock domain | Target frequency (period) | Hard / goal | Usable logic time per stage | Maximum combinational depth per register-to-register stage | Input and output logic budget | Technology basis | Source |
|---|---|---|---|---|---|---|---|---|
| FREQ-001 | CLK-APB | 50 MHz (20 ns) | Hard | 18 ns: 20 ns minus 2 ns for clock-to-Q, setup and uncertainty (ASM-014) | 40 FO4 | 40 % of the period inside the IP for inputs; outputs come from flip-flops | Technology-independent FO4; 40 FO4 fit into 18 ns when one FO4 is at most 0.45 ns | User, 2026-12-30 (40 FO4); ASM-014 |

### 13.2 Deep combinational paths and architecture decisions

The depths are hand estimates, not synthesis results.

| Path ID | Block / function | Start register -> end register | Estimated depth (method) | Target | Decision | Latency or interface impact | Requirement |
|---|---|---|---|---|---|---|---|
| DP-001 | Receive FIFO read | `reg_rd_ptr` -> `o_apb_prdata` register | 22 FO4 (16:1 byte multiplexer 8, empty mask 2, register read multiplexer 10, load 2) | FREQ-001 | Meets target | None | REQ-PPA-001 |
| DP-002 | Baud tick to receive FIFO | `reg_baud_cnt` -> `reg_wr_ptr` | 26 FO4 (16-bit zero check 6, state and count check 6, push gate 4, 5-bit increment 8, load 2) | FREQ-001 | Meets target | None | REQ-PPA-001 |
| DP-003 | Baud counter | `reg_baud_cnt` -> `reg_baud_cnt` | 20 FO4 (16-bit decrement 14, reload multiplexer 4, load 2) | FREQ-001 | Meets target | None | REQ-PPA-001 |
| DP-004 | Interrupt | `reg_rd_ptr` -> `uart_irq_raw` field | 20 FO4 (5-bit subtract 8, 5-bit compare 6, event OR 2, clear logic 4) | FREQ-001 | Meets target; the interrupt output has its own register | `o_int_uart` 1 cycle after the flag | REQ-PPA-001 |
| DP-005 | Register read event to FIFO | Address register or `i_apb_paddr` -> `reg_rd_ptr` | 24 FO4 (bus checks 6, 16-bit address compare 8, empty check 2, 5-bit increment 8) | FREQ-001 | Meets target | None | REQ-PPA-001 |

Synthesis alone does not prove timing closure. The SDC of section 17 is the reference for the analysis.

## 14. RTL implementation contract

### 14.1 Required coding baseline

The VLSIT RTL Design Rules v2 in VLSIT_RTL_Design_Rule.md (REF-003) is the mandatory RTL coding authority. Specifications and RTL deliverables shall comply with it; do not add project-local RTL exceptions.

At minimum: use one synthesizable module per .sv file with matching module/filename; follow the hierarchy in section 14.2; keep the IP top structural: interface, parameters, interconnect declarations and named instances only; use ANSI ports with input wire and output logic; end every active-low non-reset signal name in _n; use unsigned four-state logic vectors; and keep SVA/testbench/UVM code outside synthesis RTL. Use always_comb or continuous assignments for combinational logic, with defaults and explicit case defaults, and always_ff for state with one clock per process and separate next-state logic.

Declare overridable parameters as parameter logic [31:0] PARA_NAME, with exactly the three PAR-02 comment lines immediately above each declaration. Declare derived localparams as localparam logic [31:0] LPARA_NAME in the parameter port list immediately after parameters. Use dedicated reset-synchronizer and CDC modules; asynchronous reset assertion may be asynchronous but release shall be synchronous per receiving domain. Test reset override/mux logic belongs in a wrapper/reset controller, not a functional leaf. CDC source values are registered with no combinational logic before the first synchronizer stage or between stages.

Use statically bounded, zero-based generate loops and declare genvar in the generate-for header. Use named port and parameter connections. Prefer clock enables; any ICG must use an approved dedicated module with a scan test-enable. Do not use signed/two-state hardware types, packages/imports, interfaces, RTL macros, initial blocks, simulation delays, casex, plain always, latches, multiple drivers, positional/wildcard connections, or unsupported constructs. Each RTL file header shall contain Project, Author: USER_NAME (user), AI Flow, AI Flow Page, Date, and Description. Indent with spaces only, do not use the default_nettype directive (lint/elaboration checking finds undeclared identifiers), comment each logic section, and keep RTL comment lines at or below 100 characters. REF-003 is the detailed authority.

### 14.2 RTL hierarchy

The hierarchy has six modules, the smallest number that meets the rules. All UART logic is estimated at fewer than 300 RTL lines in five function blocks of fewer than 200 lines each, so it stays in one core module. The FIFO is a module because it is used twice. The register module is generated, and the synchronizer and tie modules are library boundaries.

| Module | Responsibility | Parent / instance | Clock/reset domains | Interface | Source | Module specification |
|---|---|---|---|---|---|---|
| m_uart_top | Structural top: interface, interconnect and instances only | None: top | CLK-APB, RST-APB | Section 6.2 | top | N/A: this file |
| m_vlsit_csr_uart | Register fields, APB response, register events | `m_uart_top` / `u_vlsit_csr_uart` | CLK-APB, RST-APB | APB4, fields, sideband | generated | [VLSIT_UART_CSR.xlsx](VLSIT_UART_CSR.xlsx) |
| m_uart_core | Baud tick, transmitter, receiver, register access, interrupt and timer | `m_uart_top` / `u_uart_core` | CLK-APB, RST-APB | Fields, events, pins, interrupt | new | [M01](modules/M01_m_uart_core.md) |
| m_uart_fifo | 16-byte FIFO with level | `m_uart_core` / `u_uart_fifo_0` (transmit), `u_uart_fifo_1` (receive) | CLK-APB, RST-APB | Push, pop, clear, level | new | [M02](modules/M02_m_uart_fifo.md) |
| m_vlsit_sync | Two-flop synchronizer with reset value 1 | `m_uart_core` / `u_vlsit_sync` | CLK-APB, RST-APB | 1 bit in, 1 bit out | reused | N/A: library module, defined by its header in [m_vlsit_sync.sv](../rtl/common_rtl/m_vlsit_sync.sv) |
| m_vlsit_tie | Constant values from tie cells | `m_uart_top` / `u_vlsit_tie_0`, `u_vlsit_tie_1` | None: no clock | Constant outputs | reused | N/A: library module, defined by its header in [m_vlsit_tie.sv](../rtl/common_rtl/m_vlsit_tie.sv) |

Each IP function has one owner: address decode for the FIFOs, arithmetic and state are in `m_uart_core`, storage and pointers in `m_uart_fifo`, and bus and register logic in `m_vlsit_csr_uart`.

### 14.3 Synthesis assumptions

| Item | Value / source |
|---|---|
| Top / source file list | `m_uart_top`; one `.sv` file for each module of section 14.2 |
| Frontend version and options | IEEE 1800-2017 synthesizable subset; tool chosen by the project (OI-006) |
| Parameters/configuration | CFG-BASE |
| Libraries/corners | Chosen by the project (OI-006) |
| Memory flow | N/A: no memory macro |
| Lint rule configuration | REF-003 rule set; unused `i_apb_pprot` is an accepted note |

## 15. Verification specification

### 15.1 Scope and strategy

The plan covers block simulation with a reference model, assertions, formal checks of the FIFO, CDC analysis, lint and synthesis checks. The testbench has an APB driver, a serial line driver with adjustable bit time, a serial line monitor and a scoreboard. Every random run records its seed. Most tests may use a small divisor to shorten the run; TEST-003 and TEST-007 use the real divisors. On 2026-12-30 all 18 tests passed with Icarus Verilog in a plain, a synthesis and three randomly delayed synchronizer runs; the testbench, its results and its gaps are described in `verification/sim/dv_spec.md`.

### 15.2 Requirement-based test plan

| Test ID | Requirements | Scenario / stimulus | Expected result | Test type | Configuration |
|---|---|---|---|---|---|
| TEST-001 | REQ-RESET-001 | Assert reset between clock edges during a transmit frame, a receive frame and an APB transfer; release it | All outputs take reset values at once; the first frame after release is correct | Directed | CFG-BASE |
| TEST-002 | REQ-REG-001, REQ-REG-002, REQ-IF-001 | Read and write all registers with full words; read an unmapped aligned address; compare `uart_sts` with the model at many FIFO levels | Values match the workbook and the model; version reads 1.0; one wait state per access | Directed, register test | CFG-BASE |
| TEST-003 | REQ-FUNC-001, REQ-FUNC-005, REQ-PERF-001 | Send 0x00, 0xFF, 0x55, 0xAA and random bytes with the five divisors, divisor 1 and divisor 0 | Frame shape and length are exact; bit rate error at most 0.5 %; no frame with divisor 0 | Directed | CFG-BASE |
| TEST-004 | REQ-FUNC-002, REQ-FUNC-003, REQ-ERR-001, REQ-IF-001 | Write 17 bytes with the transmitter off, enable it, write while it takes a byte from the full FIFO | 16 bytes appear in order without gaps; the extra bytes are dropped without a bus error | Directed | CFG-BASE |
| TEST-005 | REQ-FUNC-004 | Disable the transmitter in every bit of a frame and in the cycle of a start tick; enable it again | The frame completes; waiting bytes stay and are sent later | Directed, sweep | CFG-BASE |
| TEST-006 | REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-009 | Receive all 256 byte values; read them; read once more while empty | Data and order match; the empty read returns 0 | Directed | CFG-BASE |
| TEST-007 | REQ-PERF-002, REQ-FUNC-006 | Receive back-to-back frames with the sender 3 % slower and 3 % faster, with a random start phase, for divisors 27 and 326 | No lost byte, no wrong byte and no error flag | Directed, sweep | CFG-BASE |
| TEST-008 | REQ-ERR-002 | Receive 17 bytes without reading; repeat with a read in the cycle of the 17th stop sample | First 16 bytes stay; overrun flag set in both cases | Directed | CFG-BASE |
| TEST-009 | REQ-ERR-003 | Send a frame with a low stop bit; send a break of 30 bit times; then a good frame | One framing error for each low period; the good frame is received | Directed | CFG-BASE |
| TEST-010 | REQ-FUNC-008 | Drive low pulses of 1 to 7 ticks | No byte and no error flag | Directed, sweep | CFG-BASE |
| TEST-011 | REQ-FUNC-010 | Receive one byte and wait; read or receive a byte in the cycle of the 640th tick; clear and disable at the limit | Timeout after 640 ticks; the counter restarts when a byte is stored or read | Directed | CFG-BASE |
| TEST-012 | REQ-INT-001, REQ-INT-002 | Move both levels across all threshold values; clear each flag with and without the condition; mask each flag | Flags, clear behavior and `o_int_uart` match the model | Directed, random | CFG-BASE |
| TEST-013 | REQ-ERR-004, REQ-IF-001 | Partial-strobe writes and misaligned accesses to every register, including `uart_txdata` and `uart_rxdata` | Bus error without wait state; no register, FIFO or flag change | Directed | CFG-BASE |
| TEST-014 | REQ-INT-003 | Inject each event; clear the raw flag while the injection field stays 1; inject again | Flag set once for each 0 to 1 change | Directed | CFG-BASE |
| TEST-015 | REQ-FUNC-011 | Send 256 values in loopback while random data drive `i_pad_uart_rx` | All bytes return; `o_pad_uart_tx` stays 1 | Directed | CFG-BASE |
| TEST-016 | REQ-FUNC-012, REQ-FUNC-013 | Clear each FIFO at all levels, in the cycle of a push and in the cycle of a frame start; disable the receiver in every bit and in the stop sample cycle | FIFO empty, command field 0, no false byte and no error flag | Directed, sweep | CFG-BASE |
| TEST-017 | REQ-IF-002 | Change `i_pad_uart_rx` at random times against the clock with a metastability model in the synchronizer | All frames are received; the CDC report shows only CDC-001 | Random, CDC simulation | CFG-BASE |
| TEST-018 | REQ-FUNC-002, REQ-FUNC-007, REQ-FUNC-009 | Random full-duplex traffic with random software delays, thresholds and clears against a reference model | Scoreboard shows no mismatch; the coverage of section 15.3 is reached | Constrained random | CFG-BASE |

### 15.3 Assertions and coverage

| SVA ID | TOP REQ IDs and behavior / collision | Sampled trigger or invariant condition | Required or forbidden observable outcome | Response cycle or allowed window | Clock / edge and reset, disable or re-enable conditions | Modes / configurations | Checker owner / source set and acceptance criterion |
|---|---|---|---|---|---|---|---|
| SVA-001 | REQ-FUNC-002, REQ-IF-001 / OP-001 | Accepted `uart_txdata` write with `o_tx_level` below 16, no pop and no clear | `o_tx_level` rises by 1 and the last stored byte equals the written byte | Exactly 2 cycles after the first ACCESS cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-002 | REQ-ERR-001 / OP-002 | Transmit push while `o_tx_level` is 16 | Stored bytes and write pointer do not change; `o_apb_pslverr` stays 0 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-003 | REQ-FUNC-001, REQ-FUNC-005 / OP-003 | Transmitter leaves idle with loopback off | Pin shows start bit, data bits 0 to 7 and stop bit, each for 16 ticks; ticks are D cycles apart | 160 x D cycles from the start bit edge | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-004 | REQ-FUNC-003 / OP-004 | Last tick of a stop bit with `i_ctrl_tx_en` = 1 and transmit FIFO not empty | `reg_tx_serial` is 0 and the state is ENUM_ST_TX_START | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-005 | REQ-FUNC-004 / OP-005 | `i_ctrl_tx_en` is 0 on any tick | No transmit pop occurs; a running frame continues to its stop bit | Every cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-006 | REQ-FUNC-006, REQ-FUNC-007 / OP-006 | Stop bit sampled at 1 with receive level below 16 | `o_rx_level` rises by 1 when no pop happens, and the stored byte equals the eight samples taken 16 ticks apart | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-007 | REQ-ERR-002 / OP-007 | Stop bit sampled at 1 with receive level 16 | `uart_irq_raw.rxlost` is 1; stored bytes and write pointer do not change | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-008 | REQ-ERR-003 / OP-008 | Stop bit sampled at 0 | `uart_irq_raw.frmerr` is 1, no push happens, and no new frame starts until the line is high on a tick or the receiver is disabled | Flag next cycle; the block lasts until a high line | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-009 | REQ-FUNC-008 / OP-009 | Start bit check finds a high line | State is ENUM_ST_RX_IDLE; no push and no error event | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-010 | REQ-FUNC-009 / OP-010 | Read event for `uart_rxdata` with receive level above 0 | `o_apb_prdata` carries the head byte with valid = 1 and the read pointer moves by one | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-011 | REQ-FUNC-009 / OP-011 | Read event for `uart_rxdata` with receive level 0 | Data and valid are 0 and the read pointer does not change | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-012 | REQ-FUNC-010 / OP-012 | Idle counter reaches 640 | `o_irq_event[1]` is 1 and stays 1 until an accepted byte, a pop, a clear or receiver disable | Same cycle as the counter value | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-013 | REQ-INT-001, REQ-INT-002 / OP-013 | Level condition true, or a raw and enable pair changes | Raw flag is 1 in the next cycle; `o_int_uart` equals the OR of raw AND enable of the previous cycle | 1 cycle each | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-014 | REQ-ERR-004 / OP-014 | SETUP cycle of a partial-strobe write or a misaligned access | `o_apb_pready` and `o_apb_pslverr` are 1, and no register event and no field change follow | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-015 | REQ-FUNC-011 / OP-015 | `i_ctrl_loopback_en` is 1 | `w_rx_line` equals `reg_tx_serial`, and `o_pad_uart_tx` is 1 from the next cycle | Every cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-016 | REQ-FUNC-012 / OP-016 | `i_tx_clear` or `i_rx_clear` is 1 | The matching level is 0 and the command field is 0 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-017 | REQ-FUNC-013 / OP-017 | `i_ctrl_rx_en` is 0 | State is ENUM_ST_RX_IDLE and no push or error event occurs | Next cycle for the state; same cycle for events | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-018 | REQ-INT-003 / OP-018 | Rising edge of a bit of `i_irq_inj` | The matching raw flag is 1 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-019 | REQ-RESET-001 / OP-019 | `i_rst_n_apb` is 0 | All outputs and control flip-flops have their reset values | Same cycle; checking of other properties resumes 1 cycle after release | Checked at reset assertion and at every edge while `i_rst_n_apb` = 0 | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-020 | REQ-FUNC-009 / COL-001 | Receive push and pop with level 1 to 15 | Level is unchanged and both pointers move by one | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-021 | REQ-ERR-002 / COL-002 | Good stop bit and pop with level 16 | Level is 15, write pointer holds and `uart_irq_raw.rxlost` is 1 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-022 | REQ-FUNC-009 / COL-003 | Receive push and read event with level 0 | Level is 1 and the read data is 0 with valid = 0 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-023 | REQ-FUNC-012 / COL-004 | Receive push with `i_rx_clear` = 1 | Level is 0 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-024 | REQ-FUNC-002 / COL-005 | Transmit push and pop with level 1 to 15 | Level is unchanged and both pointers move by one | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-025 | REQ-FUNC-012 / COL-006 | Transmit pop with `i_tx_clear` = 1 | Level is 0 and the state is ENUM_ST_TX_START | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-026 | REQ-INT-001 / COL-007 | Event bit is 1 while a write of 1 clears the same raw field | The raw field is 1 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-027 | REQ-FUNC-013 / COL-008 | `i_ctrl_rx_en` is 0 in the cycle of the stop bit sample | No push, no overrun and no framing event; state is ENUM_ST_RX_IDLE | Same cycle for events, next cycle for the state | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-028 | REQ-FUNC-004 / COL-009 | Tick with `i_ctrl_tx_en` = 0 while the transmitter is idle | State stays ENUM_ST_TX_IDLE and no pop happens | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-029 | REQ-FUNC-010 / COL-010 | Accepted push or pop in the cycle of an idle tick | Idle counter is 0 | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |
| SVA-030 | REQ-ERR-001 / COL-012 | Transmit push and pop with level 16 | Level is 15 and the write pointer holds | Next cycle | Rising edge of `i_clk_apb`; off while `i_rst_n_apb` = 0, on again 1 cycle after release | CFG-BASE | Verification team, bound SVA file; no failure and at least one non-trivial pass |

Unknown values: no output shall be X after reset. FIFO storage may be X until written; `o_rd_data` is 0 while the FIFO is empty, so the X is never visible.

| Coverage ID | Intent / sample condition | Requirements / scenario IDs | Configuration | Acceptance criterion |
|---|---|---|---|---|
| COV-001 | Level of each FIFO at every clock edge | REQ-FUNC-002, REQ-FUNC-009 / OP-001, OP-010 | CFG-BASE | All values 0 to 16 |
| COV-002 | Push and pop on the same edge, crossed with level 0, 1 to 15 and 16 | REQ-FUNC-002, REQ-FUNC-009, REQ-ERR-001, REQ-ERR-002 / COL-001, COL-002, COL-003, COL-005, COL-012 | CFG-BASE | All reachable crosses for both FIFOs |
| COV-003 | Each FSM state and each transition of section 10.1 | REQ-FUNC-001, REQ-FUNC-006 / OP-003, OP-006 | CFG-BASE | 100 % |
| COV-004 | Each event flag set, masked, cleared and injected | REQ-INT-001, REQ-INT-002, REQ-INT-003 / OP-013, OP-018 | CFG-BASE | All 5 events x 4 cases |
| COV-005 | Event and software clear on the same edge | REQ-INT-001 / COL-007 | CFG-BASE | Each of the 5 flags |
| COV-006 | Divisor values | REQ-FUNC-005, REQ-PERF-001 / OP-003 | CFG-BASE | 0, 1 and the five values of section 9 |

### 15.4 Formal, CDC, and RDC

| Analysis | Scope | Assumptions / constraints | Evaluation method |
|---|---|---|---|
| Formal | `m_uart_fifo`: level range, order, no overwrite; both FSMs: no dead state | Reset sequence of 1 cycle; free inputs | Property proof, or bounded proof of at least 40 cycles |
| CDC / RDC | CDC-001; one reset | `i_pad_uart_rx` asynchronous to all clocks | CDC tool report shows one crossing with a two-flop synchronizer and no logic before it |

## 16. DFT and testability

| Topic | Requirement / decision |
|---|---|
| Scan architecture and scan eligibility | All flip-flops are scan-replaceable, including the FIFO storage (REQ-DFT-001) |
| Scan/test clocks, controls, reset behavior | The scan clock is `i_clk_apb`; `i_rst_n_apb` is directly controllable from the SoC, which holds it at 1 during shift |
| Test-mode entry/exit and safe state | N/A: the IP has no test mode. Loopback is a functional feature |
| MBIST, memory repair, LBIST | N/A: no memory macro |
| Test access, wrappers, test points | Scan ports are added by DFT insertion, not by RTL |
| Clock-gating test enable | N/A: the RTL has no clock gate; a gate that synthesis inserts shall have a test enable |
| ATPG constraints and exclusions | None: `i_pad_uart_rx` is an ordinary input for ATPG |
| DFT insertion architecture and generated test artifacts | SoC DFT flow (OI-010) |

## 17. Physical design and timing integration

### 17.1 Timing constraints and budgets

The IP owns the constraints below. The SoC integrator owns the clock source, the real I/O delays and the pads. An SDC file is not part of this delivery; it shall be written with the RTL from this section.

#### 17.1.1 Clock and analysis scenarios

| Clock ID | Port / source object | Primary/generated and master | Period, waveform, phase / ratio | Latency / uncertainty / transition | Clock group / mode | Constraint source |
|---|---|---|---|---|---|---|
| CLK-APB | `i_clk_apb` | Primary | 20 ns, 50 % duty cycle | Ideal before layout; uncertainty 1 ns setup and 0.1 ns hold (ASM-014) | One group, all modes | SDC to be written with the RTL |

#### 17.1.2 Interface timing budgets

| Interface / port group | Direction | Reference clock | External min / max delay | Input transition / output load | IP timing budget | Mode / condition | Constraint source |
|---|---|---|---|---|---|---|---|
| APB inputs | Input | CLK-APB | 0 ns / 12 ns | From the SoC | 8 ns | Functional | ASM-014 |
| APB outputs, `o_int_uart` | Output | CLK-APB | 0 ns / 12 ns | From the SoC | 8 ns | Functional | ASM-014 |
| `o_pad_uart_tx` | Output | CLK-APB | 0 ns / 10 ns | Pad cell input | 10 ns; not critical, one bit lasts at least 8.6 us | Functional | ASM-014 |
| `i_pad_uart_rx` | Input | None: asynchronous | None: asynchronous, see EXC-001 | Pad cell output | None: synchronizer | Functional | EXC-001 |

#### 17.1.3 Timing exception inventory

| Exception ID | Type / SDC command | From | Through | To | Value and setup/hold/min/max meaning | Mode / condition | Technical rationale |
|---|---|---|---|---|---|---|---|
| EXC-001 | `set_false_path` | `[get_ports i_pad_uart_rx]` | None: direct | First flip-flop of `u_uart_core/u_vlsit_sync` | No setup and no hold check | All modes | Asynchronous line; the two-flop synchronizer handles it (CDC-001) |

There is no multicycle path, no generated clock and no further exception.

~~~tcl
create_clock -name CLK_APB -period 20.0 [get_ports i_clk_apb]
set_clock_uncertainty -setup 1.0 [get_clocks CLK_APB]
set_clock_uncertainty -hold 0.1 [get_clocks CLK_APB]
set_input_delay -clock CLK_APB -max 12.0 [get_ports i_apb_*]
set_input_delay -clock CLK_APB -min 0.0 [get_ports i_apb_*]
set_output_delay -clock CLK_APB -max 12.0 [get_ports {o_apb_* o_int_uart}]
set_output_delay -clock CLK_APB -min 0.0 [get_ports {o_apb_* o_int_uart}]
set_output_delay -clock CLK_APB -max 10.0 [get_ports o_pad_uart_tx]
set_output_delay -clock CLK_APB -min 0.0 [get_ports o_pad_uart_tx]
set_false_path -from [get_ports i_pad_uart_rx]
~~~

### 17.2 Physical assumptions

| Topic | Requirement / assumption |
|---|---|
| Hard/memory macros and views | None: flip-flops only |
| Floorplan, placement region, pin placement | No special region; the two synchronizer flip-flops are placed next to each other |
| Utilization/congestion target | SoC decision; the IP has no congested structure |
| Power intent, clock/reset trees | One clock tree and one reset tree of the SoC |
| High-fanout controls, physical-only cells | `i_rst_n_apb` only |
| ECO/spare cells | SoC decision |
| Extraction and timing-analysis corners | Chosen with the library (OI-006) |
| Delivery form: RTL/netlist/hardened layout | Soft RTL |

## 18. Security, safety, and reliability

| Topic | Requirement / rationale | Verification method / expected behavior |
|---|---|---|
| Security boundary and threat assumptions | The debug port gives access to the command line. The product decides whether it is open in the field; the IP has no lock | Review by the SoC security owner |
| Access control / privilege | N/A: `i_protect_en` = 0 (ASM-013); the SoC bus can restrict the address range | Integration review |
| Secure clearing / zeroization | N/A: a FIFO clear hides the bytes but does not overwrite the storage; no secret data are planned | Review of the use case |
| Information leakage / side channels | `uart_txdata` reads back the last sent byte; software shall not send secrets through the debug port | Review of the use case |
| ECC/parity and fault detection | N/A: not required for a debug port with 32 bytes of storage | Inspection |
| Safety goal / integrity level | **Not required (confirmed by user, 2026-12-30):** debug port without a safety function | No safety analysis |
| Diagnostics, fail-safe state, recovery | Loopback self-test (11.2.9), error flags (section 12), disable and clear sequence (11.2.2) | TEST-015, TEST-008, TEST-009 |

## 19. Requirement-to-verification traceability

The owner links are in section 14.2; M01 and M02 are the module specifications.

| Requirement ID | RTL module/location | Test/property | Verification method / analysis | Configuration | Behavior / collision and module reference |
|---|---|---|---|---|---|
| REQ-FUNC-001 | m_uart_core | TEST-003, SVA-003 | Simulation and assertion | CFG-BASE | OP-003; M01 MFN-03 |
| REQ-FUNC-002 | m_uart_core, m_uart_fifo | TEST-004, SVA-001 | Simulation and assertion | CFG-BASE | OP-001; M01 MFN-01, M02 MFN-01 |
| REQ-FUNC-002 | m_uart_core, m_uart_fifo | TEST-018, SVA-024 | Simulation and assertion | CFG-BASE | COL-005; M02 MCOL-01 |
| REQ-FUNC-003 | m_uart_core | TEST-004, SVA-004 | Simulation and assertion | CFG-BASE | OP-004; M01 MFN-04 |
| REQ-FUNC-004 | m_uart_core | TEST-005, SVA-005 | Simulation and assertion | CFG-BASE | OP-005; M01 MFN-05 |
| REQ-FUNC-004 | m_uart_core | TEST-005, SVA-028 | Simulation and assertion | CFG-BASE | COL-009; M01 MCOL-06 |
| REQ-FUNC-005 | m_uart_core | TEST-003, SVA-003 | Simulation and assertion | CFG-BASE | OP-003; M01 MFN-03 |
| REQ-FUNC-006 | m_uart_core | TEST-006, SVA-006 | Simulation and assertion | CFG-BASE | OP-006; M01 MFN-06 |
| REQ-FUNC-007 | m_uart_core, m_uart_fifo | TEST-006, SVA-006 | Simulation and assertion | CFG-BASE | OP-006; M01 MFN-06 |
| REQ-FUNC-008 | m_uart_core | TEST-010, SVA-009 | Simulation and assertion | CFG-BASE | OP-009; M01 MFN-09 |
| REQ-FUNC-009 | m_uart_core, m_uart_fifo | TEST-006, SVA-010 | Simulation and assertion | CFG-BASE | OP-010; M01 MFN-10, M02 MFN-03 |
| REQ-FUNC-009 | m_uart_core, m_uart_fifo | TEST-006, SVA-011 | Simulation and assertion | CFG-BASE | OP-011; M01 MFN-11, M02 MFN-04 |
| REQ-FUNC-009 | m_uart_core, m_uart_fifo | TEST-018, SVA-020 | Simulation and assertion | CFG-BASE | COL-001; M02 MCOL-01 |
| REQ-FUNC-009 | m_uart_core, m_uart_fifo | TEST-018, SVA-022 | Simulation and assertion | CFG-BASE | COL-003; M02 MCOL-03 |
| REQ-FUNC-010 | m_uart_core | TEST-011, SVA-012 | Simulation and assertion | CFG-BASE | OP-012; M01 MFN-12 |
| REQ-FUNC-010 | m_uart_core | TEST-011, SVA-029 | Simulation and assertion | CFG-BASE | COL-010; M01 MCOL-07 |
| REQ-FUNC-011 | m_uart_core | TEST-015, SVA-015 | Simulation and assertion | CFG-BASE | OP-015; M01 MFN-14 |
| REQ-FUNC-012 | m_uart_core, m_uart_fifo | TEST-016, SVA-016 | Simulation and assertion | CFG-BASE | OP-016; M01 MFN-15, M02 MFN-05 |
| REQ-FUNC-012 | m_uart_core, m_uart_fifo | TEST-016, SVA-023 | Simulation and assertion | CFG-BASE | COL-004; M01 MCOL-02, M02 MCOL-04 |
| REQ-FUNC-012 | m_uart_core, m_uart_fifo | TEST-016, SVA-025 | Simulation and assertion | CFG-BASE | COL-006; M01 MCOL-03, M02 MCOL-04 |
| REQ-FUNC-013 | m_uart_core | TEST-016, SVA-017 | Simulation and assertion | CFG-BASE | OP-017; M01 MFN-16 |
| REQ-FUNC-013 | m_uart_core | TEST-016, SVA-027 | Simulation and assertion | CFG-BASE | COL-008; M01 MCOL-05 |
| REQ-ERR-001 | m_uart_fifo | TEST-004, SVA-002 | Simulation and assertion | CFG-BASE | OP-002; M01 MFN-02, M02 MFN-02 |
| REQ-ERR-001 | m_uart_fifo | TEST-004, SVA-030 | Simulation and assertion | CFG-BASE | COL-012; M02 MCOL-02 |
| REQ-ERR-002 | m_uart_core, m_uart_fifo | TEST-008, SVA-007 | Simulation and assertion | CFG-BASE | OP-007; M01 MFN-07 |
| REQ-ERR-002 | m_uart_core, m_uart_fifo | TEST-008, SVA-021 | Simulation and assertion | CFG-BASE | COL-002; M01 MCOL-01, M02 MCOL-02 |
| REQ-ERR-003 | m_uart_core | TEST-009, SVA-008 | Simulation and assertion | CFG-BASE | OP-008; M01 MFN-08 |
| REQ-ERR-004 | m_vlsit_csr_uart | TEST-013, SVA-014 | Simulation and assertion | CFG-BASE | OP-014; CSR workbook, section 11.4 |
| REQ-INT-001 | m_uart_core, m_vlsit_csr_uart | TEST-012, SVA-013 | Simulation and assertion | CFG-BASE | OP-013; M01 MFN-13 |
| REQ-INT-001 | m_uart_core, m_vlsit_csr_uart | TEST-012, SVA-026 | Simulation and assertion | CFG-BASE | COL-007; M01 MCOL-04 |
| REQ-INT-002 | m_uart_core | TEST-012, SVA-013 | Simulation and assertion | CFG-BASE | OP-013; M01 MFN-13 |
| REQ-INT-003 | m_uart_core | TEST-014, SVA-018 | Simulation and assertion | CFG-BASE | OP-018; M01 MFN-17 |
| REQ-INT-003 | m_uart_core | TEST-014 | Simulation (alternative to an assertion: unreachable case) | CFG-BASE | COL-011; M01 MCOL-08 |
| REQ-REG-001 | m_vlsit_csr_uart, m_vlsit_tie | TEST-002 | Simulation; inspection of the generated file against the workbook | CFG-BASE | Section 11 |
| REQ-REG-002 | m_uart_core, m_vlsit_csr_uart | TEST-002 | Simulation | CFG-BASE | Section 11.3 |
| REQ-IF-001 | m_vlsit_csr_uart | TEST-004, SVA-001 | Simulation and assertion | CFG-BASE | OP-001; M01 MFN-01, M02 MFN-01 |
| REQ-IF-001 | m_vlsit_csr_uart | TEST-002, TEST-013 | Simulation with a protocol checker | CFG-BASE | Section 6.3 |
| REQ-IF-002 | m_uart_core, m_vlsit_sync | TEST-017 | CDC analysis and simulation | CFG-BASE | CDC-001 |
| REQ-CLK-001 | all modules | Clock inspection | Inspection and lint | CFG-BASE | Section 7.1 |
| REQ-RESET-001 | all modules | TEST-001, SVA-019 | Simulation and assertion | CFG-BASE | OP-019; M01 MFN-18, M02 MFN-06 |
| REQ-PERF-001 | m_uart_core | TEST-003, COV-006 | Analysis in section 9 and simulation | CFG-BASE | Section 9 |
| REQ-PERF-002 | m_uart_core | TEST-007 | Simulation and analysis in section 9 | CFG-BASE | Section 9 |
| REQ-PPA-001 | all modules | Timing review | STA and analysis in section 13.2 | CFG-BASE | DP-001 to DP-005 |
| REQ-RTL-001 | all modules | Code review | Lint and inspection | CFG-BASE | Section 14 |
| REQ-DFT-001 | all modules | DFT rule check | DFT rule check and inspection | CFG-BASE | Section 16 |

## 20. Assumptions, dependencies, and decisions

| ID | Type | Assumption / dependency / unresolved decision | Technical impact / version / configuration | Resolution / status |
|---|---|---|---|---|
| ASM-001 | Assumption | Bytes are sent without a gap when more bytes wait | Full line rate; no extra stop bits for a slow receiver | Proposed by the specification author; valid until the user changes it |
| ASM-002 | Assumption | Transmitter disable lets the running frame end and keeps the waiting bytes | No damaged frame on the line | Proposed by the specification author; valid until the user changes it |
| ASM-003 | Assumption | One 16-bit integer divisor with 16 ticks per bit, no fractional part; error limit 0.5 % | Simple hardware; errors as in section 9 | Proposed by the specification author; valid until the user changes it |
| ASM-004 | Assumption | One sample near the bit centre, start check after 8 ticks, required tolerance 3 % | Smaller than a majority vote; short noise at the sample point is not filtered | Proposed by the specification author; valid until the user changes it |
| ASM-005 | Assumption | Reading `uart_rxdata` removes the byte; data and valid are in one register | One access per byte; a debugger read also removes a byte | Proposed by the specification author; valid until the user changes it |
| ASM-006 | Assumption | Receive timeout is fixed to 40 bit times and works only when the FIFO is not empty | 0.35 ms at 115200 baud, 4.2 ms at 9600 baud | Proposed by the specification author; valid until the user changes it |
| ASM-007 | Assumption | Separate self-clearing clear commands for the two FIFOs | Recovery without a reset | Proposed by the specification author; valid until the user changes it |
| ASM-008 | Assumption | Receiver disable drops a partial frame at once and without a flag | Receiver is idle in the next cycle | Proposed by the specification author; valid until the user changes it |
| ASM-009 | Assumption | A write to a full transmit FIFO is dropped without a flag; software checks `uart_sts.tx_full` | No sixth interrupt event | Proposed by the specification author; valid until the user changes it |
| ASM-010 | Assumption | Bus error check on: `i_slverr_en` = 1 | A wrong access is visible to the CPU | Proposed by the specification author; valid until the user changes it |
| ASM-011 | Assumption | Injection acts on the 0 to 1 change and feeds the raw flag | The driver can test each interrupt path | Proposed by the specification author; valid until the user changes it |
| ASM-012 | Assumption | No DFT port in the RTL; scan is inserted later | Port list of section 6.2 stays functional | Proposed by the specification author; valid until the user changes it |
| ASM-013 | Assumption | No secure or privileged access check: `i_protect_en` = 0 | Any bus requester can use the port | Proposed by the specification author; valid until the user changes it |
| ASM-014 | Assumption | 2 ns of the period for clock-to-Q, setup and uncertainty; 12 ns external delay for the bus | Budgets of sections 13.1 and 17.1.2; change them with the real library and SoC | Proposed by the specification author; valid until the user changes it |
| ASM-015 | Assumption | 16-bit local address, one interrupt line, reset values of the workbook (115200 baud at 50 MHz, thresholds 8 and 4) | After reset software only needs to enable the port for 115200 baud | Proposed by the specification author; valid until the user changes it |
| DEP-001 | Dependency | APB-CSR-Generator, version as in section 11.1 | Builds `m_vlsit_csr_uart` from the workbook | Tool not run in this work |
| DEP-002 | Dependency | Library module `m_vlsit_sync`: ports `i_clk_dst`, `i_rst_n_dst`, `i_async`, `o_sync`; parameter `PARA_RST_VALUE` | Receive line synchronizer; this IP sets `PARA_RST_VALUE` = 1 | Written on 2026-12-30 (user decision, DEC-004). OI-002 is closed by it. See OI-011 for the open simulation work |
| DEP-003 | Dependency | Library module `m_vlsit_tie`: port `o_tie`; parameters `PARA_WIDTH`, `PARA_VALUE`; cells `VLSIT_CELL_TIEH`, `VLSIT_CELL_TIEL` | Constants; the version uses width 32 and value 0x00010000, the bus check uses width 2 and value 2 | Written on 2026-12-30 (user decision, DEC-004). OI-003 is closed by it |
| DEP-004 | Dependency | SoC: 50 MHz clock, synchronized reset release, pads with a pull-up on the receive pin, interrupt controller | Without a pull-up an open pin can cause false frames | See OI-007, OI-009 |
| DEC-001 | Decision | Overrun drops the new byte; framing error drops the byte; the receive FIFO is 8 bits wide | REQ-ERR-002, REQ-ERR-003 | Closed: user, 2026-12-30 |
| DEC-002 | Decision | Five interrupt events and loopback; no DMA; five usage modes | Sections 6.4 and 11.2 | Closed: user, 2026-12-30 |
| DEC-003 | Decision | No functional safety requirement; 40 FO4 depth limit | Sections 13.1 and 18 | Closed: user, 2026-12-30 |
| DEC-004 | Decision | `m_vlsit_sync` and `m_vlsit_tie` are newly written, because no library source was available | Sections 5.1, 11.3, 14.2; two instances of the tie module, one for the version and one for the bus check | Closed: user, 2026-12-30 |
| DEC-005 | Decision | The specification is approved for RTL | RTL work starts for all modules of section 14.2 | Closed: user, 2026-12-30 |
| OI-001 | Open item | Arm IHI 0024 was not available. All APB statements (sections 6.2, 6.3, 10.3, 11.4) come from the CSR generator documents and are not checked against the standard | APB compliance is not claimed; a difference would change the generated register module, not the core | Open. Owner: user, to supply the document; then compare and close |
| OI-004 | Open item | The register event pulse is in the first ACCESS cycle, together with the read sample. The source code of generator version 3.7 (commit 12c55f9) shows this: one enable drives the event, and the read data is captured at the end of the same cycle. The generated register module inside the synthesized IP was compared cycle by cycle with the reference model on 2026-12-30: all reads of `uart_rxdata` returned the byte before it was removed | If the pulse came later, the push would move by the same number of cycles; if the read event came before the sample, the read value would be wrong | Closed: gate netlist comparison, 2026-12-30 |
| OI-005 | Open item | Up to generator version 3.6 the software write wins when it meets a hardware load of an `rwi` field; from version 3.7 the hardware load wins | No effect here: section 11.3 shows that they never meet for `uart_cmd` | Open as a tool note. Owner: generator maintainer |
| OI-006 | Open item | Technology, library, corners and synthesis tool are not chosen | 40 FO4 needs an FO4 delay of at most 0.45 ns; any process with a larger value needs a new check | Open. Owner: user |
| OI-007 | Open item | The SoC must release `i_rst_n_apb` synchronously to `i_clk_apb` | Without it, flip-flops can leave reset in different cycles | Open. Owner: SoC integrator |
| OI-008 | Open item | Area and power have goals or estimates only | No hard limit can be checked | Open. Owner: user; decide after the first synthesis |
| OI-009 | Open item | Base address, interrupt number and pad type in the SoC are not known | Needed for the driver and the SoC top, not for the IP | Open. Owner: SoC integrator |
| OI-010 | Open item | SoC DFT method is not known | Scan chain length and test clock limits | Open. Owner: DFT engineer |
| OI-011 | Open item | `m_vlsit_sync` has no metastability model and no technology synchronizer cell | TEST-017 uses a delay model inside the testbench until the module has its own; the cell needs the library of OI-006 | Open. Owner: RTL designer, before the CDC simulation |

## 21. Glossary

| Term / acronym | Definition |
|---|---|
| 8N1 | Serial frame with 8 data bits, no parity bit and 1 stop bit |
| APB | Advanced Peripheral Bus, a simple Arm bus for registers |
| Baud rate | Bits per second on the serial line |
| Break | Line held low for longer than one frame |
| CDC | Clock domain crossing: a signal that goes between two unrelated clocks |
| CSR | Control and status register |
| DFT | Design for test: hardware that makes production test possible |
| DMA | Direct memory access: data transfer without the CPU |
| FIFO | First in, first out buffer |
| FO4 | Delay of an inverter that drives four copies of itself; a measure of logic depth that does not depend on the technology |
| Framing error | The stop bit is not 1 |
| FSM | Finite-state machine |
| Loopback | The transmitter is connected to the receiver inside the chip |
| Overrun | A byte arrives and there is no place for it |
| RTL | Register-transfer level hardware description |
| SDC | Synopsys Design Constraints, a file format for timing constraints |
| STA | Static timing analysis |
| SVA | SystemVerilog Assertions |
| Tick | One-cycle pulse, 16 times per bit |
| UART | Universal Asynchronous Receiver/Transmitter |

## 22. References used to shape this template

These sources informed the document organization. Add exact licensed/project manuals to [Normative references](#21-normative-references); this template does not replace them.

1. Arm, *Introducing the Arm architecture*: distinguishes architecture specifications, product-specific Technical Reference Manuals (TRMs), and Configuration/Integration Manuals (CIMs), with CIMs aimed at SoC integration.  
   [https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf](https://developer.arm.com/-/media/Arm%20Developer%20Community/PDF/Learn%20the%20Architecture/Introducing%20the%20Arm%20architecture.pdf)
2. Arm, *CoreLink SIE-200 System IP for Embedded Technical Reference Manual*, DDI 0571: functional-description example includes function, port list, bus properties, and read/write timing.  
   [https://developer.arm.com/documentation/ddi0571/latest/functional-description/ahb5-to-internal-sram-interface-module](https://developer.arm.com/documentation/ddi0571/latest/functional-description/ahb5-to-internal-sram-interface-module)
3. Synopsys, *DesignWare DW_axi IP Directory*: lists Databook, Installation Guide, Release Notes, and User Guide as distinct documents.  
   [https://www.synopsys.com/dw/ipdir.php?c=DW_axi](https://www.synopsys.com/dw/ipdir.php?c=DW_axi)
4. Synopsys, *Using DW_ahb_dmac in an AXI Subsystem*: references Databook functional-description and integration-considerations chapters; discusses configuration, interface propagation, subsystem connections, clock assumptions, performance/area trade-offs, and integration.  
   [https://www.synopsys.com/dw/dwtb/ahb_dmac/ahb_dmac.html](https://www.synopsys.com/dw/dwtb/ahb_dmac/ahb_dmac.html)
5. Synopsys, *What Is Static Timing Analysis?*: overview of static timing analysis and definitions of false-path and multicycle-path concepts.  
   [https://www.synopsys.com/glossary/what-is-static-timing-analysis.html](https://www.synopsys.com/glossary/what-is-static-timing-analysis.html)
