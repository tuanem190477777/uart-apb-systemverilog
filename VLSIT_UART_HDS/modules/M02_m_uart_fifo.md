---
module: "m_uart_fifo"
top_specification: "../VLSIT_UART_HDS.md"
revision: "0.1"
---

# M02. m_uart_fifo module specification

This file is one section of the IP specification. The TOP specification [VLSIT_UART_HDS.md](../VLSIT_UART_HDS.md) holds the IP requirements, the register rules and the PPA targets. This file adds only what this module needs.

## 1. Overview

| Item | Value |
|---|---|
| Module | `m_uart_fifo` |
| Parent and instance names | `m_uart_core` / `u_uart_fifo_0` (transmit), `u_uart_fifo_1` (receive) |
| Purpose | Stores up to 16 bytes and gives them back in order; reports the level |
| TOP requirements implemented | REQ-FUNC-002, REQ-FUNC-007, REQ-FUNC-009, REQ-FUNC-012, REQ-ERR-001, REQ-ERR-002, REQ-RESET-001 |
| Clock and reset domains | CLK-APB, RST-APB |

## 2. Features

| Feature ID | Feature | Configuration or applicability | Requirement |
|---|---|---|---|
| MF-01 | 16 bytes, one write and one read port, one clock | Always | REQ-FUNC-002, REQ-FUNC-007 |
| MF-02 | Head byte visible without a read command; 0 when empty | Always | REQ-FUNC-009 |
| MF-03 | Write on full and read on empty are harmless | Always | REQ-ERR-001, REQ-FUNC-009 |
| MF-04 | Clear in one cycle | Always | REQ-FUNC-012 |

## 3. Functions

| Function / scenario ID | TOP operation and requirement | Inputs, configuration and prior DUT state | Sampled trigger / acceptance | Expected changes and new values | Expected holds | Clock edge and latency |
|---|---|---|---|---|---|---|
| MFN-01 | OP-001 / REQ-FUNC-002, REQ-IF-001 | CFG-BASE; `o_level` 0 to 15, `i_clear` = 0 | `i_wr_en` = 1 | `i_wr_data` is stored at the write pointer; `reg_wr_ptr` + 1; `o_level` + 1 when no read happens | All other bytes; `reg_rd_ptr` | Next cycle |
| MFN-02 | OP-002 / REQ-ERR-001 | CFG-BASE; `o_level` = 16 | `i_wr_en` = 1; rejected, `w_wr_accept` = 0 | None: the byte is dropped | All stored bytes, `reg_wr_ptr`, `o_full` = 1 | Next cycle |
| MFN-03 | OP-010 / REQ-FUNC-009 | CFG-BASE; `o_level` 1 to 16, `i_clear` = 0 | `i_rd_en` = 1 | `reg_rd_ptr` + 1; `o_level` - 1 when no write is accepted; `o_rd_data` = next byte, or 0 if none is left | Stored bytes | `o_rd_data` shows the head byte before the edge; new values in the next cycle |
| MFN-04 | OP-011 / REQ-FUNC-009 | CFG-BASE; `o_level` = 0 | `i_rd_en` = 1; ignored | None: nothing to remove | `reg_rd_ptr`, `o_level` = 0, `o_rd_data` = 0 | Next cycle |
| MFN-05 | OP-016 / REQ-FUNC-012 | CFG-BASE; any level | `i_clear` = 1 | `reg_wr_ptr` = 0, `reg_rd_ptr` = 0, `o_level` = 0, `o_empty` = 1 | Storage keeps old values, which are not visible | Next cycle |
| MFN-06 | OP-019 / REQ-RESET-001 | CFG-BASE; any state | `i_rst_n_apb` = 0 | `reg_wr_ptr` = 0, `reg_rd_ptr` = 0, `o_level` = 0, `o_empty` = 1, `o_full` = 0, `o_rd_data` = 0 | Storage has no defined value | Immediately |

Events that meet on one clock edge:

