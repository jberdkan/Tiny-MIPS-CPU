# Tiny-MIPS-CPU
# Tiny MIPS CPU — Full ASIC Design Flow

A multi-cycle MIPS processor implemented in Verilog HDL and taken through a complete ASIC back-end flow: RTL design, functional verification, logic synthesis, DFT/scan insertion, ATPG, place-and-route, and pad-frame integration.

**Tools:** Synopsys Design Compiler · Synopsys TetraMAX · Cadence Innovus 18.10 · Cadence Xcelium · Cadence Virtuoso  
**Technology:** OSU 0.5 µm standard-cell library

---

## Results Summary

| Metric | Value |
|---|---|
| Stuck-at fault coverage (TetraMAX) | **99.49%** |
| Transition-delay fault coverage | **98.09%** |
| ATPG patterns (stuck-at) | 122 |
| Die area | **0.825 mm²** (907 × 909 µm) |
| Total cell area | 19,357.44 µm² |
| Total cells | 1,425 (1,258 combinational, 144 sequential) |
| Max clock frequency (synthesis) | ~104 MHz |
| P&R clock target | 25 MHz (40 ns) |
| Post-route worst negative slack | +7.267 ns (zero violations) |
| Timed endpoints (post-route) | 439 |
| Scan chain length | 132 cells |
| Signal pads | 31 (12 input, 19 output) |
| Estimated power @ 25 MHz, 5V | ~49.21 mW |

---

## Architecture

Multi-cycle datapath controlled by a 13-state FSM. A single 8-bit datapath is reused across fetch, decode, execute, memory, and write-back stages. The 8-bit memory interface requires 4 fetch cycles to load a 32-bit instruction (byte-serial).

### Supported Instructions

| Type | Instructions |
|---|---|
| R-type | `add`, `sub`, `and`, `or`, `slt` |
| I-type | `addi`, `lb`, `sb` |
| Control flow | `beq`, `j` |

### RTL Hierarchy

```
mips.v
├── controller.v       (13-state FSM)
├── alucontrol.v
└── datapath.v
    ├── alu.v          (AND, OR, ADD, SUB, SLT)
    ├── regfile.v      (8 × 8-bit registers)
    ├── zerodetect.v
    ├── flop.v / flopen.v / flopenr.v
    ├── mux2.v / mux4.v / mux23.v
    └── ram.v          (256 × 8-bit memory)
```

---

## Design Flow

### 1. Functional Verification
Self-checking testbench (`tb_mips_final.v`) verifies all instruction classes with automated pass/fail checks. Final result: **TB_MIPS_FINAL PASSED** — all register values, memory operations, branch/jump behavior, and instruction coverage confirmed correct.

### 2. Synthesis (Synopsys Design Compiler)
- Target clock: 10 ns (100 MHz) — met with 3.909 ns slack
- Scan insertion: mux-D flip-flops, single scan chain of 132 cells
- Post-DFT DRC: 20 warnings (all non-blocking), all from the PC's asynchronous reset architecture

### 3. ATPG (Synopsys TetraMAX)
- **Stuck-at:** 99.49% coverage, 122 patterns
- **Transition-delay:** 98.09% coverage, 318 patterns
- Undetectable faults (2.40%) are structurally redundant nodes (hard-wired `$zero` register, tied constants)

### 4. Place & Route (Cadence Innovus 18.10)
- Floorplan: 907 × 909 µm die, 849 × 849 µm core, 55.47% effective density
- 811 standard cells placed and legalized
- Post-CTS detailed routing: zero opens, zero shorts
- Post-route STA at 25 MHz: **zero violating paths** across all 439 endpoints
- Minor DRVs (23 max-cap, 1 max-fanout) — no timing impact

### 5. Pad-Frame Integration (Cadence Virtuoso + CCAR)
- Frame: UofU\_Pads `Frame2h_68` (68-pad, two-unit horizontal)
- 31 signal pads auto-routed via CCAR with zero unconnected nets or shorts
- Power/ground routed via 28.8 µm metal1 strips

---

## Repository Structure

```
src/                  RTL source files
  mips.v              Top-level CPU
  controller.v        FSM-based control unit
  datapath.v          Datapath
  alu.v               ALU
  alucontrol.v        ALU control decoder
  regfile.v           Register file
  ram.v               Shared instruction/data memory
  flop.v              8-bit D flip-flop
  flopen.v            8-bit flip-flop with enable
  flopenr.v           8-bit flip-flop with enable and reset
  mux2.v / mux4.v / mux23.v  Multiplexers
  zerodetect.v        Zero detection
  ram.dat             Memory initialization file
tb/
  tb_mips_final.v     Self-checking testbench
scripts/
  dc_syn.tcl          Design Compiler synthesis script
  tmax_atpg.tcl       TetraMAX ATPG script
```

---

## Running Simulation

Requires Cadence Xcelium (or compatible Verilog simulator):

```bash
xcelium tb_mips_final.v src/mips.v src/controller.v src/datapath.v \
        src/alu.v src/alucontrol.v src/regfile.v src/ram.v \
        src/flop.v src/flopen.v src/flopenr.v \
        src/mux2.v src/mux4.v src/mux23.v src/zerodetect.v
```

Expected output: `TB_MIPS_FINAL PASSED`

> **Note:** Synthesis and P&R require Synopsys Design Compiler, TetraMAX, and Cadence Innovus with the OSU 0.5 µm standard-cell library — institutional licenses required.

---

*ECE 6250 VLSI Physical Design — George Washington University*
