`timescale 1ns/1ps
package test_pkg;

  import timer_pkg::*;
  // Base test
  `include "base_test.sv"

  // Section 1.0: Register & Reserved Region Test (4 files)
  `include "reg_default_value_test.sv"
  `include "reg_rw_access_test.sv"
  `include "reg_reserved_region_test.sv"
  `include "reg_reset_on_the_fly_test.sv"

  // Section 2.0: 16 Combination Testcases (16 files)
  `include "comb_div1_up_noload_test.sv"
  `include "comb_div1_up_load_rand_test.sv"
  `include "comb_div1_down_noload_test.sv"
  `include "comb_div1_down_load_rand_test.sv"
  `include "comb_div2_up_noload_test.sv"
  `include "comb_div2_up_load_rand_test.sv"
  `include "comb_div2_down_noload_test.sv"
  `include "comb_div2_down_load_rand_test.sv"
  `include "comb_div4_up_noload_test.sv"
  `include "comb_div4_up_load_rand_test.sv"
  `include "comb_div4_down_noload_test.sv"
  `include "comb_div4_down_load_rand_test.sv"
  `include "comb_div8_up_noload_test.sv"
  `include "comb_div8_up_load_rand_test.sv"
  `include "comb_div8_down_noload_test.sv"
  `include "comb_div8_down_load_rand_test.sv"

  // Section 3.0: Dynamic Control & Counter Behavior Test (4 files)
  `include "ctrl_clk_div_switch_test.sv"
  `include "ctrl_pause_resume_reload_test.sv"
  `include "ctrl_switch_dir_test.sv"
  `include "ctrl_multi_wrap_test.sv"

  // Section 4.0: Polling & Interrupt Test (5 files)
  `include "int_overflow_w1c_test.sv"
  `include "int_underflow_w1c_test.sv"
  `include "polling_mode_test.sv"
  `include "int_mask_late_en_test.sv"
  `include "int_dual_flags_test.sv"

  // Section 5.0: Randomized Corner Cases & Coverage Closure (3 files)
  `include "corner_tdr_boundary_test.sv"
  `include "corner_apb_b2b_w1c_test.sv"
  `include "timer_random_stress_test.sv"
endpackage
