class int_mask_late_en_test extends base_test;

  function new();
    super.new("int_mask_late_en_test");
  endfunction

  virtual task run_test();
    bit [1:0] c_div;
    bit       c_dir;
    bit [7:0] tdr_val, exp_flag, opp_mask, tsr_val;
    int       poll_cnt;

    c_div    = $urandom_range(0, 3);
    c_dir    = $urandom_range(0, 1);
    tdr_val  = c_dir ? $urandom_range(15, 95) : $urandom_range(160, 240);
    exp_flag = c_dir ? 8'h02 : 8'h01;
    opp_mask = c_dir ? 8'h01 : 8'h02; // Enable ONLY the opposite interrupt bit

    $display("%0t: [%s] Start mask & late TIE enable test (div=%2b dir=%0b tdr=8'h%02h opp_mask=8'h%02h)",
             $time, test_name, c_div, c_dir, tdr_val, opp_mask);

    write_reg(ADDR_TIE, opp_mask);
    load_tdr(tdr_val, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

    // Poll until expected status flag rises while interrupt remains masked (0)
    poll_cnt = 0;
    do begin
      read_reg(ADDR_TSR, tsr_val);
      if (dut.interrupt !== 1'b0) begin
        err_cnt++;
        $display("%0t: [%s] [ERROR] Interrupt asserted despite opposite TIE mask (test_err=%0d)",
                 $time, test_name, err_cnt);
      end
      poll_cnt++;
    end while (((tsr_val & exp_flag) == 8'h00) && (poll_cnt < 300));

    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b0));
    check_reg(ADDR_TSR, exp_flag, "Status flag set while masked");
    check_interrupt(1'b0, "Interrupt masked before late enable");

    // Late enable matching TIE bit -> interrupt must immediately go 1
    write_reg(ADDR_TIE, exp_flag);
    @(posedge dut.pclk);
    check_interrupt(1'b1, "Interrupt asserted after late TIE enable");

    // Disable TIE -> interrupt must drop to 0 while sticky TSR flag stays 1
    write_reg(ADDR_TIE, 8'h00);
    @(posedge dut.pclk);
    check_interrupt(1'b0, "Interrupt deasserted when TIE=0x00");
    check_reg(ADDR_TSR, exp_flag, "Sticky TSR preserved when TIE=0x00");

    // Re-enable both TIE bits -> interrupt rises again
    write_reg(ADDR_TIE, 8'h03);
    @(posedge dut.pclk);
    check_interrupt(1'b1, "Interrupt re-asserted when TIE=0x03");

    cleanup_timer();
  endtask

endclass