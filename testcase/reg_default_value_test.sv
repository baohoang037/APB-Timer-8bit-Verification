class reg_default_value_test extends base_test;

  function new();
    super.new("reg_default_value_test");
  endfunction

  virtual task run_test();
    $display("%0t: [%s] Checking default values of all 4 registers after reset", $time, test_name);

    check_reg(ADDR_TCR, 8'h00, "Default TCR");
    check_reg(ADDR_TSR, 8'h00, "Default TSR");
    check_reg(ADDR_TDR, 8'h00, "Default TDR");
    check_reg(ADDR_TIE, 8'h00, "Default TIE");
    check_interrupt(1'b0, "Default interrupt");
  endtask

endclass