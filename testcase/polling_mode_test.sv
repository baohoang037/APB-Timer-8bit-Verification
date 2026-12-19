class polling_mode_test extends base_test;

  function new();
    super.new("polling_mode_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div_1, c_div_2;
    bit [7:0] tdr_1, tdr_2, tsr_val;
    int       poll_cnt, max_polls;

    write_reg(ADDR_TIE, 8'h00); // Disable all interrupts (Polling mode)

    // --- Phase 1: Polling Overflow (Count Up) ---
    c_div_1   = $urandom_range(0, 3);
    tdr_1     = $urandom_range(160, 240);
    max_polls = 300;
    poll_cnt  = 0;

    $display("%0t: [%s] Phase 1: Polling Overflow (TIE=0x00, div=%2b, tdr=8'h%02h)",
             $time, test_name, c_div_1, tdr_1);

    load_tdr(tdr_1, c_div_1, 1'b0);
    write_reg(ADDR_TCR, make_tcr(c_div_1, 1'b0, 1'b0, 1'b1));

    do begin
      read_reg(ADDR_TSR, tsr_val);
      if (dut.interrupt !== 1'b0) begin
        err_cnt++;
        $display("%0t: [%s] [ERROR] Interrupt asserted in polling mode (Phase 1, test_err=%0d)",
                 $time, test_name, err_cnt);
      end
      poll_cnt++;
    end while ((tsr_val[0] !== 1'b1) && (poll_cnt < max_polls));

    stop_timer();
    if (tsr_val !== 8'h01) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] Phase 1 polling timeout/mismatch: TSR=8'h%02h (test_err=%0d)",
               $time, test_name, tsr_val, err_cnt);
    end
    else begin
      $display("%0t: [%s] Phase 1 Overflow detected via polling in %0d reads", $time, test_name, poll_cnt);
    end

    write_reg(ADDR_TSR, 8'h01);
    check_reg(ADDR_TSR, 8'h00, "Phase 1 W1C clear");
    check_interrupt(1'b0, "Phase 1 interrupt stays 0");

    // --- Phase 2: Polling Underflow (Count Down, new clk_div != old) ---
    c_div_2  = rand_new_clk_div(c_div_1);
    tdr_2    = $urandom_range(15, 95);
    poll_cnt = 0;

    $display("%0t: [%s] Phase 2: Polling Underflow (TIE=0x00, div=%2b, tdr=8'h%02h)",
             $time, test_name, c_div_2, tdr_2);

    load_tdr(tdr_2, c_div_2, 1'b1);
    write_reg(ADDR_TCR, make_tcr(c_div_2, 1'b0, 1'b1, 1'b1));

    do begin
      read_reg(ADDR_TSR, tsr_val);
      if (dut.interrupt !== 1'b0) begin
        err_cnt++;
        $display("%0t: [%s] [ERROR] Interrupt asserted in polling mode (Phase 2, test_err=%0d)",
                 $time, test_name, err_cnt);
      end
      poll_cnt++;
    end while ((tsr_val[1] !== 1'b1) && (poll_cnt < max_polls));

    stop_timer();
    if (tsr_val !== 8'h02) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] Phase 2 polling timeout/mismatch: TSR=8'h%02h (test_err=%0d)",
               $time, test_name, tsr_val, err_cnt);
    end
    else begin
      $display("%0t: [%s] Phase 2 Underflow detected via polling in %0d reads", $time, test_name, poll_cnt);
    end

    write_reg(ADDR_TSR, 8'h02);
    check_reg(ADDR_TSR, 8'h00, "Phase 2 W1C clear");
    check_interrupt(1'b0, "Phase 2 interrupt stays 0");

    cleanup_timer();
  endtask

endclass