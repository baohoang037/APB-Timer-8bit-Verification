class ctrl_multi_wrap_test extends base_test;

  function new();
    super.new("ctrl_multi_wrap_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit       c_dir;
    bit [7:0] tdr_val, exp_tsr;
    int       exp_cyc_1, period_ns, round;
    time      t_prev_int, t_curr_int, elapsed_ns, delta_ns;
    bit       timed_out;

    c_div     = $urandom_range(0, 1);
    c_dir     = $urandom_range(0, 1);
    tdr_val   = c_dir ? $urandom_range(25, 105) : $urandom_range(150, 230);
    exp_cyc_1 = c_dir ? (tdr_val + 1) : (256 - tdr_val);
    exp_tsr   = c_dir ? 8'h02 : 8'h01;
    period_ns = get_clk_in_period_ns(c_div);

    $display("%0t: [%s] Start 3-round continuous wrap test (div=%2b dir=%0b tdr=8'h%02h)",
             $time, test_name, c_div, c_dir, tdr_val);

    write_reg(ADDR_TIE, exp_tsr);
    load_tdr(tdr_val, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

    // Round 1 (partial cycle from TDR)
    wait_for_interrupt(exp_cyc_1 * period_ns + 1000, timed_out, elapsed_ns);
    t_prev_int = $time;
    if (!timed_out) begin
      check_wrap_timing(elapsed_ns, exp_cyc_1, c_div, "Round 1");
    end
    check_reg(ADDR_TSR, exp_tsr, "Round 1 TSR");
    write_reg(ADDR_TSR, exp_tsr); // W1C clear while timer keeps running
    check_interrupt(1'b0, "Round 1 interrupt cleared");

    // Rounds 2 & 3 (full 256-cycle continuous wrap)
    for (round = 2; round <= 3; round++) begin
      wait_for_interrupt(256 * period_ns + 1000, timed_out, elapsed_ns);
      t_curr_int = $time;
      delta_ns   = (t_curr_int - t_prev_int) / 1ns;
      t_prev_int = t_curr_int;

      if (!timed_out) begin
        check_wrap_timing(delta_ns, 256, c_div, $sformatf("Round %0d", round));
      end
      check_reg(ADDR_TSR, exp_tsr, $sformatf("Round %0d TSR", round));
      write_reg(ADDR_TSR, exp_tsr);
      check_interrupt(1'b0, $sformatf("Round %0d interrupt cleared", round));
    end

    cleanup_timer();
  endtask

endclass