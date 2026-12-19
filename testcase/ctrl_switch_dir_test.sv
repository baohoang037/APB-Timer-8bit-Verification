class ctrl_switch_dir_test extends base_test;

  function new();
    super.new("ctrl_switch_dir_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit       dir_1, dir_2;
    bit [7:0] tdr_val, exp_tsr_2;
    int       step_cyc, period_ns, actual_step_cyc, held_cnt, exp_cyc_2;
    time      t_start, run1_ns, run2_ns;
    bit       timed_out;

    c_div     = $urandom_range(0, 3);
    dir_1     = $urandom_range(0, 1);
    dir_2     = ~dir_1;
    period_ns = get_clk_in_period_ns(c_div);
    step_cyc  = $urandom_range(30, 60);

    // Choose TDR safely away from wrap in Phase 1
    if (dir_1 == 1'b0)
      tdr_val = $urandom_range(40, 100);   // Up then Down
    else
      tdr_val = $urandom_range(155, 215);  // Down then Up

    $display("%0t: [%s] Phase 1: div=%2b dir_1=%0b tdr=8'h%02h step_cyc=%0d",
             $time, test_name, c_div, dir_1, tdr_val, step_cyc);

    write_reg(ADDR_TIE, 8'h03);
    load_tdr(tdr_val, c_div, dir_1);

    // Count partway in dir_1, then stop
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, dir_1, 1'b1));
    t_start = $time;
    #(step_cyc * period_ns * 1ns);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, dir_1, 1'b0));
    run1_ns = ($time - t_start) / 1ns;

    check_reg(ADDR_TSR, 8'h00, "Phase 1 no premature wrap");
    check_interrupt(1'b0, "Phase 1 interrupt=0");

    // Estimate held counter value and Phase 2 cycles to opposite wrap
    actual_step_cyc = run1_ns / period_ns;
    if (dir_1 == 1'b0) begin
      held_cnt  = tdr_val + actual_step_cyc;
      exp_cyc_2 = held_cnt + 1;          // Now counting down to 0 -> 255
      exp_tsr_2 = 8'h02;
    end
    else begin
      held_cnt  = tdr_val - actual_step_cyc;
      exp_cyc_2 = 256 - held_cnt;        // Now counting up to 255 -> 0
      exp_tsr_2 = 8'h01;
    end

    $display("%0t: [%s] Phase 2: Switch dir_2=%0b without reload (est held_cnt=%0d, exp_cyc_2=%0d)",
             $time, test_name, dir_2, held_cnt, exp_cyc_2);

    // Switch direction while timer_en=0 (Rule 2), then enable counting
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, dir_2, 1'b0));
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, dir_2, 1'b1));

    wait_for_interrupt(exp_cyc_2 * period_ns + 1500, timed_out, run2_ns);
    if (!timed_out) begin
      check_wrap_timing(run2_ns, exp_cyc_2, c_div, "Phase 2 Reversed dir");
    end

    check_reg(ADDR_TSR, exp_tsr_2, "Phase 2 opposite flag TSR");
    check_interrupt(1'b1, "Phase 2 interrupt");

    cleanup_timer();
  endtask

endclass