class reg_reset_on_the_fly_test extends base_test;

  function new();
    super.new("reg_reset_on_the_fly_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit       c_dir;
    bit [7:0] tdr_val, tie_val, tsr_val;
    int       wait_pclk, period_ns, exp_cyc;
    bit       timed_out;
    time      elapsed_ns;

    // --- Phase 1: Reset while timer is actively counting ---
    c_div     = $urandom_range(0, 3);
    c_dir     = $urandom_range(0, 1);
    tdr_val   = $urandom_range(32, 200);
    tie_val   = $urandom_range(1, 3);
    wait_pclk = $urandom_range(5, 15);

    $display("%0t: [%s] Phase 1: Reset while counting (div=%2b dir=%0b tdr=8'h%02h tie=8'h%02h)",
             $time, test_name, c_div, c_dir, tdr_val, tie_val);

    write_reg(ADDR_TIE, tie_val);
    load_tdr(tdr_val, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

    repeat (wait_pclk) @(posedge dut.pclk);
    trigger_reset(100);

    check_reg(ADDR_TCR, 8'h00, "Phase 1 Post-reset TCR");
    check_reg(ADDR_TSR, 8'h00, "Phase 1 Post-reset TSR");
    check_reg(ADDR_TDR, 8'h00, "Phase 1 Post-reset TDR");
    check_reg(ADDR_TIE, 8'h00, "Phase 1 Post-reset TIE");
    check_interrupt(1'b0, "Phase 1 Post-reset interrupt");

    // --- Phase 2: Reset while TSR flag & interrupt are asserted ---
    c_div   = rand_new_clk_div(c_div);
    c_dir   = $urandom_range(0, 1);
    tdr_val = c_dir ? $urandom_range(10, 30) : $urandom_range(225, 245);
    exp_cyc = c_dir ? (tdr_val + 1) : (256 - tdr_val);
    period_ns = get_clk_in_period_ns(c_div);

    $display("%0t: [%s] Phase 2: Reset while interrupt active (div=%2b dir=%0b tdr=8'h%02h)",
             $time, test_name, c_div, c_dir, tdr_val);

    write_reg(ADDR_TIE, 8'h03);
    load_tdr(tdr_val, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

    wait_for_interrupt(exp_cyc * period_ns + 500, timed_out, elapsed_ns);
    read_reg(ADDR_TSR, tsr_val);
    if (tsr_val == 8'h00) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] Expected non-zero TSR before reset (test_err=%0d)", $time, test_name, err_cnt);
    end

    trigger_reset(100);

    check_reg(ADDR_TCR, 8'h00, "Phase 2 Post-reset TCR");
    check_reg(ADDR_TSR, 8'h00, "Phase 2 Post-reset TSR");
    check_reg(ADDR_TDR, 8'h00, "Phase 2 Post-reset TDR");
    check_reg(ADDR_TIE, 8'h00, "Phase 2 Post-reset TIE");
    check_interrupt(1'b0, "Phase 2 Post-reset interrupt");

    // Verify counter remains stopped after reset
    repeat (40) @(posedge dut.pclk);
    check_reg(ADDR_TSR, 8'h00, "Post-reset TSR stays 0");
    check_interrupt(1'b0, "Post-reset interrupt stays 0");
  endtask

endclass