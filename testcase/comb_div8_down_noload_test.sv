class comb_div8_down_noload_test extends base_test;

  function new();
    super.new("comb_div8_down_noload_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div     = 2'b11;
    int       period_ns = get_clk_in_period_ns(c_div);
    bit       timed_out;
    time      elapsed_ns, t_first_int;

    $display("%0t: [%s] Start Divide-by-8 + Count Down + No Load", $time, test_name);

    write_reg(ADDR_TIE, 8'h02);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b1, 1'b0));
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b1, 1'b1));

    wait_for_interrupt(256 * period_ns + 2000, timed_out, elapsed_ns);
    if (!timed_out) begin
      if (elapsed_ns < (128 * period_ns)) begin
        t_first_int = $time;
        $display("%0t: [%s] Initial 0->255 underflow at %0t ns; verifying full 256-cycle wrap",
                 $time, test_name, elapsed_ns);
        check_reg(ADDR_TSR, 8'h02, "Div8 Down Initial TSR");
        write_reg(ADDR_TSR, 8'h02);
        wait_for_interrupt(256 * period_ns + 2000, timed_out, elapsed_ns);
        if (!timed_out) begin
          check_wrap_timing(($time - t_first_int) / 1ns, 256, c_div, "Div8 Down No-Load Full");
        end
      end
      else begin
        check_wrap_timing(elapsed_ns, 256, c_div, "Div8 Down No-Load");
      end
    end

    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b1, 1'b0));
    check_reg(ADDR_TSR, 8'h02, "Div8 Down No-Load TSR");
    check_interrupt(1'b1, "Div8 Down No-Load interrupt");

    cleanup_timer();
  endtask

endclass