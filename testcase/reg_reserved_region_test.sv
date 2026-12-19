class reg_reserved_region_test extends base_test;

  function new();
    super.new("reg_reserved_region_test");
  endfunction

  virtual task run_test();
    bit [7:0] guard_tdr, guard_tie, guard_tcr;
    bit [7:0] rsvd_addr, old_addr, wdata, old_wdata;
    int i;

    $display("%0t: [%s] Start reserved region check (0x04 - 0xFF)", $time, test_name);

    // 1. Write randomized non-zero guard values to valid registers (keep timer_en=0, load=0)
    guard_tdr = $urandom_range(1, 255);
    guard_tie = $urandom_range(1, 3);
    guard_tcr = make_tcr($urandom_range(1, 3), 1'b0, $urandom_range(0, 1), 1'b0);

    write_reg(ADDR_TDR, guard_tdr);
    write_reg(ADDR_TIE, guard_tie);
    write_reg(ADDR_TCR, guard_tcr);

    // 2. Test boundary addresses (0x04, 0xFF) + 10 random reserved addresses
    old_addr  = 8'h00;
    old_wdata = 8'h00;
    for (i = 0; i < 12; i++) begin
      if (i == 0)      rsvd_addr = 8'h04;
      else if (i == 1) rsvd_addr = 8'hFF;
      else begin
        do begin
          rsvd_addr = $urandom_range(8'h04, 8'hFF);
        end while (rsvd_addr == old_addr);
      end
      old_addr  = rsvd_addr;
      wdata     = rand_new_byte(old_wdata, 1'b1);
      old_wdata = wdata;

      write_reg(rsvd_addr, wdata);
      check_reg(rsvd_addr, 8'h00, $sformatf("Reserved addr 0x%02h", rsvd_addr));
    end

    // 3. Confirm valid registers were NOT corrupted by reserved writes
    check_reg(ADDR_TDR, guard_tdr, "Guard TDR intact");
    check_reg(ADDR_TIE, guard_tie, "Guard TIE intact");
    check_reg(ADDR_TCR, guard_tcr, "Guard TCR intact");
    check_reg(ADDR_TSR, 8'h00,     "Guard TSR intact");

    cleanup_timer();
  endtask

endclass