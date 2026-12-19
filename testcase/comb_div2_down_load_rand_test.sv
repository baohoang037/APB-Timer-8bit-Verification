class comb_div2_down_load_rand_test extends base_test;

  function new();
    super.new("comb_div2_down_load_rand_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div     = 2'b01;
    int       period_ns = get_clk_in_period_ns(c_div);
    bit [7:0] tdr_val, old_tdr;
    int       exp_cyc, i;
    bit       timed_out;
    time      elapsed_ns;

    old_tdr = 8'h00;
    write_reg(ADDR_TIE, 8'h02);

    for (i = 0; i < 2; i++) begin
      tdr_val = rand_new_byte(old_tdr, 1'b1);
      old_tdr = tdr_val;
      exp_cyc = tdr_val + 1;

      $display("%0t: [%s] Iter %0d: Div2 + Count Down + Load TDR=8'h%02h (exp_cyc=%0d)",
               $time, test_name, i, tdr_val, exp_cyc);

      load_tdr(tdr_val, c_div, 1'b1);
      write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b1, 1'b1));

      wait_for_interrupt(exp_cyc * period_ns + 1500, timed_out, elapsed_ns);
      if (!timed_out) begin
        check_wrap_timing(elapsed_ns, exp_cyc, c_div, $sformatf("Div2 Down Load #%0d", i));
      end

      write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b1, 1'b0));
      check_reg(ADDR_TSR, 8'h02, $sformatf("Div2 Down Load #%0d TSR", i));
      check_interrupt(1'b1, $sformatf("Div2 Down Load #%0d interrupt", i));
      write_reg(ADDR_TSR, 8'h02);
      check_interrupt(1'b0, $sformatf("Div2 Down Load #%0d interrupt clear", i));
    end

    cleanup_timer();
  endtask

endclass