| Module collision ID | Concurrent events and applicability | Priority / combined action | Final values, holds and observation cycle | TOP collision / requirement |
|---|---|---|---|---|
| MCOL-01 | `i_wr_en` = 1 and `i_rd_en` = 1 with `o_level` 1 to 15 | Both take effect | `o_level` holds; both pointers + 1; next cycle | COL-001 / REQ-FUNC-009; COL-005 / REQ-FUNC-002 |
| MCOL-02 | `i_wr_en` = 1 and `i_rd_en` = 1 with `o_level` = 16 | Read takes effect, write is rejected | `o_level` = 15; `reg_wr_ptr` holds; next cycle | COL-002 / REQ-ERR-002; COL-012 / REQ-ERR-001 |
| MCOL-03 | `i_wr_en` = 1 and `i_rd_en` = 1 with `o_level` = 0 | Write takes effect, read is ignored | `o_level` = 1; `reg_rd_ptr` holds; next cycle | COL-003 / REQ-FUNC-009 |
| MCOL-04 | `i_clear` = 1 with `i_wr_en` or `i_rd_en` or both | Clear wins | Pointers and `o_level` = 0; the written byte is dropped; next cycle | COL-004 / REQ-FUNC-012; COL-006 / REQ-FUNC-012 |

## 4. Architecture

### 4.1 Function blocks and child instances

| Block | Type | Function | State elements | Inputs (from) | Outputs (to) |
|---|---|---|---|---|---|
| Level and pointers | function | Accepts a write when `o_level` is not 16 and `i_clear` is 0. Moves the pointers. Priority: reset, clear, then write and read independently. The level is the 5-bit difference of the pointers | `reg_wr_ptr` (5), `reg_rd_ptr` (5) | `i_wr_en`, `i_rd_en`, `i_clear` (parent) | `w_wr_accept` and write address (Byte storage), read address (Read selection), `o_level`, `o_empty`, `o_full` (parent) |
| Byte storage | function | Writes `i_wr_data` at the low 4 bits of `reg_wr_ptr` when `w_wr_accept` is 1; holds otherwise. No reset | `reg_mem` (16 x 8) | `w_wr_accept`, write address, `i_wr_data` (parent) | `reg_mem` (Read selection) |
| Read selection | function | Selects the byte at the low 4 bits of `reg_rd_ptr`; gives 0 when the FIFO is empty | None: combinational | `reg_mem`, read address, `o_empty` | `o_rd_data` (parent) |

The module has no child instance.

### 4.2 Block diagram

![Block diagram of m_uart_fifo](figures/uart_fifo_block_diagram.svg)

