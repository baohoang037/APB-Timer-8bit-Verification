class int_dual_flags_test extends base_test;

  function new();
    super.new("int_dual_flags_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div_1, c_div_2;
    bit [7:0] tdr_1, tdr_2, tsr_val;
    bit [7:0] clr_first, clr_second, remain_flag;
    bit       clr_order, timed_out;
    int       exp_cyc_1, period_1, poll_cnt;
    time      elapsed_ns;

    write_reg(ADDR_TIE, 8'h03); // Enable both overflow & underflow interrupts

    // --- Phase 1: Trigger Overflow and keep it sticky (do NOT clear) ---
    c_div_1   = $urandom_range(0, 3);
    tdr_1     = $urandom_range(160, 240);
    exp_cyc_1 = 256 - tdr_1;
    period_1  = get_clk_in_period_ns(c_div_1);

    $display("%0t: [%s] Phase 1: Trigger Overflow (div=%2b tdr=8'h%02h)", $time, test_name, c_div_1, tdr_1);
    load_tdr(tdr_1, c_div_1, 1'b0);
    write_reg(ADDR_TCR, make_tcr(c_div_1, 1'b0, 1'b0, 1'b1));
    wait_for_interrupt(exp_cyc_1 * period_1 + 1000, timed_out, elapsed_ns);

    stop_timer();
    check_reg(ADDR_TSR, 8'h01, "Phase 1 TSR=0x01");
    check_interrupt(1'b1, "Phase 1 interrupt=1");

    // --- Phase 2: Trigger Underflow while Overflow stays set ---
    c_div_2 = rand_new_clk_div(c_div_1);
    tdr_2   = $urandom_range(15, 95);

    $display("%0t: [%s] Phase 2: Trigger Underflow while Overflow sticky (div=%2b tdr=8'h%02h)",
             $time, test_name, c_div_2, tdr_2);
    load_tdr(tdr_2, c_div_2, 1'b1);
    write_reg(ADDR_TCR, make_tcr(c_div_2, 1'b0, 1'b1, 1'b1));

    poll_cnt = 0;
    do begin
      read_reg(ADDR_TSR, tsr_val);
      if (dut.interrupt !== 1'b1) begin
        err_cnt++;
        $display("%0t: [%s] [ERROR] Interrupt dropped unexpectedly while Overflow sticky (test_err=%0d)",
                 $time, test_name, err_cnt);
      end
      poll_cnt++;
    end while ((tsr_val !== 8'h03) && (poll_cnt < 300));

    stop_timer();
    check_reg(ADDR_TSR, 8'h03, "Both flags set TSR=0x03");
    check_interrupt(1'b1, "Interrupt=1 with both flags");

    // --- Phase 3: Clear flags one by one in randomized order ---
    clr_order = $urandom_range(0, 1);
    if (clr_order == 1'b0) begin
      clr_first   = 8'h01; // Clear overflow first
      remain_flag = 8'h02;
      clr_second  = 8'h02;
    end
    else begin
      clr_first   = 8'h02; // Clear underflow first
      remain_flag = 8'h01;
      clr_second  = 8'h01;
    end

    $display("%0t: [%s] Phase 3: Clear order: first=8'h%02h then second=8'h%02h",
             $time, test_name, clr_first, clr_second);

    write_reg(ADDR_TSR, clr_first);
    check_reg(ADDR_TSR, remain_flag, "After 1st W1C remaining flag");
    check_interrupt(1'b1, "Interrupt still 1 after 1st W1C");

    write_reg(ADDR_TSR, clr_second);
    check_reg(ADDR_TSR, 8'h00, "After 2nd W1C TSR=0x00");
    check_interrupt(1'b0, "Interrupt=0 after both flags cleared");

    cleanup_timer();
  endtask

endclass