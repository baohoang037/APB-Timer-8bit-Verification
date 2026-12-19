class int_overflow_w1c_test extends base_test;

  function new();
    super.new("int_overflow_w1c_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit [7:0] tdr_val;
    int       exp_cyc, period_ns;
    bit       timed_out;
    time      elapsed_ns;

    c_div     = $urandom_range(0, 3);
    tdr_val   = $urandom_range(150, 240);
    exp_cyc   = 256 - tdr_val;
    period_ns = get_clk_in_period_ns(c_div);

    $display("%0t: [%s] Overflow interrupt & W1C check (div=%2b tdr=8'h%02h)",
             $time, test_name, c_div, tdr_val);

    write_reg(ADDR_TIE, 8'h01); // Enable overflow_en only
    load_tdr(tdr_val, c_div, 1'b0);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, 1'b0, 1'b1));

    wait_for_interrupt(exp_cyc * period_ns + 1000, timed_out, elapsed_ns);

    // Stop timer before W1C negative/positive checks
    stop_timer();
    check_reg(ADDR_TSR, 8'h01, "Overflow TSR asserted");
    check_interrupt(1'b1, "Overflow interrupt asserted");

    // Negative W1C checks: writing 0x00 and 0x02 must NOT clear TSR[0]
    write_reg(ADDR_TSR, 8'h00);
    check_reg(ADDR_TSR, 8'h01, "After W1C 0x00 TSR still 0x01");
    check_interrupt(1'b1, "After W1C 0x00 interrupt still 1");

    write_reg(ADDR_TSR, 8'h02);
    check_reg(ADDR_TSR, 8'h01, "After W1C 0x02 TSR still 0x01");
    check_interrupt(1'b1, "After W1C 0x02 interrupt still 1");

    // Positive W1C clear: writing 0x01 clears TSR[0] and interrupt
    write_reg(ADDR_TSR, 8'h01);
    check_reg(ADDR_TSR, 8'h00, "After W1C 0x01 TSR cleared");
    check_interrupt(1'b0, "After W1C 0x01 interrupt cleared");

    cleanup_timer();
  endtask

endclass