```json
{
  "page_name": "BLOCK_DIAGRAM",
  "out_name": "uart_fifo_block_diagram.drawio",
  "table_suffix": "",
  "layout": {
    "gap_h": 180,
    "gap_v": 110,
    "margin": 100,
    "block_h": 60
  },
  "top": {
    "frame_label": [
      "u_uart_fifo",
      "(m_uart_fifo)"
    ],
    "block_label": [
      "u_uart_fifo",
      "(m_uart_fifo)"
    ],
    "block_row": [
      "m_uart_fifo",
      "Synchronous FIFO of 16 bytes with level output.",
      "TOP section 14.2"
    ]
  },
  "frame_row": [
    "m_uart_fifo frame",
    "Synchronous FIFO of 16 bytes with level output.",
    "TOP section 14.2"
  ],
  "frame_interfaces": [
    "CMD",
    "LVL",
    "i_wr_data",
    "o_rd_data",
    "CRAPB"
  ],
  "blocks": [
    {
      "key": "CTL",
      "label": [
        "Level and pointers",
        "(function)"
      ],
      "width": 240,
      "row": 0,
      "col": 0,
      "row_name": "Level and pointers (function)",
      "function": "Accepts or rejects writes and reads, moves both pointers, counts the stored bytes and handles the clear command.",
      "source": "M02 section 4.1",
      "block_type": "function"
    },
    {
      "key": "MEM",
      "label": [
        "Byte storage",
        "(function)"
      ],
      "width": 160,
      "row": 0,
      "col": 1,
      "row_name": "Byte storage (function)",
      "function": "Sixteen byte registers with one write port.",
      "source": "M02 section 4.1",
      "block_type": "function"
    },
    {
      "key": "RDM",
      "label": [
        "Read selection",
        "(function)"
      ],
      "width": 180,
      "row": 1,
      "col": 1,
      "row_name": "Read selection (function)",
      "function": "Shows the oldest byte without a read delay.",
      "source": "M02 section 4.1",
      "block_type": "function"
    }
  ],
  "connectors": [
    {
      "id": "WEN",
      "src": "CTL",
      "src_side": "R",
      "dst": "MEM",
      "dst_side": "L"
    },
    {
      "id": "RPTR",
      "src": "CTL",
      "src_side": "B",
      "dst": "RDM",
      "dst_side": "L"
    },
    {
      "id": "MEMQ",
      "src": "MEM",
      "src_side": "B",
      "dst": "RDM",
      "dst_side": "T"
    }
  ],
  "externals": [
    {
      "id": "CMD",
      "block": "CTL",
      "side": "L",
      "dir": "in",
      "pos": -10,
      "text": [
        "CMD",
        "i_wr_en, i_rd_en, i_clear"
      ]
    },
    {
      "id": "LVL",
      "block": "CTL",
      "side": "L",
      "dir": "out",
      "pos": 10,
      "text": [
        "LVL",
        "o_level, o_empty, o_full"
      ]
    },
    {
      "id": "i_wr_data",
      "block": "MEM",
      "side": "R",
      "dir": "in",
      "pos": 0,
      "text": [
        "i_wr_data"
      ]
    },
    {
      "id": "o_rd_data",
      "block": "RDM",
      "side": "R",
      "dir": "out",
      "pos": 0,
      "text": [
        "o_rd_data"
      ]
    },
    {
      "id": "CRAPB",
      "block": "CTL",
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
          "block": "MEM",
          "side": "T",
          "pos": 0
        }
      ]
    }
  ],
  "interfaces": [
    {
      "id": "CMD",
      "name": "FIFO commands",
      "category": "custom",
      "active": "m_uart_core -> m_uart_fifo",
      "signals": "i_wr_en, i_rd_en, i_clear"
    },
    {
      "id": "LVL",
      "name": "FIFO state",
      "category": "custom",
      "active": "m_uart_fifo -> m_uart_core",
      "signals": "o_level, o_empty, o_full"
    },
    {
      "id": "i_wr_data",
      "name": "Write byte",
      "category": "custom",
      "active": "m_uart_core -> m_uart_fifo",
      "signals": "i_wr_data"
    },
    {
      "id": "o_rd_data",
      "name": "Oldest byte",
      "category": "custom",
      "active": "m_uart_fifo -> m_uart_core",
      "signals": "o_rd_data"
    },
    {
      "id": "WEN",
      "name": "Accepted write",
      "category": "custom",
      "active": "Level and pointers -> Byte storage",
      "signals": "w_wr_accept, reg_wr_ptr"
    },
    {
      "id": "RPTR",
      "name": "Read position",
      "category": "custom",
      "active": "Level and pointers -> Read selection",
      "signals": "reg_rd_ptr"
    },
    {
      "id": "MEMQ",
      "name": "Stored bytes",
      "category": "custom",
      "active": "Byte storage -> Read selection",
      "signals": "reg_mem"
    },
    {
      "id": "CRAPB",
      "name": "Clock and reset",
      "category": "custom",
      "active": "SoC -> storage and control",
      "signals": "i_clk_apb, i_rst_n_apb (the byte storage uses the clock only)"
    }
  ],
  "legend_note": "Dashed boxes are function blocks in the RTL of the module.",
  "library_sha256": "D1631ACF98A920526B235E8970FEDDC9305EA2F0D6A35C6529CD220D62AFABB6"
}
```

*Figure 4-2. Block diagram of m_uart_fifo. Source: `figures/uart_fifo_block_diagram.drawio` (draw.io, VLSIT library, drawn by `vlsit_spec_diagram.py`).*

## 5. Interface

### 5.1 Port table

