# 8-Bit APB Timer IP — SystemVerilog Verification

![Language](https://img.shields.io/badge/Language-SystemVerilog-blue?style=flat-square)
![Simulator](https://img.shields.io/badge/Simulator-QuestaSim-green?style=flat-square)
![Regression](https://img.shields.io/badge/Regression-60%2F60%20Passed-brightgreen?style=flat-square)
![Coverage](https://img.shields.io/badge/Functional%20Coverage-100%25%20(66%2F66%20bins)-brightgreen?style=flat-square)

A complete, industry-style **SystemVerilog layered (UVM-like) verification environment** for an **8-bit APB Timer IP**, developed and signed off in **QuestaSim**. The project covers full specification analysis, verification planning, reusable BFM/environment architecture, directed & constrained-random testing, automated regression, root-cause waveform debugging, and **100% functional coverage closure**.

---

## 📑 Table of Contents

- [1. Project Overview](#1-project-overview)
- [2. DUT Architecture & Specifications](#2-dut-architecture--specifications)
  - [2.1 Top-Level Block Diagram](#21-top-level-block-diagram)
  - [2.2 Signal Definition](#22-signal-definition)
  - [2.3 Register Summary](#23-register-summary)
  - [2.4 Register Details](#24-register-details)
- [3. Verification Methodology & DV Workflow](#3-verification-methodology--dv-workflow)
- [4. Testbench Architecture](#4-testbench-architecture)
- [5. Key RTL Observations & Debugging Highlights](#5-key-rtl-observations--debugging-highlights)
- [6. Verification Results](#6-verification-results)
  - [6.1 Regression Summary](#61-regression-summary)
  - [6.2 Functional Coverage Closure](#62-functional-coverage-closure)
  - [6.3 Waveform Verification](#63-waveform-verification)
- [7. Repository Structure](#7-repository-structure)
- [8. How to Run](#8-how-to-run)
- [9. Author](#author)

---

## 1. Project Overview

The **8-bit APB Timer IP** (`timer_top`) is a dual-clock peripheral configured over an **AMBA APB** slave interface (`pclk = 50 MHz`) while counting on a separate kernel clock domain (`ker_clk = 200 MHz`). It supports programmable clock prescaling (`div1`, `div2`, `div4`, `div8`), bidirectional counting (up/down), programmable reload via `TDR`, Write-1-to-Clear (`W1C`) status flags, and maskable overflow/underflow interrupts.

### Key Achievements
- **Verification Plan:** Authored and tracked **32 unique testcases** across 5 functional sections — see [`docs/VERIFICATION_PLAN.md`](docs/VERIFICATION_PLAN.md).
- **Automated Regression:** Executed **60 randomized/directed runs** via [`sim/regress.pl`](sim/regress.pl) with **60/60 Passed (`0` errors)** — see [`sim/regress.rpt`](sim/regress.rpt).
- **100% Functional Coverage:** Closed **66/66 bins across 6 covergroups** (14 coverpoints & crosses) — see [`sim/cov_report.txt`](sim/cov_report.txt).
- **Deep RTL Debugging:** Diagnosed and verified subtle dual-clock prescaler behavior (`div4`/`div8` sticky `s_ovf`/`s_udf` pulse) and down-count no-load wrap behavior directly through waveform analysis.

---

## 2. DUT Architecture & Specifications

### 2.1 Top-Level Block Diagram

The DUT (`timer_top`) integrates four submodules color-coded by clock domain (**Pclk domain**, **Ker_clk domain**, and **Clk_in domain**):

```mermaid
flowchart LR
    KER(["ker_clk (200 MHz)"])
    APB(["APB bus"])
    IRQ(["interrupt"])

    subgraph TOP ["8-bit timer (timer_top)"]
        direction LR
        subgraph PCLK_GRP [" "]
            direction TB
            REG["Register<br/>(TCR / TSR / TDR / TIE)"]
            INT["Interrupt<br/>(Mask & Combine)"]
        end
        DIV["Clock divisor<br/>(div1 / div2 / div4 / div8)"]
        CNT["Counter<br/>(8-bit Up/Down)"]

        REG --> DIV
        REG --> INT
        DIV -->|"clk_in"| CNT
        REG <--> CNT
    end

    KER --> DIV
    APB <==> REG
    INT --> IRQ

    classDef pclkDomain fill:#CCF2FF,stroke:#0284C7,stroke-width:2px,color:#0C4A6E
    classDef kerDomain fill:#DBEAFE,stroke:#2563EB,stroke-width:2px,color:#1E3A8A
    classDef clkinDomain fill:#FECACA,stroke:#DC2626,stroke-width:2px,color:#7F1D1D
    classDef portNode fill:#F8FAFC,stroke:#475569,stroke-width:1.5px,color:#0F172A

    class REG,INT pclkDomain
    class DIV kerDomain
    class CNT clkinDomain
    class KER,APB,IRQ portNode

    style TOP fill:#FFFFFF,stroke:#0F172A,stroke-width:2px,color:#0F172A
    style PCLK_GRP fill:transparent,stroke:none
```

> **Clock Domain Legend:** 🟦 **Cyan** = `pclk` domain (`Register`, `Interrupt`) · 🔷 **Blue** = `ker_clk` domain (`Clock divisor`) · 🟥 **Red** = `clk_in` domain (`Counter`).

### 2.2 Signal Definition

| Signal | Direction | Width | Clock Domain | Description |
| :--- | :---: | :---: | :---: | :--- |
| `pclk` | Input | 1 | `pclk` | APB bus clock (`50 MHz`, `20 ns` period). |
| `ker_clk` | Input | 1 | `ker_clk` | Timer kernel clock (`200 MHz`, `5 ns` period). |
| `presetn` | Input | 1 | Async / `pclk` | Active-low reset. |
| `psel` | Input | 1 | `pclk` | APB slave select. |
| `penable` | Input | 1 | `pclk` | APB enable phase indicator. |
| `pwrite` | Input | 1 | `pclk` | APB transfer direction (`1` = Write, `0` = Read). |
| `paddr` | Input | 8 | `pclk` | APB register address (`0x00–0x03` valid; `0x04–0xFF` reserved). |
| `pwdata` | Input | 8 | `pclk` | APB write data bus. |
| `prdata` | Output | 8 | `pclk` | APB read data bus (`8'h00` for reserved addresses). |
| `pready` | Output | 1 | `pclk` | APB ready handshake (zero wait-state, tied `1'b1`). |
| `interrupt` | Output | 1 | `pclk` | Active-high level interrupt (`(ovf & overflow_en) OR (udf & underflow_en)`). |

### 2.3 Register Summary

| Offset | Register | Name | Access | Reset Value | Description |
| :---: | :---: | :--- | :---: | :---: | :--- |
| `0x00` | **TCR** | Timer Control Register | R/W | `8'h00` | Prescaler (`[4:3]`), load (`[2]`), direction (`[1]`), enable (`[0]`). |
| `0x01` | **TSR** | Timer Status Register | R/W1C | `8'h00` | Underflow (`[1]`) and overflow (`[0]`) status flags. |
| `0x02` | **TDR** | Timer Data Register | R/W | `8'h00` | 8-bit preload value loaded into counter when `TCR.load = 1`. |
| `0x03` | **TIE** | Timer Interrupt Enable | R/W | `8'h00` | Enables underflow (`[1]`) and overflow (`[0]`) interrupts. |
| `0x04–0xFF` | *Reserved* | Reserved Address Space | R/O | `8'h00` | Reads return `8'h00`; writes are ignored. |

### 2.4 Register Details

#### `TCR` — Timer Control Register (`0x00`)
| Bits | Field | Access | Reset | Description |
| :---: | :--- | :---: | :---: | :--- |
| `[7:5]` | `RESERVED` | R/O | `3'b000` | Reserved; reads as `0`. |
| `[4:3]` | `clk_div` | R/W | `2'b00` | Kernel clock prescaler: `00` = ÷1 (`5 ns`), `01` = ÷2 (`10 ns`), `10` = ÷4 (`20 ns`), `11` = ÷8 (`40 ns`). |
| `[2]` | `load` | R/W | `1'b0` | `1` = Load `TDR` into internal counter; `0` = Normal counting. |
| `[1]` | `count_down` | R/W | `1'b0` | `0` = Count up (`0x00 → 0xFF`), `1` = Count down (`0xFF → 0x00`). |
| `[0]` | `timer_en` | R/W | `1'b0` | `1` = Enable counter, `0` = Pause/disable counter. |

#### `TSR` — Timer Status Register (`0x01`)
| Bits | Field | Access | Reset | Description |
| :---: | :--- | :---: | :---: | :--- |
| `[7:2]` | `RESERVED` | R/O | `6'b0` | Reserved; reads as `0`. |
| `[1]` | `udf` | R/W1C | `1'b0` | Set on counter underflow (`0x00 → 0xFF`). Write `1` to clear; write `0` has no effect. |
| `[0]` | `ovf` | R/W1C | `1'b0` | Set on counter overflow (`0xFF → 0x00`). Write `1` to clear; write `0` has no effect. |

#### `TDR` — Timer Data Register (`0x02`)
| Bits | Field | Access | Reset | Description |
| :---: | :--- | :---: | :---: | :--- |
| `[7:0]` | `tdr_val` | R/W | `8'h00` | 8-bit reload data value (`0x00–0xFF`). |

#### `TIE` — Timer Interrupt Enable (`0x03`)
| Bits | Field | Access | Reset | Description |
| :---: | :--- | :---: | :---: | :--- |
| `[7:2]` | `RESERVED` | R/O | `6'b0` | Reserved; reads as `0`. |
| `[1]` | `underflow_en` | R/W | `1'b0` | `1` = Enable interrupt on `TSR.udf`; `0` = Mask. |
| `[0]` | `overflow_en` | R/W | `1'b0` | `1` = Enable interrupt on `TSR.ovf`; `0` = Mask. |

---

## 3. Verification Methodology & DV Workflow

This project follows a structured Design Verification lifecycle:

1. **Specification Analysis:** Extracted all APB timing rules, register bit-masks, clock-domain relationships (`pclk` vs. `ker_clk`), and interrupt/W1C behaviors.
2. **Verification Planning:** Decomposed requirements into 5 verification sections, 32 testcases, and 6 functional covergroups ([`docs/VERIFICATION_PLAN.md`](docs/VERIFICATION_PLAN.md)).
3. **Layered Testbench Construction:** Built a reusable OOP SystemVerilog environment (`stimulus`, `driver`, `monitor`, `scoreboard`, `environment`) connected via `mailbox` (`s2d_mb`, `m2s_mb`) and a virtual `dut_if` interface.
4. **Directed & Constrained-Random Testing:** Implemented `base_test` helper tasks (`write_reg`, `read_reg`, `load_tdr`, `wait_for_interrupt`, `check_wrap_timing`, `stop_timer`) and extended 32 test classes including a 24-iteration constrained-random stress test (`timer_random_stress_test`).
5. **Automated Regression & Coverage Closure:** Ran 60 seeded simulations via [`sim/regress.pl`](sim/regress.pl), merged `.ucdb` databases with `vcover merge`, analyzed coverage holes, and closed **100% (66/66 bins)**.
6. **Waveform Debug & Signoff:** Verified RTL corner behaviors in QuestaSim Wave View and archived clean regression & coverage reports.

---

## 4. Testbench Architecture

```mermaid
flowchart LR
    subgraph TB ["testbench"]
        direction LR
        subgraph TEST ["test (base_test / 32 Testcases)"]
            direction LR
            subgraph ENV ["environment"]
                direction LR
                subgraph LEFT [" "]
                    direction TB
                    SCB["Scoreboard<br/>(6 Covergroups)"]
                    STIM["Stimulus<br/>(packet)"]
                end
                subgraph MB [" "]
                    direction TB
                    M2S["m2s_mb"]
                    S2D["s2d_mb"]
                end
                subgraph RIGHT [" "]
                    direction TB
                    MON["Monitor<br/>(VIR IF)"]
                    DRV["Driver<br/>(VIR IF)"]
                end

                MON --> M2S --> SCB
                STIM --> S2D --> DRV
            end
            VIF["VIR IF"]
            DRV <--> VIF
            MON <--> VIF
        end

        IF["interface<br/>(dut_if)"]
        DUT["DUT<br/>(timer_top)"]

        VIF <--> IF
        IF <==> DUT
    end

    classDef compNode fill:#FFF1F2,stroke:#B91C1C,stroke-width:2px,color:#7F1D1D
    classDef mbNode fill:#3B82F6,stroke:#1D4ED8,stroke-width:1.5px,color:#FFFFFF
    classDef vifNode fill:#FEF9C3,stroke:#A16207,stroke-width:1.5px,color:#713F12
    classDef dutNode fill:#E2E8F0,stroke:#334155,stroke-width:2px,color:#0F172A

    class SCB,STIM,MON,DRV compNode
    class M2S,S2D mbNode
    class VIF,IF vifNode
    class DUT dutNode

    style TB fill:#FFFFFF,stroke:#0F172A,stroke-width:2px,color:#0F172A
    style TEST fill:#FFFFFF,stroke:#B91C1C,stroke-width:1.5px,color:#991B1B
    style ENV fill:#FFFFFF,stroke:#2563EB,stroke-width:1.5px,color:#1E40AF
    style LEFT fill:transparent,stroke:none
    style MB fill:transparent,stroke:none
    style RIGHT fill:transparent,stroke:none
```

| Component | File | Responsibility |
| :--- | :--- | :--- |
| **Top Testbench** | [`tb/testbench.sv`](tb/testbench.sv) | Generates `pclk` (`50 MHz`), `ker_clk` (`200 MHz`), `presetn`; instantiates `dut_if`, `timer_top`, and selects testcase via `+TESTNAME`. |
| **Interface** | [`tb/dut_interface.sv`](tb/dut_interface.sv) | Encapsulates APB bus signals, dual clocks, reset, and `interrupt`. |
| **Environment** | [`tb/environment.sv`](tb/environment.sv) | Instantiates and connects `stimulus`, `driver`, `monitor`, and `scoreboard` via `s2d_mb` and `m2s_mb`. |
| **Driver** | [`tb/driver.sv`](tb/driver.sv) | APB Master BFM driving Setup → Access → 1-cycle IDLE transfers (`3 pclk = 60 ns` per transaction). |
| **Monitor** | [`tb/monitor.sv`](tb/monitor.sv) | Passively captures completed APB read/write transactions and forwards packets to `scoreboard`. |
| **Scoreboard** | [`tb/scoreboard.sv`](tb/scoreboard.sv) | Performs protocol/data checking and samples all **6 functional covergroups** (`66` bins). |
| **Base Test** | [`testcase/base_test.sv`](testcase/base_test.sv) | Provides reusable verification utilities, timing checkers, CDC margins, and pass/fail reporting. |

---

## 5. Key RTL Observations & Debugging Highlights

During bring-up and regression debugging, several genuine hardware/RTL behaviors were uncovered and systematically verified:

### 1. Sticky `s_ovf` / `s_udf` Pulse at Slow Prescalers (`div4` / `div8`)
- **Symptom:** In `div4` and `div8` tests, disabling only `TCR.timer_en` (`0`) and immediately issuing a W1C write to `TSR` failed to clear `TSR` and `interrupt`.
- **Root Cause (Waveform Analysis):** Inside `timer_counter`, the overflow/underflow pulse (`s_ovf`/`s_udf`) is generated in the divided `clk_out` domain (`20 ns` for `div4`, `40 ns` for `div8`). Disabling `timer_en` stops `clk_out` while `s_ovf`/`s_udf` is still held high, causing `timer_register` to immediately re-latch `ovf`/`udf` right after the APB W1C pulse.
- **Resolution:** Implemented `stop_timer()` in [`testcase/base_test.sv`](testcase/base_test.sv) to write `TCR = 8'h00` (resetting `clk_div` to `div1` while disabling `timer_en`) and wait 1 `pclk`, allowing `s_ovf`/`s_udf` to drop cleanly before clearing `TSR` via W1C. See [Waveform 2](#waveform-2--div4-underflow-sticky-s_udf--stop_timer-w1c-recovery).

### 2. Down-Count No-Load Initial Wrap (`0x00 → 0xFF`)
- **Observation:** When starting from reset (`counter = 8'h00`) in down-count mode without preloading `TDR` (`load = 0`), the RTL does not assert `TSR.udf` on the very first `0x00 → 0xFF` transition; underflow is asserted after counting down a full cycle.
- **Resolution:** Modeled this exact RTL specification in the down-count `noload` tests (`comb_div*_down_noload_test.sv`) and verified elapsed cycle accuracy across all four prescalers.

### 3. Dual-Clock Domain Crossing (CDC) Timing Tolerance
- **Observation:** Because `pclk` (`20 ns`) and `ker_clk` (`5 ns`) are independent and APB writes take 3 `pclk` cycles (`60 ns`), interrupt arrival timestamps naturally include synchronization latency.
- **Resolution:** Built `check_wrap_timing()` in [`testcase/base_test.sv`](testcase/base_test.sv) with explicit CDC tolerance bounds scaled to the active prescaler period.

### 4. Encrypted RTL Submodules & Coverage Signoff Strategy
- **Observation:** `timer_register.vp`, `timer_clock_divisor.vp`, and `timer_counter.vp` are IEEE 1735 encrypted, making RTL Code Coverage unavailable for those modules.
- **Resolution:** Enforced **100.00% Functional Coverage (`66/66` bins)** across all register accesses, operating mode cross-products (`div × dir × load`), `TDR` boundary values, interrupt masks, and W1C combinations.

---

## 6. Verification Results

### 6.1 Regression Summary

Executed via `./regress.pl` using [`sim/regress.cfg`](sim/regress.cfg) — full log in [`sim/regress.rpt`](sim/regress.rpt):

```text
###########################################################
####               ICTC Regression Report              ####
###########################################################
Total testcase run: 60
Passed            : 60
Failed            : 0
Unknown           : 0
Used time         : 4m 25s
```

### 6.2 Functional Coverage Closure

Merged from all 60 `.ucdb` runs (`vcover merge IP_MERGE.ucdb *.ucdb`) — full text breakdown in [`sim/cov_report.txt`](sim/cov_report.txt):

| Covergroup | Coverpoints / Crosses | Bins Hit | Coverage | Status |
| :--- | :--- | :---: | :---: | :---: |
| `apb_cg` | 3 (`cp_apb_addr`, `cp_apb_rw`, `cx_addr_rw`) | 17 / 17 | **100.00%** | Covered |
| `tcr_cg` | 4 (`cp_clk_div`, `cp_count_dir`, `cp_load`, `cp_timer_en`) | 10 / 10 | **100.00%** | Covered |
| `tdr_cg` | 1 (`cp_tdr_val`) | 7 / 7 | **100.00%** | Covered |
| `tie_cg` | 1 (`cp_tie_mask`) | 4 / 4 | **100.00%** | Covered |
| `tsr_w1c_cg` | 1 (`cp_tsr_w1c`) | 4 / 4 | **100.00%** | Covered |
| `comb_run_cg` | 4 (`cp_run_div`, `cp_run_dir`, `cp_run_load_mode`, `cx_div_dir_ld`) | 24 / 24 | **100.00%** | Covered |
| **Total** | **14** | **66 / 66** | **100.00%** | **Signed Off** |

![Functional Coverage 100%](docs/coverage.png)

### 6.3 Waveform Verification

#### Waveform 1 — `div2` Up-Count Preload, Overflow Interrupt & W1C Clear
*Testcase: `comb_div2_up_load_rand_test` (`TDR = 8'hDC = 220`, expected `36 × 10 ns = 360 ns`). Shows APB configuration, `interrupt` assertion at `~3690 ns`, `TSR` read (`8'h01`), and W1C clear.*

![Waveform 1 - div2 Overflow and W1C](docs/waveform1_div2_ovf_w1c.png)

#### Waveform 2 — `div4` Underflow, Sticky `s_udf` & `stop_timer()` W1C Recovery
*Testcase: `comb_div4_down_load_rand_test` (`u_dut` internal signals). Shows `s_udf`/`udf`/`interrupt` asserting at `~4950 ns`, `stop_timer()` writing `TCR = 8'h00` to switch `clkdiv: 2 → 0` and release `s_udf`, followed by `TSR` read (`8'h02`) and W1C (`8'h02`) cleanly clearing `udf` and `interrupt`.*

![Waveform 2 - div4 Sticky s_udf and stop_timer Recovery](docs/waveform2_div4_stop_timer.png)

---

## 7. Repository Structure

```text
APB-Timer-8bit-Verification/
├── rtl/                        # DUT RTL (timer_top.v, timer_interrupt.v, encrypted .vp submodules)
├── tb/                         # Layered SystemVerilog testbench
│   ├── dut_interface.sv        # APB & dual-clock virtual interface
│   ├── timer_pkg.sv            # Package importing TB components
│   ├── stimulus.sv             # Transaction generator
│   ├── driver.sv               # APB Master BFM
│   ├── monitor.sv              # APB Passive Monitor
│   ├── scoreboard.sv           # Self-checker + 6 Functional Covergroups
│   ├── environment.sv          # TB container & mailbox wiring
│   └── testbench.sv            # Top simulation module
├── testcase/                   # base_test.sv + 32 directed/random testcases
├── sim/                        # QuestaSim Makefile, filelists, regression & coverage reports
│   ├── Makefile
│   ├── compile.f / rtl.f / tb.f
│   ├── regress.pl              # Automated regression runner
│   ├── regress.cfg             # 32 testcases / 60 runs configuration
│   ├── regress.rpt             # 60/60 Passed regression report
│   └── cov_report.txt          # 100% functional coverage report
├── docs/                       # Verification Plan, coverage & waveform captures
│   ├── VERIFICATION_PLAN.md
│   ├── coverage.png
│   ├── waveform1_div2_ovf_w1c.png
│   └── waveform2_div4_stop_timer.png
└── README.md
```

---

## 8. How to Run

### Prerequisites
- **QuestaSim** (`vlog`, `vsim`, `vcover`) available in `PATH`
- **Perl 5** (for `regress.pl`) and **GNU Make**

### Commands
```bash
cd sim

# 1. Clean previous build artifacts
make clean

# 2. Run a single testcase (e.g., timer_random_stress_test)
make all TESTNAME=timer_random_stress_test

# 3. Run full 60-test regression suite
./regress.pl
cat regress.rpt

# 4. Merge coverage databases and generate functional coverage report
rm -f IP_MERGE.ucdb
make cov_merge
vcover report -details -cvg IP_MERGE.ucdb > cov_report.txt

# 5. Open Coverage GUI (optional)
make cov_gui TESTNAME=IP_MERGE
```

---

<a id="author"></a>
<h2><strong>👨‍💻 Author</strong></h2>
<table>
  <tr>
    <td colspan="3" align="center">
      <br>
      <h2>⚡ Hoàng Ngọc Gia Bão</h2>
      <p><b>Integrated Circuit Design · FPT University</b></p>
      <br>
      <p><b>📬 Connect with me</b></p>
    </td>
  </tr>
  <tr>
    <td align="center" width="300">
      <br>
      <a href="mailto:baohoang037@gmail.com"><img src="https://img.shields.io/badge/EMAIL-1B365D?style=for-the-badge" alt="Email Gia Bão"></a>
      <p><a href="mailto:baohoang037@gmail.com">baohoang037@gmail.com</a></p>
    </td>
    <td align="center" width="300">
      <br>
      <a href="https://www.linkedin.com/in/hoang-ngoc-gia-bao-883124235/"><img src="https://img.shields.io/badge/LINKEDIN-0A66C2?style=for-the-badge" alt="Gia Bão on LinkedIn"></a>
      <p><a href="https://www.linkedin.com/in/hoang-ngoc-gia-bao-883124235/">View professional profile ↗</a></p>
    </td>
    <td align="center" width="300">
      <br>
      <a href="https://github.com/baohoang037"><img src="https://img.shields.io/badge/GITHUB-1B365D?style=for-the-badge&logo=github&logoColor=white" alt="Gia Bão on GitHub"></a>
      <p><a href="https://github.com/baohoang037">@baohoang037 ↗</a></p>
    </td>
  </tr>
</table>