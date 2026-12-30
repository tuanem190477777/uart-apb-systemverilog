---
module: "m_uart_core"
top_specification: "../VLSIT_UART_HDS.md"
revision: "0.1"
---

# M01. m_uart_core module specification

This file is one section of the IP specification. The TOP specification [VLSIT_UART_HDS.md](../VLSIT_UART_HDS.md) holds the IP requirements, the register rules and the PPA targets. This file adds only what this module needs.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_uart_core` |
| Parent and instance names | `m_uart_top` / `u_uart_core` |
| Purpose | All UART logic between the register module and the pins: baud tick, transmitter, receiver, FIFO access, timeout and interrupt |
| TOP requirements implemented | REQ-FUNC-002, REQ-ERR-001, REQ-FUNC-001, REQ-FUNC-005, REQ-FUNC-003, REQ-FUNC-004, REQ-FUNC-006, REQ-FUNC-007, REQ-ERR-002, REQ-ERR-003, REQ-FUNC-008, REQ-FUNC-009, REQ-FUNC-010, REQ-INT-001, REQ-INT-002, REQ-FUNC-011, REQ-FUNC-012, REQ-FUNC-013, REQ-INT-003, REQ-RESET-001, REQ-REG-002, REQ-IF-002, REQ-PERF-001, REQ-PERF-002 |
| Clock and reset domains | CLK-APB, RST-APB |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | Baud tick with a 16-bit divisor, 16 ticks per bit | Always | REQ-FUNC-005 |
| MF-02 | 8N1 transmitter without gaps between frames | Always | REQ-FUNC-001, REQ-FUNC-003, REQ-FUNC-004 |
| MF-03 | 8N1 receiver with start check, centre sample, overrun and framing error | Always | REQ-FUNC-006, REQ-FUNC-007, REQ-FUNC-008, REQ-ERR-002, REQ-ERR-003 |
| MF-04 | FIFO access from register events | Always | REQ-FUNC-002, REQ-FUNC-009, REQ-FUNC-012 |
| MF-05 | Receive timeout of 640 ticks | Always | REQ-FUNC-010 |
| MF-06 | Five events, injection and interrupt output | Always | REQ-INT-001, REQ-INT-002, REQ-INT-003 |
| MF-07 | Loopback | `i_ctrl_loopback_en` = 1 | REQ-FUNC-011 |

## 3. Functions

| Function / scenario ID | TOP operation and requirement | Inputs, configuration and prior DUT state | Sampled trigger / acceptance | Expected changes and new values | Expected holds | Clock edge and latency |
|---|---|---|---|---|---|---|
| MFN-01 | OP-001 / REQ-FUNC-002, REQ-IF-001 | CFG-BASE; `o_tx_level` 0 to 15 | `i_reg_wr_en` = 1 and `i_reg_wr_addr` = offset of `uart_txdata` | `reg_tx_push` = 1 for one cycle; `i_tx_data` goes to the transmit FIFO | `reg_tx_serial`, receive side | Event in cycle n, push in n+1, `o_tx_level` in n+2 |
| MFN-02 | OP-002 / REQ-ERR-001 | CFG-BASE; `o_tx_level` = 16 | Same event as MFN-01 | `reg_tx_push` = 1; the FIFO rejects it | `o_tx_level` = 16, `o_irq_event[3]` = 0 | Same cycles as MFN-01 |
| MFN-03 | OP-003 / REQ-FUNC-001, REQ-FUNC-005 | CFG-BASE; ENUM_ST_TX_IDLE, `i_ctrl_tx_en` = 1, `w_tx_empty` = 0, `i_baud_div` not 0 | `w_tick` = 1 | `w_tx_pop` = 1; shift register = `w_tx_rd_data`; `reg_tx_serial` = 0, then bits 0 to 7, then 1; `o_tx_busy` = 1 | Receive side, `reg_baud_cnt` sequence | `reg_tx_serial` and `o_pad_uart_tx` change 1 cycle after the tick; 16 ticks per bit |
| MFN-04 | OP-004 / REQ-FUNC-003 | CFG-BASE; ENUM_ST_TX_STOP, `reg_tx_tick_cnt` = 15, `i_ctrl_tx_en` = 1, `w_tx_empty` = 0 | `w_tick` = 1 | `w_tx_pop` = 1; state ENUM_ST_TX_START; `reg_tx_serial` = 0 | `o_tx_busy` = 1 | Next cycle |
| MFN-05 | OP-005 / REQ-FUNC-004 | CFG-BASE; `i_ctrl_tx_en` = 0 | Every tick | Running frame continues; at its end state ENUM_ST_TX_IDLE | `o_tx_level`; no `w_tx_pop` | End of the stop bit |
| MFN-06 | OP-006 / REQ-FUNC-006, REQ-FUNC-007 | CFG-BASE; `i_ctrl_rx_en` = 1, `o_rx_level` 0 to 15 | `w_tick` = 1 in ENUM_ST_RX_STOP with `reg_rx_tick_cnt` = 15 and `w_rx_line` = 1 | `w_rx_push` = 1; `w_rx_byte` = the eight samples; state ENUM_ST_RX_IDLE | `w_rx_lost` = 0, `w_rx_frmerr` = 0 | Push in the sample cycle; `o_rx_level` 1 cycle later |
| MFN-07 | OP-007 / REQ-ERR-002 | CFG-BASE; `i_ctrl_rx_en` = 1, `o_rx_level` = 16 | Same trigger as MFN-06 | `w_rx_lost` = 1, so `o_irq_event[3]` = 1 for one cycle | `o_rx_level` = 16; no `w_rx_push`; `reg_rx_idle_cnt` is not cleared | Sample cycle |
| MFN-08 | OP-008 / REQ-ERR-003 | CFG-BASE; `i_ctrl_rx_en` = 1 | `w_tick` = 1 in ENUM_ST_RX_STOP with `reg_rx_tick_cnt` = 15 and `w_rx_line` = 0 | `w_rx_frmerr` = 1, so `o_irq_event[4]` = 1 for one cycle; state ENUM_ST_RX_WAIT | `o_rx_level` | Sample cycle; state 1 cycle later |
| MFN-09 | OP-009 / REQ-FUNC-008 | CFG-BASE; ENUM_ST_RX_START, `reg_rx_tick_cnt` = 7 | `w_tick` = 1 and `w_rx_line` = 1 | State ENUM_ST_RX_IDLE | `o_rx_level`, `o_irq_event[4:3]` = 0 | Next cycle |
| MFN-10 | OP-010 / REQ-FUNC-009 | CFG-BASE; `o_rx_level` 1 to 16 | `i_reg_rd_en` = 1 and `i_reg_rd_addr` = offset of `uart_rxdata` | `w_rx_pop` = 1; `reg_rx_idle_cnt` = 0; `o_rx_level` - 1 | `o_rx_data` and `o_rx_valid` still show the old head byte in the event cycle | Pop in the event cycle; level 1 cycle later |
| MFN-11 | OP-011 / REQ-FUNC-009 | CFG-BASE; `o_rx_level` = 0 | Same event as MFN-10 | `o_rx_data` = 0, `o_rx_valid` = 0 | `o_rx_level` = 0, FIFO pointers | Event cycle |
| MFN-12 | OP-012 / REQ-FUNC-010 | CFG-BASE; `i_ctrl_rx_en` = 1, `o_rx_level` above 0 | `w_tick` = 1 while `reg_rx_idle_cnt` is below 640 | `reg_rx_idle_cnt` + 1; at 640 `o_irq_event[1]` = 1 and held | FIFO content; the counter stops at 640 | Counter 1 cycle after each tick; event in the same cycle as the value 640 |
| MFN-13 | OP-013 / REQ-INT-001, REQ-INT-002 | CFG-BASE; any level | `o_rx_level` at or above `i_rx_thr`, or `o_tx_level` at or below `i_tx_thr` | `o_irq_event[0]` or `o_irq_event[2]` = 1; `o_irq_sts` = `i_irq_raw` AND `i_irq_en`; `o_int_uart` = OR of `o_irq_sts` | The other event bits | Events and `o_irq_sts` combinational; `o_int_uart` 1 cycle after `o_irq_sts` |
| MFN-14 | OP-015 / REQ-FUNC-011 | CFG-BASE; `i_ctrl_loopback_en` = 1 | Every cycle | `w_rx_line` = `reg_tx_serial`; `o_pad_uart_tx` = 1 | Synchronizer output is ignored | `w_rx_line` combinational; `o_pad_uart_tx` 1 cycle |
| MFN-15 | OP-016 / REQ-FUNC-012 | CFG-BASE; any level | `i_tx_clear` = 1 or `i_rx_clear` = 1 | `o_tx_clear_done` or `o_rx_clear_done` = 1; FIFO level = 0; for receive `reg_rx_idle_cnt` = 0 | Both FSMs | Done in the same cycle; level 1 cycle later |
| MFN-16 | OP-017 / REQ-FUNC-013 | CFG-BASE; any receive state | `i_ctrl_rx_en` = 0 | State ENUM_ST_RX_IDLE; `reg_rx_idle_cnt` = 0; `w_rx_push`, `w_rx_lost`, `w_rx_frmerr` = 0 | `o_rx_level` unless software reads or clears | State 1 cycle later; events blocked in the same cycle |
| MFN-17 | OP-018 / REQ-INT-003 | CFG-BASE; previous value of the `i_irq_inj` bit is 0 | Bit of `i_irq_inj` = 1 | Matching bit of `o_irq_event` = 1 for one cycle | The other bits | Same cycle |
| MFN-18 | OP-019 / REQ-RESET-001 | CFG-BASE; any state | `i_rst_n_apb` = 0 | All control flip-flops = reset values of section 11 | Shift registers and FIFO storage have no defined value | Immediately, without a clock edge |

Events that meet on one clock edge:

| Module collision ID | Concurrent events and applicability | Priority / combined action | Final values, holds and observation cycle | TOP collision / requirement |
|---|---|---|---|---|
| MCOL-01 | Good stop bit and read event with `o_rx_level` = 16 | Pop is done; push is rejected because acceptance uses the level before the edge | `o_rx_level` = 15 and flag rxlost 1 cycle later | COL-002 / REQ-ERR-002 |
| MCOL-02 | `w_rx_push` = 1 and `i_rx_clear` = 1 | Clear wins | `o_rx_level` = 0 and `reg_rx_idle_cnt` = 0 in the next cycle; the byte is lost without a flag | COL-004 / REQ-FUNC-012 |
| MCOL-03 | `w_tx_pop` = 1 and `i_tx_clear` = 1 | Both: the frame starts with the head byte, the FIFO becomes empty | State ENUM_ST_TX_START and `o_tx_level` = 0 in the next cycle | COL-006 / REQ-FUNC-012 |
| MCOL-04 | `o_irq_event` bit = 1 while software clears the same raw flag | The event wins; the register module applies the load | `i_irq_raw` bit = 1 in the next cycle | COL-007 / REQ-INT-001 |
| MCOL-05 | `i_ctrl_rx_en` = 0 and stop bit sample | Disable wins | No push and no error event; ENUM_ST_RX_IDLE in the next cycle | COL-008 / REQ-FUNC-013 |
| MCOL-06 | `i_ctrl_tx_en` = 0 and `w_tick` = 1 in ENUM_ST_TX_IDLE | Disable wins | State and `o_tx_level` hold in the next cycle | COL-009 / REQ-FUNC-004 |
| MCOL-07 | 640th idle tick and accepted push or pop | Counter clear wins over count and limit | `reg_rx_idle_cnt` = 0 in the next cycle; no event | COL-010 / REQ-FUNC-010 |
| MCOL-08 | Injection edge and software clear of the same flag | Unreachable: two bus writes are at least 3 cycles apart | The flag is 1 before the clear arrives | COL-011 / REQ-INT-003 |

OP-014 needs no function here: the register module gives no event for a rejected access, so nothing in this module changes.

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Register access | function | Compares the event address with the offsets of `uart_txdata` and `uart_rxdata`. Makes the transmit push one cycle after the write event, when `i_tx_data` holds the new byte, and the receive pop in the read event cycle | `reg_tx_push` (1) | `i_reg_*` (register module) | `reg_tx_push` (`u_uart_fifo_0`), `w_rx_pop` (`u_uart_fifo_1`) |
| Baud tick | function | Runs while `i_ctrl_tx_en`, `i_ctrl_rx_en` or `o_tx_busy` is 1. Counts down and gives `w_tick` at 0 if `i_baud_div` is not 0, then reloads `i_baud_div` - 1. While it does not run, it loads `i_baud_div` - 1. The reload value is 0 when `i_baud_div` is 0. Reset value 0 | `reg_baud_cnt` (16) | `i_baud_div`, `i_ctrl_*` | `w_tick` (both engines, timer) |
| Transmit engine | function | FSM transmit. Takes a byte, shifts it out with the least significant bit first, 16 ticks per bit. `o_pad_uart_tx` has its own flip-flop with the same next value as `reg_tx_serial`, or 1 in loopback. Counters hold without `w_tick` | `reg_fsm_tx_current_state` (2), `reg_tx_tick_cnt` (4), `reg_tx_bit_cnt` (3), `reg_tx_shift` (8, no reset), `reg_tx_serial` (1), `o_pad_uart_tx` (1) | `w_tick`, `w_tx_rd_data`, `w_tx_empty`, `i_ctrl_tx_en` | `w_tx_pop` (`u_uart_fifo_0`), `reg_tx_serial` (Receive engine), pin |
| Receive engine | function | FSM receive. Selects the line (synchronizer or `reg_tx_serial`), checks the start bit, samples, and gives push, lost or framing error. `i_ctrl_rx_en` = 0 has priority over everything except reset | `reg_fsm_rx_current_state` (3), `reg_rx_tick_cnt` (4), `reg_rx_bit_cnt` (3), `reg_rx_shift` (8, no reset) | `w_tick`, `w_rx_sync`, `reg_tx_serial`, `w_rx_full` | `w_rx_push`, `w_rx_byte` (`u_uart_fifo_1`), `w_rx_lost`, `w_rx_frmerr` (Interrupt and timer) |
| Interrupt and timer | function | Counts idle ticks up to 640. Order of priority: clear conditions (receiver off, FIFO empty, `i_rx_clear`, accepted push, pop), then count, then hold. Compares levels with thresholds, adds the injection edges, masks the flags and registers the interrupt | `reg_rx_idle_cnt` (10), `reg_irq_inj` (5), `o_int_uart` (1) | Levels, `i_*_thr`, `i_irq_*`, error pulses, `w_tick` | `o_irq_event`, `o_irq_sts` (register module), `o_int_uart` |
| u_uart_fifo_0 | instance (`m_uart_fifo`) | Transmit FIFO | See [M02](M02_m_uart_fifo.md) | `reg_tx_push`, `i_tx_data`, `w_tx_pop`, `i_tx_clear` | `w_tx_rd_data`, `w_tx_level`, `w_tx_empty`, `w_tx_full` |
| u_uart_fifo_1 | instance (`m_uart_fifo`) | Receive FIFO | See [M02](M02_m_uart_fifo.md) | `w_rx_push`, `w_rx_byte`, `w_rx_pop`, `i_rx_clear` | `w_rx_rd_data`, `w_rx_level`, `w_rx_empty`, `w_rx_full` |
| u_vlsit_sync | instance (`m_vlsit_sync`) | Two-flop synchronizer of the receive pin, reset value 1 | 2 flip-flops in the library module | `i_pad_uart_rx` | `w_rx_sync` (Receive engine) |

The status outputs are direct connections: levels, empty and full from the FIFOs, `o_tx_busy` = state is not ENUM_ST_TX_IDLE, `o_rx_busy` = state is not ENUM_ST_RX_IDLE. `o_rx_data` is the head byte of the receive FIFO and `o_rx_valid` is 1 when it is not empty.

### 4.2 Block diagram

![Block diagram of m_uart_core](figures/uart_core_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "uart_core_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 170,
    "gap_v": 130,
    "margin": 40,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_uart_core",
      "(m_uart_core)"
    ],
    "block_label": [
      "u_uart_core",
      "(m_uart_core)"
    ],
    "block_row": [
      "m_uart_core",
      "UART core: serial engines, FIFOs, baud tick, idle timer and interrupt logic.",
      "TOP section 14.2"
    ]
  },
  "frame_row": [
    "m_uart_core frame",
    "UART core: serial engines, FIFOs, baud tick, idle timer and interrupt logic.",
    "TOP section 14.2"
  ],
  "frame_interfaces": [
    "ACC",
    "i_baud_div",
    "TXC",
    "RXC",
    "IRQ",
    "o_pad_uart_tx",
    "i_pad_uart_rx",
    "CRAPB"
  ],
  "blocks": [
    {
      "key": "ACCD",
      "label": [
        "Register access",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 0,
      "row_name": "Register access (function)",
      "function": "Turns register access events into one push of a transmit byte or one removal of a received byte, returns the received byte and acknowledges the clear commands.",
      "source": "M01 section 4.1",
      "block_type": "function"
    },
    {
      "key": "TXF",
      "label": [
        "u_uart_fifo_0",
        "(m_uart_fifo)"
      ],
      "width": 180,
      "row": 0,
      "col": 1,
      "row_name": "u_uart_fifo_0 (m_uart_fifo)",
      "function": "Transmit FIFO of 16 bytes.",
      "source": "M02"
    },
    {
      "key": "TXE",
      "label": [
        "Transmit engine",
        "(function)"
      ],
      "width": 200,
      "row": 0,
      "col": 2,
      "row_name": "Transmit engine (function)",
      "function": "Frames each byte with a start and a stop bit and shifts it out, least significant bit first.",
      "source": "M01 section 4.1",
      "block_type": "function"
    },
    {
      "key": "INTL",
      "label": [
        "Interrupt and timer",
        "(function)"
      ],
      "width": 260,
      "row": 1,
      "col": 1,
      "row_name": "Interrupt and timer (function)",
      "function": "Measures how long received bytes wait, detects the five events, combines flags with enables and drives the interrupt.",
      "source": "M01 section 4.1",
      "block_type": "function"
    },
    {
      "key": "BAUD",
      "label": [
        "Baud tick",
        "(function)"
      ],
      "width": 140,
      "row": 1,
      "col": 2,
      "row_name": "Baud tick (function)",
      "function": "Divides the clock to give 16 ticks per serial bit.",
      "source": "M01 section 4.1",
      "block_type": "function"
    },
    {
      "key": "RXF",
      "label": [
        "u_uart_fifo_1",
        "(m_uart_fifo)"
      ],
      "width": 180,
      "row": 2,
      "col": 1,
      "row_name": "u_uart_fifo_1 (m_uart_fifo)",
      "function": "Receive FIFO of 16 bytes.",
      "source": "M02"
    },
    {
      "key": "RXE",
      "label": [
        "Receive engine",
        "(function)"
      ],
      "width": 180,
      "row": 2,
      "col": 2,
      "row_name": "Receive engine (function)",
      "function": "Selects the pin or the loopback path, qualifies the start bit, samples each bit in its centre and checks the stop bit.",
      "source": "M01 section 4.1",
      "block_type": "function"
    },
    {
      "key": "SYN",
      "label": [
        "u_vlsit_sync",
        "(m_vlsit_sync)"
      ],
      "width": 180,
      "row": 2,
      "col": 3,
      "row_name": "u_vlsit_sync (m_vlsit_sync)",
      "function": "Two-stage synchronizer of the receive pin.",
      "source": "TOP section 7.2"
    }
  ],
  "connectors": [
    {
      "id": "PUSH",
      "src": "ACCD",
      "src_side": "R",
      "dst": "TXF",
      "dst_side": "L"
    },
    {
      "id": "TXB",
      "src": "TXF",
      "src_side": "R",
      "dst": "TXE",
      "dst_side": "L"
    },
    {
      "id": "TCKT",
      "src": "BAUD",
      "src_side": "T",
      "dst": "TXE",
      "dst_side": "B"
    },
    {
      "id": "TCKR",
      "src": "BAUD",
      "src_side": "B",
      "dst": "RXE",
      "dst_side": "T"
    },
    {
      "id": "TCKI",
      "src": "BAUD",
      "src_side": "L",
      "dst": "INTL",
      "dst_side": "R"
    },
    {
      "id": "LPBK",
      "src": "TXE",
      "src_side": "R",
      "dst": "RXE",
      "dst_side": "R"
    },
    {
      "id": "RXS",
      "src": "SYN",
      "src_side": "L",
      "dst": "RXE",
      "dst_side": "R"
    },
    {
      "id": "RXB",
      "src": "RXE",
      "src_side": "L",
      "dst": "RXF",
      "dst_side": "R"
    },
    {
      "id": "POP",
      "src": "ACCD",
      "src_side": "B",
      "dst": "RXF",
      "dst_side": "L"
    },
    {
      "id": "ERR",
      "src": "RXE",
      "src_side": "T",
      "dst": "INTL",
      "dst_side": "R"
    },
    {
      "id": "TXL",
      "src": "TXF",
      "src_side": "B",
      "dst": "INTL",
      "dst_side": "T"
    },
    {
      "id": "RXL",
      "src": "RXF",
      "src_side": "T",
      "dst": "INTL",
      "dst_side": "B"
    }
  ],
  "externals": [
    {
      "id": "ACC",
      "block": "ACCD",
      "side": "L",
      "dir": "in",
      "pos": 0,
      "text": [
        "ACC",
        "register access"
      ]
    },
    {
      "id": "TXC",
      "block": "TXE",
      "side": "T",
      "dir": "in",
      "pos": 20,
      "text": [
        "TXC",
        "i_ctrl_*"
      ]
    },
    {
      "id": "o_pad_uart_tx",
      "block": "TXE",
      "side": "R",
      "dir": "out",
      "pos": -10,
      "text": [
        "o_pad_uart_tx"
      ]
    },
    {
      "id": "i_baud_div",
      "block": "BAUD",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_baud_div"
      ]
    },
    {
      "id": "IRQ",
      "block": "INTL",
      "side": "L",
      "dir": "out",
      "pos": 0,
      "text": [
        "IRQ",
        "o_int_uart, flags"
      ]
    },
    {
      "id": "RXC",
      "block": "RXE",
      "side": "B",
      "dir": "in",
      "pos": 20,
      "text": [
        "RXC",
        "i_ctrl_*"
      ]
    },
    {
      "id": "i_pad_uart_rx",
      "block": "SYN",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_pad_uart_rx"
      ]
    },
    {
      "id": "CRAPB",
      "block": "ACCD",
      "side": "T",
      "dir": "in",
      "pos": 0,
      "text": [
        "CRAPB",
        "i_clk_apb, i_rst_n_apb"
      ]
    }
  ],
  "nets": [
    {
      "entry": "CRAPB",
      "sinks": [
        {
          "id": "CK1",
          "block": "TXF",
          "side": "T",
          "pos": 0
        },
        {
          "id": "CK2",
          "block": "TXE",
          "side": "T",
          "pos": -20
        }
      ]
    }
  ],
  "interfaces": [
    {
      "id": "ACC",
      "name": "Register access and status",
      "category": "custom",
      "active": "m_vlsit_csr_uart -> m_uart_core",
      "signals": "in: i_reg_wr_en, i_reg_wr_addr, i_reg_rd_en, i_reg_rd_addr, i_tx_data, i_tx_clear, i_rx_clear; out: o_rx_data, o_rx_valid, o_tx_level, o_rx_level, o_tx_empty, o_tx_full, o_rx_empty, o_rx_full, o_tx_clear_done, o_rx_clear_done"
    },
    {
      "id": "TXC",
      "name": "Transmit control and status",
      "category": "custom",
      "active": "m_vlsit_csr_uart -> m_uart_core",
      "signals": "in: i_ctrl_tx_en, i_ctrl_loopback_en; out: o_tx_busy"
    },
    {
      "id": "RXC",
      "name": "Receive control and status",
      "category": "custom",
      "active": "m_vlsit_csr_uart -> m_uart_core",
      "signals": "in: i_ctrl_rx_en, i_ctrl_loopback_en; out: o_rx_busy"
    },
    {
      "id": "i_baud_div",
      "name": "Baud rate divisor",
      "category": "custom",
      "active": "m_vlsit_csr_uart -> m_uart_core",
      "signals": "i_baud_div"
    },
    {
      "id": "IRQ",
      "name": "Interrupt",
      "category": "custom",
      "active": "m_uart_core -> external",
      "signals": "out: o_int_uart, o_irq_event, o_irq_sts; in: i_irq_raw, i_irq_en, i_irq_inj, i_tx_thr, i_rx_thr"
    },
    {
      "id": "o_pad_uart_tx",
      "name": "Serial transmit pin",
      "category": "custom",
      "active": "m_uart_core -> external",
      "signals": "o_pad_uart_tx"
    },
    {
      "id": "i_pad_uart_rx",
      "name": "Serial receive pin",
      "category": "custom",
      "active": "external -> m_uart_core",
      "signals": "i_pad_uart_rx"
    },
    {
      "id": "CRAPB",
      "name": "Clock and reset of every block",
      "category": "custom",
      "active": "SoC -> all blocks",
      "signals": "i_clk_apb, i_rst_n_apb (drawn to the first row only; every block and instance uses them)"
    },
    {
      "id": "PUSH",
      "name": "Transmit FIFO write",
      "category": "custom",
      "active": "Register access -> u_uart_fifo_0",
      "signals": "reg_tx_push, i_tx_data, i_tx_clear; back: w_tx_level, w_tx_empty, w_tx_full"
    },
    {
      "id": "TXB",
      "name": "Transmit byte",
      "category": "handshake",
      "active": "u_uart_fifo_0 -> Transmit engine",
      "signals": "w_tx_rd_data, w_tx_empty; back: w_tx_pop"
    },
    {
      "id": "TCKT",
      "name": "Tick to the transmitter",
      "category": "custom",
      "active": "Baud tick -> Transmit engine",
      "signals": "w_tick; back: w_tx_busy"
    },
    {
      "id": "TCKR",
      "name": "Tick to the receiver",
      "category": "custom",
      "active": "Baud tick -> Receive engine",
      "signals": "w_tick"
    },
    {
      "id": "TCKI",
      "name": "Tick to the idle timer",
      "category": "custom",
      "active": "Baud tick -> Interrupt and timer",
      "signals": "w_tick"
    },
    {
      "id": "LPBK",
      "name": "Internal loopback",
      "category": "custom",
      "active": "Transmit engine -> Receive engine",
      "signals": "reg_tx_serial"
    },
    {
      "id": "RXS",
      "name": "Synchronized receive line",
      "category": "custom",
      "active": "u_vlsit_sync -> Receive engine",
      "signals": "w_rx_sync"
    },
    {
      "id": "RXB",
      "name": "Received byte",
      "category": "custom",
      "active": "Receive engine -> u_uart_fifo_1",
      "signals": "w_rx_push, w_rx_byte; back: w_rx_full"
    },
    {
      "id": "POP",
      "name": "Receive FIFO read",
      "category": "custom",
      "active": "Register access -> u_uart_fifo_1",
      "signals": "w_rx_pop, i_rx_clear; back: w_rx_rd_data, w_rx_level, w_rx_empty, w_rx_full"
    },
    {
      "id": "ERR",
      "name": "Receive error events",
      "category": "custom",
      "active": "Receive engine -> Interrupt and timer",
      "signals": "w_rx_lost, w_rx_frmerr, w_rx_push"
    },
    {
      "id": "TXL",
      "name": "Transmit level",
      "category": "custom",
      "active": "u_uart_fifo_0 -> Interrupt and timer",
      "signals": "w_tx_level"
    },
    {
      "id": "RXL",
      "name": "Receive level",
      "category": "custom",
      "active": "u_uart_fifo_1 -> Interrupt and timer",
      "signals": "w_rx_level, w_rx_empty"
    }
  ],
  "legend_note": "Dashed boxes are function blocks in the RTL of the module; solid boxes are child instances.",
  "library_sha256": "D1631ACF98A920526B235E8970FEDDC9305EA2F0D6A35C6529CD220D62AFABB6"
}
```