| Port | Direction | Width | Signal type | Clock domain | Reset value | Function | Connected to |
|---|---|---|---|---|---|---|---|
| i_clk_apb | input | 1 | clock | CLK-APB | N/A: input | Clock | `i_clk_apb` of the parent |
| i_rst_n_apb | input | 1 | reset | CLK-APB | 0 active | Reset, active low | `i_rst_n_apb` of the parent |
| i_clear | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Empties the FIFO | `i_tx_clear` or `i_rx_clear` |
| i_wr_en | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Write one byte | `reg_tx_push` or `w_rx_push` |
| i_wr_data | input | 8 | data (valid with `i_wr_en`) | CLK-APB | N/A: input | Byte to store | `i_tx_data` or `w_rx_byte` |
| i_rd_en | input | 1 | pulse (1 cycle) | CLK-APB | N/A: input | Remove the head byte | `w_tx_pop` or `w_rx_pop` |
| o_rd_data | output | 8 | data (valid while `o_empty` = 0) | CLK-APB | 0 | Head byte | Transmit engine or `o_rx_data` |
| o_level | output | 5 | level | CLK-APB | 0 | Number of stored bytes | `w_tx_level` or `w_rx_level` |
| o_empty | output | 1 | level | CLK-APB | 1 | `o_level` is 0 | `w_tx_empty` or `w_rx_empty` |
| o_full | output | 1 | level | CLK-APB | 0 | `o_level` is 16 | `w_tx_full` or `w_rx_full` |

### 5.2 Interface groups and protocol

| Group | Ports | Protocol | TOP section |
|---|---|---|---|
| Write | `i_wr_en`, `i_wr_data`, `o_full` | One byte per cycle; no handshake; a write at `o_full` = 1 is dropped | 10.4 |
| Read | `i_rd_en`, `o_rd_data`, `o_empty` | Head byte is visible before the read; a read at `o_empty` = 1 is ignored | 10.4 |
| Clear and level | `i_clear`, `o_level` | Clear wins; the level is valid in every cycle | 10.4 |

## 6. Parameters

| Parameter | Default | Legal values | Effect on ports, logic and latency |
|---|---|---|---|
| LPARA_FIFO_DEPTH (local) | 16 | 16 only | Pointer and level width 5 |

## 7. FSMs

None: the module has only two pointers; the level gives all conditions.

## 8. Waveforms

| WF ID | Function | Scenario | Signals | Figure |
|---|---|---|---|---|
| MWF-01 | MFN-01, MFN-03, MFN-04, MCOL-01, MCOL-03 | Success, and corner: empty | Commands, accept, pointers, level, empty, full, read data | [figures/mwf_fifo_001_push_pop.svg](figures/mwf_fifo_001_push_pop.svg) |
| MWF-02 | MFN-02, MCOL-02 | Error: full | Commands, accept, pointers, level, empty, full, read data | [figures/mwf_fifo_002_full.svg](figures/mwf_fifo_002_full.svg) |
| MWF-03 | MFN-05, MCOL-04 | Corner: clear with write and read | Commands, accept, pointers, level, empty, full, read data | [figures/mwf_fifo_003_clear.svg](figures/mwf_fifo_003_clear.svg) |
| MWF-04 | MFN-06 | Reset | Levels during reset | [WF-001](../figures/wf_001_reset.svg) of the TOP |

