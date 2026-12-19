class ctrl_pause_resume_reload_test extends base_test;

  function new();
    super.new("ctrl_pause_resume_reload_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit       c_dir;
    bit [7:0] tdr_1, tdr_2, exp_tsr;
    int       total_cyc_1, total_cyc_2, period_ns, run1_cyc, idle_cyc;
    time      t_start, run1_ns, run2_ns, reload_ns;
    bit       timed_out;

    c_div     = $urandom_range(0, 3);
    c_dir     = $urandom_range(0, 1);
    tdr_1     = c_dir ? $urandom_range(95, 175) : $urandom_range(80, 160);
    total_cyc_1 = c_dir ? (tdr_1 + 1) : (256 - tdr_1);
    exp_tsr   = c_dir ? 8'h02 : 8'h01;
    period_ns = get_clk_in_period_ns(c_div);
    run1_cyc  = $urandom_range(25, 50);
    idle_cyc  = $urandom_range(60, 120);

    $display("%0t: [%s] Part 1: Pause & Resume (div=%2b dir=%0b tdr_1=8'h%02h total_cyc=%0d)",
             $time, test_name, c_div, c_dir, tdr_1, total_cyc_1);

    write_reg(ADDR_TIE, exp_tsr);
    load_tdr(tdr_1, c_div, c_dir);

    // Start run segment 1
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));
    t_start = $time;
    #(run1_cyc * period_ns * 1ns);

    // Pause timer (timer_en=0)
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b0));
    run1_ns = ($time - t_start) / 1ns;
    $display("%0t: [%s] Paused after %0t ns, holding idle for %0d clk_in cycles",
             $time, test_name, run1_ns, idle_cyc);

    check_reg(ADDR_TSR, 8'h00, "TSR at pause");
    check_interrupt(1'b0, "Interrupt at pause");

    // Hold paused and verify timer does not wrap while stopped
    #(idle_cyc * period_ns * 1ns);
    check_reg(ADDR_TSR, 8'h00, "TSR after idle hold");
    check_interrupt(1'b0, "Interrupt after idle hold");

    // Resume timer (timer_en=1) until wrap
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));
    wait_for_interrupt(total_cyc_1 * period_ns + 1000, timed_out, run2_ns);
    if (!timed_out) begin
      check_wrap_timing(run1_ns + run2_ns, total_cyc_1, c_div, "Pause+Resume total active");
    end

    // Stop and clear before Part 2
    stop_timer();
    check_reg(ADDR_TSR, exp_tsr, "Part 1 TSR");
    write_reg(ADDR_TSR, exp_tsr);

    // --- Part 2: Reload new randomized TDR while stopped (timer_en=0) ---
    do begin
      tdr_2 = c_dir ? $urandom_range(25, 120) : $urandom_range(135, 230);
    end while (tdr_2 == tdr_1);
    total_cyc_2 = c_dir ? (tdr_2 + 1) : (256 - tdr_2);

    $display("%0t: [%s] Part 2: Reload new TDR=8'h%02h (exp_cyc=%0d) while timer_en=0",
             $time, test_name, tdr_2, total_cyc_2);

    load_tdr(tdr_2, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));
    wait_for_interrupt(total_cyc_2 * period_ns + 1000, timed_out, reload_ns);
    if (!timed_out) begin
      check_wrap_timing(reload_ns, total_cyc_2, c_div, "Part 2 Reload");
    end
    check_reg(ADDR_TSR, exp_tsr, "Part 2 TSR");

    cleanup_timer();
  endtask

endclass