class ctrl_clk_div_switch_test extends base_test;

  function new();
    super.new("ctrl_clk_div_switch_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div, old_div;
    bit       c_dir;
    bit [7:0] tdr_val, old_tdr, exp_tsr;
    int       exp_cyc, period_ns, i;
    bit       timed_out;
    time      elapsed_ns;

    old_div = $urandom_range(0, 3);
    old_tdr = 8'h00;

    $display("%0t: [%s] Start dynamic clk_div switching test (new_div != old_div)", $time, test_name);

    for (i = 0; i < 4; i++) begin
      c_div   = rand_new_clk_div(old_div);
      old_div = c_div;
      c_dir   = $urandom_range(0, 1);

      do begin
        tdr_val = c_dir ? $urandom_range(20, 150) : $urandom_range(105, 235);
      end while (tdr_val == old_tdr);
      old_tdr = tdr_val;

      exp_cyc   = c_dir ? (tdr_val + 1) : (256 - tdr_val);
      exp_tsr   = c_dir ? 8'h02 : 8'h01;
      period_ns = get_clk_in_period_ns(c_div);

      $display("%0t: [%s] Switch #%0d: clk_div=%2b dir=%0b tdr=8'h%02h exp_cyc=%0d",
               $time, test_name, i, c_div, c_dir, tdr_val, exp_cyc);

      write_reg(ADDR_TIE, exp_tsr);
      load_tdr(tdr_val, c_div, c_dir);
      write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

      wait_for_interrupt(exp_cyc * period_ns + 1000, timed_out, elapsed_ns);
      if (!timed_out) begin
        check_wrap_timing(elapsed_ns, exp_cyc, c_div, $sformatf("Switch #%0d", i));
      end

      // Stop timer and clear TSR before switching to next clk_div (Rule 2)
      stop_timer();
      check_reg(ADDR_TSR, exp_tsr, $sformatf("Switch #%0d TSR", i));
      check_interrupt(1'b1, $sformatf("Switch #%0d interrupt", i));

      write_reg(ADDR_TSR, exp_tsr);
      check_reg(ADDR_TSR, 8'h00, $sformatf("Switch #%0d TSR clear", i));
      check_interrupt(1'b0, $sformatf("Switch #%0d interrupt clear", i));
    end

    cleanup_timer();
  endtask

endclass