*Figure 4-2. Block diagram of m_uart_core. Source: `figures/uart_core_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: input | Clock | TOP port |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 active | Reset, active low | TOP port |
| i_ctrl_tx_en | input | 1 | level | CLK-APB | N/A: input | Transmitter on | `u_vlsit_csr_uart` |
| i_ctrl_rx_en | input | 1 | level | CLK-APB | N/A: input | Receiver on | `u_vlsit_csr_uart` |
| i_ctrl_loopback_en | input | 1 | level | CLK-APB | N/A: input | Loopback on | `u_vlsit_csr_uart` |
| i_baud_div | input | 16 | level | CLK-APB | N/A: input | Clock cycles per tick | `u_vlsit_csr_uart` |
| i_tx_thr | input | 5 | level | CLK-APB | N/A: input | Transmit threshold | `u_vlsit_csr_uart` |
| i_rx_thr | input | 5 | level | CLK-APB | N/A: input | Receive threshold | `u_vlsit_csr_uart` |
| i_tx_clear | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Clear the transmit FIFO | `u_vlsit_csr_uart` |
| i_rx_clear | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Clear the receive FIFO | `u_vlsit_csr_uart` |
| i_tx_data | input | 8 | data (valid with `reg_tx_push`) | CLK-APB | N/A: input | Byte to send | `u_vlsit_csr_uart` |
| i_reg_rd_en | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Register read event | `u_vlsit_csr_uart` |
| i_reg_rd_addr | input | 16 | data (valid with `i_reg_rd_en`) | CLK-APB | N/A: input | Address of the read | `u_vlsit_csr_uart` |
| i_reg_wr_en | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Register write event | `u_vlsit_csr_uart` |
| i_reg_wr_addr | input | 16 | data (valid with `i_reg_wr_en`) | CLK-APB | N/A: input | Address of the write | `u_vlsit_csr_uart` |
| i_irq_raw | input | 5 | level | CLK-APB | N/A: input | Event flags; bits 4 to 0: frmerr, rxlost, tx_thr, rxidle, rx_thr | `u_vlsit_csr_uart` |
| i_irq_en | input | 5 | level | CLK-APB | N/A: input | Interrupt enables, same order | `u_vlsit_csr_uart` |
| i_irq_inj | input | 5 | level | CLK-APB | N/A: input | Injection bits, same order | `u_vlsit_csr_uart` |
| i_pad_uart_rx | input | 1 | level | Asynchronous | 1 idle | Serial receive line | TOP port |
| o_tx_level | output | 5 | level | CLK-APB | 0 | Bytes in the transmit FIFO | `u_vlsit_csr_uart` |
| o_rx_level | output | 5 | level | CLK-APB | 0 | Bytes in the receive FIFO | `u_vlsit_csr_uart` |
| o_tx_empty | output | 1 | level | CLK-APB | 1 | Transmit FIFO empty | `u_vlsit_csr_uart` |
| o_tx_full | output | 1 | level | CLK-APB | 0 | Transmit FIFO full | `u_vlsit_csr_uart` |
| o_rx_empty | output | 1 | level | CLK-APB | 1 | Receive FIFO empty | `u_vlsit_csr_uart` |
| o_rx_full | output | 1 | level | CLK-APB | 0 | Receive FIFO full | `u_vlsit_csr_uart` |
| o_tx_busy | output | 1 | level | CLK-APB | 0 | Frame is being sent | `u_vlsit_csr_uart` |
| o_rx_busy | output | 1 | level | CLK-APB | 0 | Frame is being received, or wait after an error | `u_vlsit_csr_uart` |
| o_rx_data | output | 8 | data (valid with `o_rx_valid`) | CLK-APB | 0 | Oldest received byte, 0 when empty | `u_vlsit_csr_uart` |
| o_rx_valid | output | 1 | level | CLK-APB | 0 | Receive FIFO not empty | `u_vlsit_csr_uart` |
| o_tx_clear_done | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Load enable that returns `uart_cmd.tx_clear` to 0 | `u_vlsit_csr_uart` |
| o_rx_clear_done | output | 1 | pulse (1 cycle) | CLK-APB | 0 | Load enable that returns `uart_cmd.rx_clear` to 0 | `u_vlsit_csr_uart` |
| o_irq_event | output | 5 | level (bits 0 to 2), pulse 1 cycle (bits 3 and 4) | CLK-APB | 0x04: transmit level 0 is at or below any threshold | Sets the event flags, same order as `i_irq_raw` | `u_vlsit_csr_uart` |
| o_irq_sts | output | 5 | level | CLK-APB | 0 | Flag AND enable | `u_vlsit_csr_uart` |
| o_pad_uart_tx | output | 1 | level | CLK-APB | 1 | Serial transmit line | TOP port |
| o_int_uart | output | 1 | level | CLK-APB | 0 | Interrupt request | TOP port |

### 5.2 Interface groups and protocol

| Group | Ports | Protocol | TOP section |
|---|---|---|---|
| Register event | `i_reg_*`, `i_tx_data`, `o_rx_data`, `o_rx_valid` | One-cycle events, no back-pressure. At least 3 cycles between two events. A write to a full FIFO is dropped, a read of an empty FIFO returns 0 | 11.3 |
| Configuration | `i_ctrl_*`, `i_baud_div`, `i_*_thr` | Levels, used in every cycle | 11.3 |
| Clear | `i_tx_clear`, `i_rx_clear`, `o_*_clear_done` | Command and done in the same cycle | 11.3 |
| Event and interrupt | `o_irq_event`, `i_irq_*`, `o_irq_sts`, `o_int_uart` | An event bit is both load value and load enable of its flag | 6.4 |
| Serial line | `i_pad_uart_rx`, `o_pad_uart_tx` | 8N1 frame | 9 |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| LPARA_IDLE_TICKS (local) | 640 | 640 only | Timeout length; counter width 10 |
| LPARA_ADDR_TXDATA, LPARA_ADDR_RXDATA (local) | Offsets of `uart_txdata` and `uart_rxdata` from the workbook | Workbook values only | Address compare in the function block Register access |

## 7. FSMs

The module has two FSMs. The exact transition conditions and priorities are in TOP section 10.1.

**Transmit FSM** (`reg_fsm_tx_current_state`): sends one frame per byte.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_TX_IDLE | Waits for a byte | `reg_tx_serial` = 1, `o_tx_busy` = 0 | ENUM_ST_TX_START: tick, enabled, FIFO not empty |
| ENUM_ST_TX_START | Sends the start bit | `reg_tx_serial` = 0, `o_tx_busy` = 1 | ENUM_ST_TX_DATA: after 16 ticks |
| ENUM_ST_TX_DATA | Sends data bits 0 to 7 | `reg_tx_serial` = data bit, `o_tx_busy` = 1 | ENUM_ST_TX_STOP: after 8 x 16 ticks |
| ENUM_ST_TX_STOP | Sends the stop bit | `reg_tx_serial` = 1, `o_tx_busy` = 1 | After 16 ticks: ENUM_ST_TX_START if enabled and FIFO not empty, otherwise ENUM_ST_TX_IDLE |

![FSM state diagram of the transmitter](../figures/uart_tx_fsm.svg)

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

**Receive FSM** (`reg_fsm_rx_current_state`): finds and samples one frame. `i_ctrl_rx_en` = 0 leads from every state to ENUM_ST_RX_IDLE with the highest priority.

| State | Function | Outputs | Exits |
|---|---|---|---|
| ENUM_ST_RX_IDLE | Looks for a low line | `o_rx_busy` = 0 | ENUM_ST_RX_START: tick with a low line |
| ENUM_ST_RX_START | Checks the start bit after 8 ticks | `o_rx_busy` = 1 | Line low: ENUM_ST_RX_DATA; line high: ENUM_ST_RX_IDLE |
| ENUM_ST_RX_DATA | Samples data bits 0 to 7, 16 ticks apart | `o_rx_busy` = 1 | ENUM_ST_RX_STOP: after the eighth sample |
| ENUM_ST_RX_STOP | Samples the stop bit after 16 ticks | `o_rx_busy` = 1; at the sample `w_rx_push`, `w_rx_lost` or `w_rx_frmerr` | Line high: ENUM_ST_RX_IDLE; line low: ENUM_ST_RX_WAIT |
| ENUM_ST_RX_WAIT | Waits for a high line after an error | `o_rx_busy` = 1 | ENUM_ST_RX_IDLE: tick with a high line |

![FSM state diagram of the receiver](../figures/uart_rx_fsm.svg)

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

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-03 | Success: tick divider and start of a frame | Baud counter, tick, push, level, state, pin | [figures/mwf_core_001_tick_start.svg](figures/mwf_core_001_tick_start.svg) |
| MWF-02 | MFN-06, MFN-13 | Success: from the stop bit sample to the interrupt | Tick, line, state, push, level, event, flag, interrupt | [figures/mwf_core_002_rx_push_irq.svg](figures/mwf_core_002_rx_push_irq.svg) |
| MWF-03 | MFN-01 | Success | APB write, push, tick, transmit level, state, pin | [WF-002](../figures/wf_002_tx_write.svg) of the TOP |
| MWF-04 | MFN-02 | Error: FIFO full | APB write, push, full, level | [WF-003](../figures/wf_003_tx_full.svg) of the TOP |
| MWF-05 | MFN-03 | Success, bit level | Transmit level, state, pin, busy | [WF-004](../figures/wf_004_tx_frame.svg) of the TOP |
| MWF-06 | MFN-04 | Corner: no gap, then disable | Enable, level, state, pin, busy | [WF-005](../figures/wf_005_tx_back_to_back.svg) of the TOP |
| MWF-07 | MFN-05 | Corner: no gap, then disable | Enable, level, state, pin, busy | [WF-005](../figures/wf_005_tx_back_to_back.svg) of the TOP |
| MWF-08 | MFN-06 | Success, bit level | Receive pin, state, level, flag, interrupt | [WF-006](../figures/wf_006_rx_frame.svg) of the TOP |
| MWF-09 | MFN-07 | Error: FIFO full | Tick, line, state, push, lost, level, flag, interrupt | [WF-007](../figures/wf_007_rx_overrun.svg) of the TOP |
| MWF-10 | MFN-08 | Error: low stop bit | Receive pin, state, level, flag, interrupt | [WF-008](../figures/wf_008_rx_framing.svg) of the TOP |
| MWF-11 | MFN-09 | Corner: short low pulse | Receive pin, line, state, tick count, events | [WF-009](../figures/wf_009_rx_false_start.svg) of the TOP |
| MWF-12 | MFN-10 | Success, then empty read | APB read, pop, valid, level | [WF-010](../figures/wf_010_rx_read.svg) of the TOP |
| MWF-13 | MFN-11 | Success, then empty read | APB read, pop, valid, level | [WF-010](../figures/wf_010_rx_read.svg) of the TOP |
| MWF-14 | MFN-12 | Corner: timeout limit | Push, pop, level, idle counter, event, flag, interrupt | [WF-011](../figures/wf_011_rx_timeout.svg) of the TOP |
| MWF-15 | MFN-13 | Success: set, service, clear | Push, pop, level, event, flag, interrupt | [WF-012](../figures/wf_012_threshold_irq.svg) of the TOP |
| MWF-16 | MFN-14 | Success, bit level | Loopback enable, internal line, pin, state, level | [WF-014](../figures/wf_014_loopback.svg) of the TOP |
| MWF-17 | MFN-15 | Success | APB write, clear commands, clear done, levels | [WF-015](../figures/wf_015_fifo_clear.svg) of the TOP |
| MWF-18 | MFN-16 | Corner: disable in a frame | Receive enable, pin, state, level, busy, error flag | [WF-016](../figures/wf_016_rx_disable.svg) of the TOP |
| MWF-19 | MFN-17 | Success: inject and clear | APB writes, injection bit, event, flag, interrupt | [WF-017](../figures/wf_017_irq_inject.svg) of the TOP |
| MWF-20 | MFN-18 | Reset during a frame | Clock, reset, outputs, states, levels, transmit threshold flag | [WF-001](../figures/wf_001_reset.svg) of the TOP |

![MWF-01 Baud tick and start of a frame](figures/mwf_core_001_tick_start.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p..............."
  },
  {
   "name": "i_ctrl_tx_en",
   "wave": "0..1............"
  },
  [
   "Baud tick",
   {
    "name": "reg_baud_cnt",
    "wave": "=...============",
    "data": [
     "2",
     "1",
     "0",
     "2",
     "1",
     "0",
     "2",
     "1",
     "0",
     "2",
     "1",
     "0",
     "2"
    ]
   },
   {
    "name": "w_tick",
    "wave": "0....10.10.10.10"
   }
  ],
  [
   "Transmit",
   {
    "name": "reg_tx_push",
    "wave": "0......10......."
   },
   {
    "name": "w_tx_level",
    "wave": "=.......==......",
    "data": [
     "0",
     "1",
     "0"
    ]
   },
   {
    "name": "w_tx_pop",
    "wave": "0.......10......"
   },
   {
    "name": "reg_fsm_tx_current_state",
    "wave": "=........=......",
    "data": [
     "IDLE",
     "START"
    ]
   },
   {
    "name": "reg_tx_tick_cnt",
    "wave": "=...........=..=",
    "data": [
     "0",
     "1",
     "2"
    ]
   },
   {
    "name": "reg_tx_serial",
    "wave": "1........0......"
   },
   {
    "name": "o_pad_uart_tx",
    "wave": "1........0......"
   }
  ]
 ],
 "head": {
  "text": "Baud tick with divisor 3 and start of a frame"
 },
 "foot": {
  "text": "The divider waits at divisor - 1 while everything is off; the start bit begins one cycle after w_tick"
 },
 "config": {
  "hscale": 2
 }
}
```

