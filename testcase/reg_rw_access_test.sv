class reg_rw_access_test extends base_test;

  function new();
    super.new("reg_rw_access_test");
  endfunction

  virtual task run_test();
    bit [7:0] wdata, old_wdata;
    bit [7:0] tcr_wdata, exp_tcr, exp_tie;
    int i;

    old_wdata = 8'h00;
    $display("%0t: [%s] Start randomized R/W access check on TCR, TDR, TIE, TSR", $time, test_name);

    // Iteration 0: 0xFF edge, Iteration 1: 0x00 edge, Iterations 2..6: random (new != old)
    for (i = 0; i < 7; i++) begin
      if (i == 0)      wdata = 8'hFF;
      else if (i == 1) wdata = 8'h00;
      else             wdata = rand_new_byte(old_wdata);
      old_wdata = wdata;

      // Keep timer_en=0 (Rule 2) while testing TCR[7:1] including Rsvd[7:5]
      tcr_wdata = wdata & 8'hFE;
      exp_tcr   = tcr_wdata & 8'h1F;
      exp_tie   = wdata & 8'h03;

      $display("%0t: [%s] Iter %0d: pattern=8'h%02h (TCR write=8'h%02h)", $time, test_name, i, wdata, tcr_wdata);

      // TDR: full 8-bit R/W
      write_reg(ADDR_TDR, wdata);
      check_reg(ADDR_TDR, wdata, "RW TDR");

      // TIE: bits [1:0] R/W, [7:2] Rsvd=0
      write_reg(ADDR_TIE, wdata);
      check_reg(ADDR_TIE, exp_tie, "RW TIE");

      // TCR: bits [4:0] R/W, [7:5] Rsvd=0 (timer_en kept 0)
      write_reg(ADDR_TCR, tcr_wdata);
      check_reg(ADDR_TCR, exp_tcr, "RW TCR");

      // Clear TCR.load back to 0 if it was set (Rule 1)
      if (tcr_wdata[2]) begin
        write_reg(ADDR_TCR, tcr_wdata & 8'hFB);
        check_reg(ADDR_TCR, (tcr_wdata & 8'hFB) & 8'h1F, "Clear TCR.load");
      end

      // TSR: R/W1C (software write cannot set flags to 1)
      write_reg(ADDR_TSR, wdata);
      check_reg(ADDR_TSR, 8'h00, "RW1C TSR");
    end

    cleanup_timer();
  endtask

endclass