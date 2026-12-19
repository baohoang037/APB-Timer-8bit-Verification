# 8-Bit APB Timer IP — Verification Plan & Functional Coverage Signoff

**Project:** 8-Bit APB Timer IP Verification  
**Author:** Hoàng Ngọc Gia Bão (`@baohoang037`)  
**Milestone:** v2.0 Final Signoff  
**Simulator:** QuestaSim (10.6d_1 / 2021.2_1)  
**Regression Status:** `60 / 60 Passed` (`0 Failed`, `0 Unknown`) — [View Full Regression Report](../sim/regress.rpt)  
**Functional Coverage:** `100.00%` (`66 / 66 bins`, `6 Covergroups`) — [View Detailed Coverage Report](../sim/cov_report.txt)

---

## 1. Verification Progress Dashboard

| Section | Description | Unique Tests | Regression Runs | Passed | Failed | NY | Pass Rate |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **1.0** | Register & Reserved Region Test | 4 | 7 | 4 | 0 | 0 | **100.0%** |
| **2.0** | Combination Test: Clock Divisor × Up/Down × TDR Load | 16 | 24 | 16 | 0 | 0 | **100.0%** |
| **3.0** | Dynamic Control & Counter Behavior Test | 4 | 8 | 4 | 0 | 0 | **100.0%** |
| **4.0** | Polling & Interrupt Test | 5 | 10 | 5 | 0 | 0 | **100.0%** |
| **5.0** | Randomized Corner Cases & Coverage Closure | 3 | 11 | 3 | 0 | 0 | **100.0%** |
| **Total** | **All Verification Features** | **32** | **60** | **32** | **0** | **0** | **100.0%** |

---

## 2. Detailed Verification Plan (32 Testcases / 60 Runs)

### 1.0 Register & Reserved Region Test

| ID | Feature / Check | Testcase | Method | Runs | Status | Verification Notes |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 1.1 | Reset default values | [`reg_default_value_test.sv`](../testcase/reg_default_value_test.sv) | Directed | 1 | Passed | All 4 registers (`TCR`, `TSR`, `TDR`, `TIE`) read `8'h00` after reset; `interrupt = 0`. |
| 1.2 | Register R/W & bit-masking | [`reg_rw_access_test.sv`](../testcase/reg_rw_access_test.sv) | Directed + Random | 2 | Passed | Verified masks (`TCR[4:0]` with `timer_en=0`, `TIE[1:0]`, `TDR[7:0]`, `TSR` W1C). |
| 1.3 | Reserved address space | [`reg_reserved_region_test.sv`](../testcase/reg_reserved_region_test.sv) | Random | 2 | Passed | R/W to `0x04–0xFF` returns `8'h00` without corrupting valid registers. |
| 1.4 | On-the-fly reset recovery | [`reg_reset_on_the_fly_test.sv`](../testcase/reg_reset_on_the_fly_test.sv) | Random | 2 | Passed | Mid-run `presetn` clears registers, internal counter, and active `interrupt`. |

### 2.0 Combination Test: Clock Divisor × Up/Down × TDR Load