![MWF-02 From the stop bit sample to the interrupt](figures/mwf_core_002_rx_push_irq.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p........."
  },
  {
   "name": "w_tick",
   "wave": "010.10.10."
  },
  [
   "Receive",
   {
    "name": "w_rx_line",
    "wave": "1........."
   },
   {
    "name": "reg_fsm_rx_current_state",
    "wave": "=....=....",
    "data": [
     "STOP",
     "IDLE"
    ]
   },
   {
    "name": "reg_rx_tick_cnt",
    "wave": "=.=.......",
    "data": [
     "14",
     "15"
    ]
   },
   {
    "name": "w_rx_push",
    "wave": "0...10...."
   },
   {
    "name": "w_rx_level",
    "wave": "=....=....",
    "data": [
     "7",
     "8"
    ]
   }
  ],
  [
   "Interrupt",
   {
    "name": "o_irq_event[0]",
    "wave": "0....1...."
   },
   {
    "name": "i_irq_raw[0]",
    "wave": "0.....1..."
   },
   {
    "name": "o_irq_sts[0]",
    "wave": "0.....1..."
   },
   {
    "name": "o_int_uart",
    "wave": "0......1.."
   }
  ]
 ],
 "head": {
  "text": "From the stop bit sample to the interrupt pin"
 },
 "foot": {
  "text": "Divisor 3 is used; push at cycle n, level at n+1, flag at n+2, interrupt pin at n+3"
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

| Register.field | Access | Use in this module |
|---|---|---|
| `uart_ctrl.tx_en`, `uart_ctrl.rx_en`, `uart_ctrl.loopback_en` | As in the workbook | Engine enables and loopback |
| `uart_baud.div` | As in the workbook | Tick divisor |
| `uart_fifo_thr.rx_thr`, `uart_fifo_thr.tx_thr` | As in the workbook | Level events |
| `uart_cmd.tx_clear`, `uart_cmd.rx_clear` | As in the workbook | FIFO clear |
| `uart_sts` (all fields) | As in the workbook | Driven by this module |
| `uart_txdata.data` | As in the workbook | Byte for the transmit FIFO |
| `uart_rxdata.data`, `uart_rxdata.valid` | As in the workbook | Driven by this module |
| `uart_irq_raw`, `uart_irq_en`, `uart_irq_inj`, `uart_irq_sts` (all event fields) | As in the workbook | Events, mask, injection, masked status |

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 50 MHz | 40 FO4 | 26 FO4: `reg_baud_cnt` to `reg_wr_ptr` of the receive FIFO (TOP DP-002, hand estimate) | Within target; no pipeline |

Area and power estimate: about 72 flip-flops without the two FIFOs (synchronizer included) and about 348 with them; no memory macro. When both engines are off, nothing toggles except the clock.

## 11. Reset, errors and corner cases

- Reset values: both FSMs idle, `reg_tx_serial` = 1, `o_pad_uart_tx` = 1, all counters 0, `reg_tx_push` = 0, `reg_irq_inj` = 0, `o_int_uart` = 0. `reg_tx_shift` and `reg_rx_shift` have no reset; the FSMs use them only after a load.
- After reset the baud counter loads `i_baud_div` - 1 on the first clock edge, because both engines are off. The first tick comes `i_baud_div` - 1 cycles after the first cycle with an engine on.
- `i_baud_div` = 0 gives no tick: a running frame stops until software writes a new value, and the timeout does not advance. The counter stays at 0, so the first tick comes in the cycle in which the new value is visible.
- A new divisor is used at the next reload, so software changes it only when both engines are idle.
- One low period gives one framing error. The receiver accepts the next start bit only after a tick with a high line.
- A frame that is rejected because the FIFO is full does not restart the timeout counter.
- A change of `i_ctrl_loopback_en` during a frame can damage that frame; software changes it only when both engines are idle.
- A mask change of `uart_irq_en` reaches `o_int_uart` in the next cycle.

## 12. Verification notes

| Module function / collision ID | TOP REQ ID | TOP SVA / TEST ID | Trigger and required or forbidden observation | Clock / edge, reset, cycle window and configuration | Checker owner / method or alternate check |
|---|---|---|---|---|---|
| MFN-01 | REQ-FUNC-002, REQ-IF-001 | SVA-001, TEST-004 | Accepted `uart_txdata` write with `o_tx_level` below 16, no pop and no clear: `o_tx_level` rises by 1 and the last stored byte equals the written byte | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; exactly 2 cycles after the first ACCESS cycle; CFG-BASE | Module testbench; simulation |
| MFN-02 | REQ-ERR-001 | SVA-002, TEST-004 | Transmit push while `o_tx_level` is 16: stored bytes and write pointer do not change; `o_apb_pslverr` stays 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-03 | REQ-FUNC-001, REQ-FUNC-005 | SVA-003, TEST-003 | Transmitter leaves idle with loopback off: pin shows start bit, data bits 0 to 7 and stop bit, each for 16 ticks; ticks are D cycles apart | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; 160 x D cycles from the start bit edge; CFG-BASE | Module testbench; simulation |
| MFN-04 | REQ-FUNC-003 | SVA-004, TEST-004 | Last tick of a stop bit with `i_ctrl_tx_en` = 1 and transmit FIFO not empty: `reg_tx_serial` is 0 and the state is ENUM_ST_TX_START | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-05 | REQ-FUNC-004 | SVA-005, TEST-005 | `i_ctrl_tx_en` is 0 on any tick: no transmit pop occurs; a running frame continues to its stop bit | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; every cycle; CFG-BASE | Module testbench; simulation |
| MFN-06 | REQ-FUNC-006, REQ-FUNC-007 | SVA-006, TEST-006 | Stop bit sampled at 1 with receive level below 16: `o_rx_level` rises by 1 when no pop happens, and the stored byte equals the eight samples taken 16 ticks apart | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-07 | REQ-ERR-002 | SVA-007, TEST-008 | Stop bit sampled at 1 with receive level 16: `uart_irq_raw.rxlost` is 1; stored bytes and write pointer do not change | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-08 | REQ-ERR-003 | SVA-008, TEST-009 | Stop bit sampled at 0: `uart_irq_raw.frmerr` is 1, no push happens, and no new frame starts until the line is high on a tick or the receiver is disabled | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; flag next cycle; the block lasts until a high line; CFG-BASE | Module testbench; simulation |
| MFN-09 | REQ-FUNC-008 | SVA-009, TEST-010 | Start bit check finds a high line: state is ENUM_ST_RX_IDLE; no push and no error event | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-10 | REQ-FUNC-009 | SVA-010, TEST-006 | Read event for `uart_rxdata` with receive level above 0: `o_apb_prdata` carries the head byte with valid = 1 and the read pointer moves by one | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-11 | REQ-FUNC-009 | SVA-011, TEST-006 | Read event for `uart_rxdata` with receive level 0: data and valid are 0 and the read pointer does not change | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-12 | REQ-FUNC-010 | SVA-012, TEST-011 | Idle counter reaches 640: `o_irq_event[1]` is 1 and stays 1 until an accepted byte, a pop, a clear or receiver disable | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; same cycle as the counter value; CFG-BASE | Module testbench; simulation |
| MFN-13 | REQ-INT-001, REQ-INT-002 | SVA-013, TEST-012 | Level condition true, or a raw and enable pair changes: raw flag is 1 in the next cycle; `o_int_uart` equals the OR of raw AND enable of the previous cycle | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; 1 cycle each; CFG-BASE | Module testbench; simulation |
| MFN-14 | REQ-FUNC-011 | SVA-015, TEST-015 | `i_ctrl_loopback_en` is 1: `w_rx_line` equals `reg_tx_serial`, and `o_pad_uart_tx` is 1 from the next cycle | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; every cycle; CFG-BASE | Module testbench; simulation |
| MFN-15 | REQ-FUNC-012 | SVA-016, TEST-016 | `i_tx_clear` or `i_rx_clear` is 1: the matching level is 0 and the command field is 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-16 | REQ-FUNC-013 | SVA-017, TEST-016 | `i_ctrl_rx_en` is 0: state is ENUM_ST_RX_IDLE and no push or error event occurs | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle for the state; same cycle for events; CFG-BASE | Module testbench; simulation |
| MFN-17 | REQ-INT-003 | SVA-018, TEST-014 | Rising edge of a bit of `i_irq_inj`: the matching raw flag is 1 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-18 | REQ-RESET-001 | SVA-019, TEST-001 | `i_rst_n_apb` is 0: all outputs and control flip-flops have their reset values | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; same cycle; checking of other properties resumes 1 cycle after release; CFG-BASE | Module testbench; simulation |
| MCOL-01 | REQ-ERR-002 | SVA-021, TEST-008 | Good stop bit and pop with level 16: Level is 15, write pointer holds and `uart_irq_raw.rxlost` is 1 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-02 | REQ-FUNC-012 | SVA-023, TEST-016 | Receive push with `i_rx_clear` = 1: Level is 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-03 | REQ-FUNC-012 | SVA-025, TEST-016 | Transmit pop with `i_tx_clear` = 1: Level is 0 and the state is ENUM_ST_TX_START | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-04 | REQ-INT-001 | SVA-026, TEST-012 | Event bit is 1 while a write of 1 clears the same raw field: The raw field is 1 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-05 | REQ-FUNC-013 | SVA-027, TEST-016 | `i_ctrl_rx_en` is 0 in the cycle of the stop bit sample: No push, no overrun and no framing event; state is ENUM_ST_RX_IDLE | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; same cycle for events, next cycle for the state; CFG-BASE | Module testbench; simulation |
| MCOL-06 | REQ-FUNC-004 | SVA-028, TEST-005 | Tick with `i_ctrl_tx_en` = 0 while the transmitter is idle: State stays ENUM_ST_TX_IDLE and no pop happens | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-07 | REQ-FUNC-010 | SVA-029, TEST-011 | Accepted push or pop in the cycle of an idle tick: Idle counter is 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-08 | REQ-INT-003 | TEST-014 | Order of the two bus writes: the flag is set first and cleared later | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; at least 3 cycles between the two writes; CFG-BASE | Alternative to an assertion: the coincidence is unreachable |

## 13. Open items

| ID | Item | Owner | Status |
|---|---|---|---|
| MOI-01 | Metastability model and technology cell of `m_vlsit_sync` (TOP OI-011) | RTL designer | Open |
| MOI-02 | Register event cycle, confirmed by the gate netlist comparison (TOP OI-004) | RTL designer | Closed 2026-12-30 |
