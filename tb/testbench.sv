`timescale 1ns/1ps

module testbench;
  import timer_pkg::*;
  import test_pkg::*;

  dut_if d_if();

  timer_top u_dut(
    .ker_clk   (d_if.ker_clk),
    .pclk      (d_if.pclk),
    .presetn   (d_if.presetn),
    .psel      (d_if.psel),
    .penable   (d_if.penable),
    .pwrite    (d_if.pwrite),
    .paddr     (d_if.paddr),
    .pwdata    (d_if.pwdata),
    .prdata    (d_if.prdata),
    .pready    (d_if.pready),
    .interrupt (d_if.interrupt)
  );
  // Initial Reset
  initial begin
    d_if.presetn = 1'b0;
    #100ns d_if.presetn = 1'b1;
  end

  // pclk: 50 MHz (period = 20 ns)
  initial begin
    d_if.pclk = 1'b0;
    forever begin
      #10ns;
      d_if.pclk = ~d_if.pclk;
    end
  end

  // ker_clk: 200 MHz (period = 5 ns)
  initial begin
    d_if.ker_clk = 1'b1;
    forever begin
      #2.5ns;
      d_if.ker_clk = ~d_if.ker_clk;
    end
  end

  // Parallel Watchdog Timeout
  initial begin
    #10ms;
    $display("%0t: [testbench] TIMEOUT! Simulation hung -> FAILED", $time);
    $finish;
  end

  base_test base;

  initial begin
    $timeformat(-9, 0, "", 0); // Display %0t in nanoseconds (10^-9 s), 0 decimals, no suffix
    // Section 1.0
    if      ($test$plusargs("reg_default_value_test"))        begin automatic reg_default_value_test t = new(); base = t; end
    else if ($test$plusargs("reg_rw_access_test"))            begin automatic reg_rw_access_test t = new(); base = t; end
    else if ($test$plusargs("reg_reserved_region_test"))      begin automatic reg_reserved_region_test t = new(); base = t; end
    else if ($test$plusargs("reg_reset_on_the_fly_test"))     begin automatic reg_reset_on_the_fly_test t = new(); base = t; end
    // Section 2.0 (16 Combinations)
    else if ($test$plusargs("comb_div1_up_noload_test"))      begin automatic comb_div1_up_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div1_up_load_rand_test"))   begin automatic comb_div1_up_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div1_down_noload_test"))    begin automatic comb_div1_down_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div1_down_load_rand_test")) begin automatic comb_div1_down_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div2_up_noload_test"))      begin automatic comb_div2_up_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div2_up_load_rand_test"))   begin automatic comb_div2_up_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div2_down_noload_test"))    begin automatic comb_div2_down_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div2_down_load_rand_test")) begin automatic comb_div2_down_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div4_up_noload_test"))      begin automatic comb_div4_up_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div4_up_load_rand_test"))   begin automatic comb_div4_up_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div4_down_noload_test"))    begin automatic comb_div4_down_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div4_down_load_rand_test")) begin automatic comb_div4_down_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div8_up_noload_test"))      begin automatic comb_div8_up_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div8_up_load_rand_test"))   begin automatic comb_div8_up_load_rand_test t = new(); base = t; end
    else if ($test$plusargs("comb_div8_down_noload_test"))    begin automatic comb_div8_down_noload_test t = new(); base = t; end
    else if ($test$plusargs("comb_div8_down_load_rand_test")) begin automatic comb_div8_down_load_rand_test t = new(); base = t; end
    // Section 3.0
    else if ($test$plusargs("ctrl_clk_div_switch_test"))      begin automatic ctrl_clk_div_switch_test t = new(); base = t; end
    else if ($test$plusargs("ctrl_pause_resume_reload_test")) begin automatic ctrl_pause_resume_reload_test t = new(); base = t; end
    else if ($test$plusargs("ctrl_switch_dir_test"))          begin automatic ctrl_switch_dir_test t = new(); base = t; end
    else if ($test$plusargs("ctrl_multi_wrap_test"))          begin automatic ctrl_multi_wrap_test t = new(); base = t; end
    // Section 4.0
    else if ($test$plusargs("int_overflow_w1c_test"))         begin automatic int_overflow_w1c_test t = new(); base = t; end
    else if ($test$plusargs("int_underflow_w1c_test"))        begin automatic int_underflow_w1c_test t = new(); base = t; end
    else if ($test$plusargs("polling_mode_test"))             begin automatic polling_mode_test t = new(); base = t; end
    else if ($test$plusargs("int_mask_late_en_test"))         begin automatic int_mask_late_en_test t = new(); base = t; end
    else if ($test$plusargs("int_dual_flags_test"))           begin automatic int_dual_flags_test t = new(); base = t; end
    // Section 5.0
    else if ($test$plusargs("corner_tdr_boundary_test"))      begin automatic corner_tdr_boundary_test t = new(); base = t; end
    else if ($test$plusargs("corner_apb_b2b_w1c_test"))       begin automatic corner_apb_b2b_w1c_test t = new(); base = t; end
    else if ($test$plusargs("timer_random_stress_test"))      begin automatic timer_random_stress_test t = new(); base = t; end
    else begin
      $display("%0t: [testbench] [ERROR] Unknown or missing +TESTNAME plusarg! FAILED", $time);
      $finish;
    end

    base.dut = d_if;
    base.run();
  end

endmodule