![MWF-01 Success, and corner: empty](figures/mwf_fifo_001_push_pop.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p........."
  },
  [
   "Command",
   {
    "name": "i_clear",
    "wave": "0........."
   },
   {
    "name": "i_wr_en",
    "wave": "01..0...10"
   },
   {
    "name": "i_wr_data",
    "wave": "x===x...=x",
    "data": [
     "0xA1",
     "0xB2",
     "0xC3",
     "0xD4"
    ]
   },
   {
    "name": "i_rd_en",
    "wave": "0..101...0"
   }
  ],
  [
   "State",
   {
    "name": "w_wr_accept",
    "wave": "01..0...10"
   },
   {
    "name": "reg_wr_ptr",
    "wave": "=.===....=",
    "data": [
     "0",
     "1",
     "2",
     "3",
     "4"
    ]
   },
   {
    "name": "reg_rd_ptr",
    "wave": "=...=.==..",
    "data": [
     "0",
     "1",
     "2",
     "3"
    ]
   },
   {
    "name": "o_level",
    "wave": "=.==..==.=",
    "data": [
     "0",
     "1",
     "2",
     "1",
     "0",
     "1"
    ]
   },
   {
    "name": "o_empty",
    "wave": "1.0....1.0"
   },
   {
    "name": "o_full",
    "wave": "0........."
   },
   {
    "name": "o_rd_data",
    "wave": "=.=.=.==.=",
    "data": [
     "0x00",
     "0xA1",
     "0xB2",
     "0xC3",
     "0x00",
     "0xD4"
    ]
   }
  ]
 ],
 "head": {
  "text": "Push, simultaneous push and pop, and pop on empty"
 },
 "foot": {
  "text": "A pop on empty changes nothing; a push that meets it is accepted"
 },
 "config": {
  "hscale": 2
 }
}
```

![MWF-02 Error: full](figures/mwf_fifo_002_full.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p......"
  },
  [
   "Command",
   {
    "name": "i_clear",
    "wave": "0......"
   },
   {
    "name": "i_wr_en",
    "wave": "01..010"
   },
   {
    "name": "i_wr_data",
    "wave": "x===x=x",
    "data": [
     "0xA1",
     "0xB2",
     "0xC3",
     "0xD4"
    ]
   },
   {
    "name": "i_rd_en",
    "wave": "0..10.."
   }
  ],
  [
   "State",
   {
    "name": "w_wr_accept",
    "wave": "010..10"
   },
   {
    "name": "reg_wr_ptr",
    "wave": "=.=...=",
    "data": [
     "15",
     "16",
     "17"
    ]
   },
   {
    "name": "reg_rd_ptr",
    "wave": "=...=..",
    "data": [
     "0",
     "1"
    ]
   },
   {
    "name": "o_level",
    "wave": "=.=.=.=",
    "data": [
     "15",
     "16",
     "15",
     "16"
    ]
   },
   {
    "name": "o_empty",
    "wave": "0......"
   },
   {
    "name": "o_full",
    "wave": "0.1.0.1"
   },
   {
    "name": "o_rd_data",
    "wave": "=...=..",
    "data": [
     "0x01",
     "0x02"
    ]
   }
  ]
 ],
 "head": {
  "text": "Push on full is rejected, also when a pop happens in the same cycle"
 },
 "foot": {
  "text": "0xB2 and 0xC3 are rejected; 0xD4 is accepted after the pop made room"
 },
 "config": {
  "hscale": 2
 }
}
```

![MWF-03 Corner: clear with write and read](figures/mwf_fifo_003_clear.svg)

```wavedrom
{
 "signal": [
  {
   "name": "i_clk_apb",
   "wave": "p...."
  },
  [
   "Command",
   {
    "name": "i_clear",
    "wave": "010.."
   },
   {
    "name": "i_wr_en",
    "wave": "01010"
   },
   {
    "name": "i_wr_data",
    "wave": "x=x=x",
    "data": [
     "0xA1",
     "0xB2"
    ]
   },
   {
    "name": "i_rd_en",
    "wave": "010.."
   }
  ],
  [
   "State",
   {
    "name": "w_wr_accept",
    "wave": "0..10"
   },
   {
    "name": "reg_wr_ptr",
    "wave": "=.=.=",
    "data": [
     "3",
     "0",
     "1"
    ]
   },
   {
    "name": "reg_rd_ptr",
    "wave": "=....",
    "data": [
     "0"
    ]
   },
   {
    "name": "o_level",
    "wave": "=.=.=",
    "data": [
     "3",
     "0",
     "1"
    ]
   },
   {
    "name": "o_empty",
    "wave": "0.1.0"
   },
   {
    "name": "o_full",
    "wave": "0...."
   },
   {
    "name": "o_rd_data",
    "wave": "=.=.=",
    "data": [
     "0x01",
     "0x00",
     "0xB2"
    ]
   }
  ]
 ],
 "head": {
  "text": "Clear wins over push and pop"
 },
 "foot": {
  "text": "0xA1 is discarded and the FIFO is empty in the next cycle"
 },
 "config": {
  "hscale": 2
 }
}
```