| ID | Feature / Check | Testcase | Method | Runs | Status | Verification Notes |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 2.1 | `div1`, Up, No-Load | [`comb_div1_up_noload_test.sv`](../testcase/comb_div1_up_noload_test.sv) | Directed | 1 | Passed | Full 256-cycle overflow wrap timing verified within CDC margin. |
| 2.2 | `div1`, Up, Load Random | [`comb_div1_up_load_rand_test.sv`](../testcase/comb_div1_up_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload; overflow triggers after `(256 - TDR)` cycles. |
| 2.3 | `div1`, Down, No-Load | [`comb_div1_down_noload_test.sv`](../testcase/comb_div1_down_noload_test.sv) | Directed | 1 | Passed | Verified down-count no-load wrap behavior (RTL skips initial `0->255` underflow). |
| 2.4 | `div1`, Down, Load Random | [`comb_div1_down_load_rand_test.sv`](../testcase/comb_div1_down_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload; underflow triggers after `(TDR + 1)` cycles. |
| 2.5 | `div2`, Up, No-Load | [`comb_div2_up_noload_test.sv`](../testcase/comb_div2_up_noload_test.sv) | Directed | 1 | Passed | Full 256-cycle wrap at `ker_clk / 2` (`10 ns` period). |
| 2.6 | `div2`, Up, Load Random | [`comb_div2_up_load_rand_test.sv`](../testcase/comb_div2_up_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload at `div2`; W1C clears `TSR[0]` and `interrupt`. |
| 2.7 | `div2`, Down, No-Load | [`comb_div2_down_noload_test.sv`](../testcase/comb_div2_down_noload_test.sv) | Directed | 1 | Passed | Down-count no-load wrap timing verified at `div2`. |
| 2.8 | `div2`, Down, Load Random | [`comb_div2_down_load_rand_test.sv`](../testcase/comb_div2_down_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload; underflow & W1C verified at `div2`. |
| 2.9 | `div4`, Up, No-Load | [`comb_div4_up_noload_test.sv`](../testcase/comb_div4_up_noload_test.sv) | Directed | 1 | Passed | Full wrap at `ker_clk / 4` (`20 ns`); uses `stop_timer()` before W1C. |
| 2.10 | `div4`, Up, Load Random | [`comb_div4_up_load_rand_test.sv`](../testcase/comb_div4_up_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload at `div4`; clean `s_ovf` release via `stop_timer()`. |
| 2.11 | `div4`, Down, No-Load | [`comb_div4_down_noload_test.sv`](../testcase/comb_div4_down_noload_test.sv) | Directed | 1 | Passed | Down-count no-load wrap timing verified at `div4`. |
| 2.12 | `div4`, Down, Load Random | [`comb_div4_down_load_rand_test.sv`](../testcase/comb_div4_down_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload at `div4`; clean `s_udf` release via `stop_timer()`. |
| 2.13 | `div8`, Up, No-Load | [`comb_div8_up_noload_test.sv`](../testcase/comb_div8_up_noload_test.sv) | Directed | 1 | Passed | Full wrap at `ker_clk / 8` (`40 ns`); uses `stop_timer()` before W1C. |
| 2.14 | `div8`, Up, Load Random | [`comb_div8_up_load_rand_test.sv`](../testcase/comb_div8_up_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload at `div8`; timing & W1C verified. |
| 2.15 | `div8`, Down, No-Load | [`comb_div8_down_noload_test.sv`](../testcase/comb_div8_down_noload_test.sv) | Directed | 1 | Passed | Down-count no-load wrap timing verified at `div8`. |
| 2.16 | `div8`, Down, Load Random | [`comb_div8_down_load_rand_test.sv`](../testcase/comb_div8_down_load_rand_test.sv) | Random | 2 | Passed | Random `TDR` preload at `div8`; timing & W1C verified. |

### 3.0 Dynamic Control & Counter Behavior Test

| ID | Feature / Check | Testcase | Method | Runs | Status | Verification Notes |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 3.1 | Dynamic clock divisor switch | [`ctrl_clk_div_switch_test.sv`](../testcase/ctrl_clk_div_switch_test.sv) | Random | 2 | Passed | Switching `TCR[4:3]` dynamically updates effective counting period. |
| 3.2 | Pause, resume & reload | [`ctrl_pause_resume_reload_test.sv`](../testcase/ctrl_pause_resume_reload_test.sv) | Random | 2 | Passed | Disabling `timer_en` freezes count; resuming continues; reload updates start value. |
| 3.3 | Mid-run direction switch | [`ctrl_switch_dir_test.sv`](../testcase/ctrl_switch_dir_test.sv) | Random | 2 | Passed | Reversing `count_down` mid-count without reload triggers opposite `TSR` flag. |
| 3.4 | Multi-wrap continuous run | [`ctrl_multi_wrap_test.sv`](../testcase/ctrl_multi_wrap_test.sv) | Random | 2 | Passed | 3 consecutive wraps with on-the-fly W1C (`div1`/`div2` due to `div4`/`div8` sticky pulse). |

### 4.0 Polling & Interrupt Test

| ID | Feature / Check | Testcase | Method | Runs | Status | Verification Notes |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 4.1 | Overflow interrupt & W1C | [`int_overflow_w1c_test.sv`](../testcase/int_overflow_w1c_test.sv) | Random | 2 | Passed | Overflow sets `TSR[0]=1` & `interrupt=1`; W1C `8'h01` clears both. |
| 4.2 | Underflow interrupt & W1C | [`int_underflow_w1c_test.sv`](../testcase/int_underflow_w1c_test.sv) | Random | 2 | Passed | Underflow sets `TSR[1]=1` & `interrupt=1`; W1C `8'h02` clears both. |
| 4.3 | Interrupt masking & late enable | [`int_mask_late_en_test.sv`](../testcase/int_mask_late_en_test.sv) | Random | 2 | Passed | `TIE=0` masks `interrupt` while `TSR` latches; late `TIE=1` immediately raises `interrupt`. |
| 4.4 | Dual flags independent W1C | [`int_dual_flags_test.sv`](../testcase/int_dual_flags_test.sv) | Random | 2 | Passed | Both `TSR[1:0]` active; writing `8'h01` or `8'h02` clears only the targeted bit. |
| 4.5 | Polling mode (`TIE = 0`) | [`polling_mode_test.sv`](../testcase/polling_mode_test.sv) | Random | 2 | Passed | Software polling detects `TSR` assertion while `interrupt` stays `0`. |

### 5.0 Randomized Corner Cases & Coverage Closure

| ID | Feature / Check | Testcase | Method | Runs | Status | Verification Notes |
| :---: | :--- | :--- | :---: | :---: | :---: | :--- |
| 5.1 | `TDR` boundary values | [`corner_tdr_boundary_test.sv`](../testcase/corner_tdr_boundary_test.sv) | Directed | 3 | Passed | Explicitly verifies `TDR` corners: `8'h00`, `8'h01`, `8'hFE`, `8'hFF`. |
| 5.2 | Back-to-back APB & W1C | [`corner_apb_b2b_w1c_test.sv`](../testcase/corner_apb_b2b_w1c_test.sv) | Directed | 3 | Passed | Rapid APB transactions and W1C near wrap boundary; no X/Z propagation. |
| 5.3 | Constrained-random stress | [`timer_random_stress_test.sv`](../testcase/timer_random_stress_test.sv) | Random | 5 | Passed | 24-iteration stress randomizing `div`, `dir`, `load`, `TDR`, `TIE`, `pause`, reserved access. |

---

## 3. Functional Coverage Plan & Signoff

All covergroups are implemented inside [`tb/scoreboard.sv`](../tb/scoreboard.sv) (`/timer_pkg/scoreboard`) and merged across all 60 regression `.ucdb` databases into `IP_MERGE.ucdb`.

| Covergroup | Coverpoint / Cross | Target Signal | Bins Description | Bins Hit | Goal | Actual | Status |
| :--- | :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| **`apb_cg`** | `cp_apb_addr` | `paddr[7:0]` | `TCR (0x00)`, `TSR (0x01)`, `TDR (0x02)`, `TIE (0x03)`, `Reserved (0x04–0xFF)` | 5 / 5 | 100% | **100.00%** | Covered |
| | `cp_apb_rw` | `pwrite` | `rd (0)`, `wr (1)` | 2 / 2 | 100% | **100.00%** | Covered |
| | `cx_addr_rw` | `cp_apb_addr × cp_apb_rw` | All 5 address regions × Read/Write | 10 / 10 | 100% | **100.00%** | Covered |
| **`tcr_cg`** | `cp_clk_div` | `TCR[4:3]` | `div1 (00)`, `div2 (01)`, `div4 (10)`, `div8 (11)` | 4 / 4 | 100% | **100.00%** | Covered |
| | `cp_count_dir` | `TCR[1]` | `cnt_up (0)`, `cnt_down (1)` | 2 / 2 | 100% | **100.00%** | Covered |
| | `cp_load` | `TCR[2]` | `normal (0)`, `load (1)` | 2 / 2 | 100% | **100.00%** | Covered |
| | `cp_timer_en` | `TCR[0]` | `dis (0)`, `en (1)` | 2 / 2 | 100% | **100.00%** | Covered |
| **`tdr_cg`** | `cp_tdr_val` | `TDR[7:0]` | `zero (0x00)`, `min_val (0x01)`, `low`, `mid`, `high`, `near_max (0xFE)`, `max_val (0xFF)` | 7 / 7 | 100% | **100.00%** | Covered |
| **`tie_cg`** | `cp_tie_mask` | `TIE[1:0]` | `none (00)`, `ovf_only (01)`, `udf_only (10)`, `both (11)` | 4 / 4 | 100% | **100.00%** | Covered |
| **`tsr_w1c_cg`** | `cp_tsr_w1c` | `TSR[1:0]` | `no_clr (00)`, `clr_ovf (01)`, `clr_udf (10)`, `clr_both (11)` | 4 / 4 | 100% | **100.00%** | Covered |
| **`comb_run_cg`** | `cp_run_div` | `TCR[4:3]` (active) | `div1`, `div2`, `div4`, `div8` | 4 / 4 | 100% | **100.00%** | Covered |
| | `cp_run_dir` | `TCR[1]` (active) | `cnt_up`, `cnt_down` | 2 / 2 | 100% | **100.00%** | Covered |
| | `cp_run_load_mode` | `TCR[2]` (active) | `no_load`, `load_tdr` | 2 / 2 | 100% | **100.00%** | Covered |
| | `cx_div_dir_ld` | `div × dir × load_mode` | All 16 operating mode combinations | 16 / 16 | 100% | **100.00%** | Covered |
| **Total** | **14 Coverpoints/Crosses** | — | **All Functional Bins** | **66 / 66** | **100%** | **100.00%** | **Signed Off** |

---

## 4. Signoff Notes & Exclusions

1. **Code Coverage Exclusion (Encrypted RTL):** Three DUT submodules (`timer_register.vp`, `timer_clock_divisor.vp`, `timer_counter.vp`) are IEEE 1735 encrypted. Therefore, RTL Code Coverage (line/branch/toggle) is marked `N/A`, and verification signoff is governed by **100.00% Functional Coverage (`66/66` bins)** combined with **60/60 passing regression runs** and scoreboard self-checking.
2. **CDC & Prescaler Timing Margin:** `pclk` (`50 MHz`, `20 ns`) and `ker_clk` (`200 MHz`, `5 ns`) operate asynchronously with APB transfers spaced by 1 IDLE `pclk` (`60 ns/transfer`). Wrap timing assertions incorporate deterministic CDC tolerance margins.
3. **Prescaler Sticky Pulse (`div4`/`div8`):** At `div4`/`div8`, clearing only `timer_en` can leave internal `s_ovf`/`s_udf` asserted across slow `clk_out` cycles. `stop_timer()` writes `TCR = 8'h00` and waits 1 `pclk` before issuing W1C to `TSR`.