class corner_apb_b2b_w1c_test extends base_test;

  function new();
    super.new("corner_apb_b2b_w1c_test");
  endfunction

  function packet make_pkt(bit pwrite, bit [7:0] addr, bit [7:0] wdata = 8'h00);
    packet p = new();
    p.pwrite = pwrite;
    p.paddr  = addr;
    p.pwdata = wdata;
    return p;
  endfunction

  virtual task run_test();
    packet    pkts[$];
    bit [7:0] r_tdr, r_tie, r_tcr, r_rsvd_addr, r_rsvd_data;
    bit [1:0] c_div;
    bit       c_dir;
    bit [7:0] tdr_val, exp_tsr, tsr_rd;
    int       exp_cyc, period_ns, wait_ns;

    // --- Part 1: Back-to-Back APB Burst (0 idle cycles) ---
    r_tdr       = $urandom_range(1, 255);
    r_tie       = $urandom_range(1, 3);
    r_tcr       = make_tcr($urandom_range(0, 3), 1'b0, $urandom_range(0, 1), 1'b0);
    r_rsvd_addr = $urandom_range(8'h04, 8'hFF);
    r_rsvd_data = $urandom_range(1, 255);

    $display("%0t: [%s] Part 1: Back-to-back APB burst (TDR=0x%02h TIE=0x%02h TCR=0x%02h RSVD[0x%02h]=0x%02h)",
             $time, test_name, r_tdr, r_tie, r_tcr, r_rsvd_addr, r_rsvd_data);

    pkts.delete();
    pkts.push_back(make_pkt(1'b1, ADDR_TDR,    r_tdr));
    pkts.push_back(make_pkt(1'b0, ADDR_TDR,    8'h00));        // idx 1: expect r_tdr
    pkts.push_back(make_pkt(1'b1, ADDR_TIE,    r_tie));
    pkts.push_back(make_pkt(1'b0, ADDR_TIE,    8'h00));        // idx 3: expect r_tie
    pkts.push_back(make_pkt(1'b1, ADDR_TCR,    r_tcr));
    pkts.push_back(make_pkt(1'b0, ADDR_TCR,    8'h00));        // idx 5: expect r_tcr
    pkts.push_back(make_pkt(1'b1, r_rsvd_addr, r_rsvd_data));
    pkts.push_back(make_pkt(1'b0, r_rsvd_addr, 8'h00));        // idx 7: expect 0x00
    pkts.push_back(make_pkt(1'b0, ADDR_TSR,    8'h00));        // idx 8: expect 0x00

    send_b2b_burst(pkts);

    if (pkts[1].prdata !== r_tdr) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] B2B Read TDR mismatch: act=0x%02h exp=0x%02h", $time, test_name, pkts[1].prdata, r_tdr);
    end
    if (pkts[3].prdata !== r_tie) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] B2B Read TIE mismatch: act=0x%02h exp=0x%02h", $time, test_name, pkts[3].prdata, r_tie);
    end
    if (pkts[5].prdata !== r_tcr) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] B2B Read TCR mismatch: act=0x%02h exp=0x%02h", $time, test_name, pkts[5].prdata, r_tcr);
    end
    if (pkts[7].prdata !== 8'h00) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] B2B Read Reserved mismatch: act=0x%02h exp=0x00", $time, test_name, pkts[7].prdata);
    end

    // --- Part 2: W1C Write Right Around Counter Wrap Boundary ---
    c_div     = $urandom_range(0, 3);
    c_dir     = $urandom_range(0, 1);
    tdr_val   = c_dir ? $urandom_range(15, 35) : $urandom_range(220, 240);
    exp_cyc   = c_dir ? (int'(tdr_val) + 1) : (256 - int'(tdr_val));
    exp_tsr   = c_dir ? 8'h02 : 8'h01;
    period_ns = get_clk_in_period_ns(c_div);
    wait_ns   = (exp_cyc - 1) * period_ns;

    $display("%0t: [%s] Part 2: W1C at wrap boundary (div=%2b dir=%0b tdr=0x%02h wait=%0d ns)",
             $time, test_name, c_div, c_dir, tdr_val, wait_ns);

    write_reg(ADDR_TIE, exp_tsr);
    load_tdr(tdr_val, c_div, c_dir);
    write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

    // Wait right up to the wrap edge, then fire back-to-back W1C writes & reads
    #(wait_ns * 1ns);
    pkts.delete();
    pkts.push_back(make_pkt(1'b1, ADDR_TSR, exp_tsr));
    pkts.push_back(make_pkt(1'b0, ADDR_TSR, 8'h00));
    pkts.push_back(make_pkt(1'b1, ADDR_TSR, 8'h03));
    pkts.push_back(make_pkt(1'b0, ADDR_TSR, 8'h00));
    send_b2b_burst(pkts);

    // Ensure no X/Z propagation on DUT outputs around the boundary
    if ($isunknown(dut.prdata) || $isunknown(dut.interrupt)) begin
      err_cnt++;
      $display("%0t: [%s] [ERROR] X/Z detected at wrap boundary (prdata=%b int=%b)",
               $time, test_name, dut.prdata, dut.interrupt);
    end

    // Stop timer, perform final W1C clear and confirm clean recovery
    stop_timer();
    repeat (3) @(posedge dut.pclk);
    read_reg(ADDR_TSR, tsr_rd);
    $display("%0t: [%s] Boundary post-stop TSR=8'h%02h, issuing clean W1C", $time, test_name, tsr_rd);
    write_reg(ADDR_TSR, 8'h03);
    check_reg(ADDR_TSR, 8'h00, "Boundary final TSR=0x00");
    check_interrupt(1'b0, "Boundary final interrupt=0");

    cleanup_timer();
  endtask

endclass