## 9. Registers used

None: the parent connects the register fields.

## 10. PPA

| Clock domain | Target frequency | Depth target (TOP 13.1) | Deepest path of this module (estimate and method) | Decision |
|---|---|---|---|---|
| CLK-APB | 50 MHz | 40 FO4 | 10 FO4: `reg_rd_ptr` to `o_rd_data` (16:1 byte multiplexer 8, empty mask 2; hand estimate). It continues in the parent, see TOP DP-001 | Within target; no output register |

Area and power estimate: 138 flip-flops for each instance (128 storage, 10 pointer bits). Only the addressed byte changes at a write.

## 11. Reset, errors and corner cases

- Reset sets both pointers to 0, so the FIFO is empty. The storage has no reset and is not visible while the FIFO is empty.
- The 5-bit pointers return from 31 to 0; the level stays right because both use the same width.
- A dropped write gives no signal from this module. The parent reports a lost receive byte with `w_rx_lost`; a lost transmit byte has no flag (TOP ASM-009).
- `o_full` and `o_empty` are never 1 together.

## 12. Verification notes

| Module function / collision ID | TOP REQ ID | TOP SVA / TEST ID | Trigger and required or forbidden observation | Clock / edge, reset, cycle window and configuration | Checker owner / method or alternate check |
|---|---|---|---|---|---|
| MFN-01 | REQ-FUNC-002, REQ-IF-001 | SVA-001, TEST-004 | Accepted `uart_txdata` write with `o_tx_level` below 16, no pop and no clear: `o_tx_level` rises by 1 and the last stored byte equals the written byte | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; exactly 2 cycles after the first ACCESS cycle; CFG-BASE | Module testbench; simulation |
| MFN-02 | REQ-ERR-001 | SVA-002, TEST-004 | Transmit push while `o_tx_level` is 16: stored bytes and write pointer do not change; `o_apb_pslverr` stays 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-03 | REQ-FUNC-009 | SVA-010, TEST-006 | Read event for `uart_rxdata` with receive level above 0: `o_apb_prdata` carries the head byte with valid = 1 and the read pointer moves by one | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-04 | REQ-FUNC-009 | SVA-011, TEST-006 | Read event for `uart_rxdata` with receive level 0: data and valid are 0 and the read pointer does not change | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-05 | REQ-FUNC-012 | SVA-016, TEST-016 | `i_tx_clear` or `i_rx_clear` is 1: the matching level is 0 and the command field is 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MFN-06 | REQ-RESET-001 | SVA-019, TEST-001 | `i_rst_n_apb` is 0: all outputs and control flip-flops have their reset values | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; same cycle; checking of other properties resumes 1 cycle after release; CFG-BASE | Module testbench; simulation |
| MCOL-01 | REQ-FUNC-009 | SVA-020, TEST-018 | Receive push and pop with level 1 to 15: Level is unchanged and both pointers move by one | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-01 | REQ-FUNC-002 | SVA-024, TEST-018 | Transmit push and pop with level 1 to 15: Level is unchanged and both pointers move by one | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-02 | REQ-ERR-002 | SVA-021, TEST-008 | Good stop bit and pop with level 16: Level is 15, write pointer holds and `uart_irq_raw.rxlost` is 1 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-02 | REQ-ERR-001 | SVA-030, TEST-004 | Transmit push and pop with level 16: Level is 15 and the write pointer holds | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-03 | REQ-FUNC-009 | SVA-022, TEST-018 | Receive push and read event with level 0: Level is 1 and the read data is 0 with valid = 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-04 | REQ-FUNC-012 | SVA-023, TEST-016 | Receive push with `i_rx_clear` = 1: Level is 0 | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |
| MCOL-04 | REQ-FUNC-012 | SVA-025, TEST-016 | Transmit pop with `i_tx_clear` = 1: Level is 0 and the state is ENUM_ST_TX_START | `i_clk_apb` rising edge; off during reset, on again 1 cycle after release; next cycle; CFG-BASE | Module testbench; simulation |

## 13. Open items

None: all behavior of this module is decided. TOP section 20 holds the open items of the IP.
