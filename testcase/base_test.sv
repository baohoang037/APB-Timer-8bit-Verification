class base_test;
  virtual dut_if dut;
  environment    env;

  int    err_cnt;
  string test_name;

  function new(string name = "base_test");
    this.test_name = name;
    this.err_cnt   = 0;
  endfunction

  virtual function void build();
    $display("%0t: [base_test] Build environment for %s", $time, test_name);
    env = new(dut);
    env.build();
  endfunction

  // Wait for initial reset release and clock stabilization
  task wait_reset_done();
    wait (dut.presetn === 1'b1);
    repeat (2) @(posedge dut.pclk);
  endtask

  // Assert and release presetn on the fly
  task trigger_reset(int hold_ns = 100);
    $display("%0t: [base_test] Trigger reset on the fly (presetn=0 for %0d ns)", $time, hold_ns);
    dut.presetn = 1'b0;
    #(hold_ns * 1ns);
    dut.presetn = 1'b1;
    repeat (2) @(posedge dut.pclk);
    $display("%0t: [base_test] Reset released (presetn=1)", $time);
  endtask

  // APB Write task with xfer_done handshake (Slide 192)
  task write_reg(bit [7:0] addr, bit [7:0] data);
    packet pkt = new();
    pkt.pwrite = 1'b1;
    pkt.paddr  = addr;
    pkt.pwdata = data;
    env.stim.send_pkt(pkt);
    @(env.drv.xfer_done);
    #1ps;
  endtask

  // APB Read task with xfer_done handshake (Slide 192)
  task read_reg(bit [7:0] addr, output bit [7:0] rdata);
    packet pkt = new();
    pkt.pwrite = 1'b0;
    pkt.paddr  = addr;
    pkt.pwdata = 8'h00;
    env.stim.send_pkt(pkt);
    @(env.drv.xfer_done);
    rdata = pkt.prdata;
  endtask

  // Back-to-back APB burst (queues all packets before waiting -> 0 idle cycles)
  task send_b2b_burst(ref packet pkts[$]);
    int n = pkts.size();
    foreach (pkts[i]) begin
      env.stim.send_pkt(pkts[i]);
    end
    repeat (n) @(env.drv.xfer_done);
    #1ps;
  endtask

  // Read and verify expected register value
  task check_reg(bit [7:0] addr, bit [7:0] exp_val, string tag = "");
    bit [7:0] rdata;
    read_reg(addr, rdata);
    if (rdata !== exp_val) begin
      err_cnt++;
      $display("%0t: [base_test] [ERROR] %s: addr=8'h%02h actual=8'h%02h expected=8'h%02h (test_err=%0d)",
               $time, tag, addr, rdata, exp_val, err_cnt);
    end
    else begin
      $display("%0t: [base_test] %s: addr=8'h%02h value MATCH 8'h%02h",
               $time, tag, addr, rdata);
    end
  endtask

  // Verify interrupt pin state
  function void check_interrupt(bit exp_int, string tag = "");
    if (dut.interrupt !== exp_int) begin
      err_cnt++;
      $display("%0t: [base_test] [ERROR] %s: interrupt actual=%0b expected=%0b (test_err=%0d)",
               $time, tag, dut.interrupt, exp_int, err_cnt);
    end
    else begin
      $display("%0t: [base_test] %s: interrupt MATCH (%0b)", $time, tag, dut.interrupt);
    end
  endfunction

  // Build TCR byte cleanly: {Rsvd[7:5]=0, clk_div[4:3], load[2], count_down[1], timer_en[0]}
  function bit [7:0] make_tcr(bit [1:0] clk_div, bit load, bit count_down, bit timer_en);
    return {3'b000, clk_div, load, count_down, timer_en};
  endfunction

  // Rule 1 & Rule 2: Configure & Load TDR while timer_en=0, then software clears load=0
  task load_tdr(bit [7:0] tdr_val, bit [1:0] clk_div, bit count_down);
    write_reg(ADDR_TDR, tdr_val);
    write_reg(ADDR_TCR, make_tcr(clk_div, 1'b1, count_down, 1'b0)); // load = 1
    write_reg(ADDR_TCR, make_tcr(clk_div, 1'b0, count_down, 1'b0)); // software clears load = 0
  endtask
  // Stop timer and reset clk_div=00 so internal s_ovf/s_udf releases before W1C (TSR stays sticky)
  task stop_timer();
    write_reg(ADDR_TCR, 8'h00);
    @(posedge dut.pclk);
  endtask

  // Rule 4: Mandatory end-of-test cleanup (clear Counter, TSR, TIE, interrupt to 0)
  task cleanup_timer();
    $display("%0t: [base_test] --- Start end-of-test cleanup ---", $time);
    write_reg(ADDR_TCR, 8'h00); // Stop timer (timer_en=0, clk_div=00)
    @(posedge dut.pclk);        // Allow internal s_ovf/s_udf to release
    write_reg(ADDR_TSR, 8'h03); // W1C clear both overflow & underflow
    write_reg(ADDR_TIE, 8'h00); // Disable interrupts
    write_reg(ADDR_TDR, 8'h00); // Prepare 0x00 to clear internal counter
    write_reg(ADDR_TCR, 8'h04); // TCR.load = 1 (loads 0x00 into counter)
    write_reg(ADDR_TCR, 8'h00); // Software clears TCR.load = 0
    repeat (2) @(posedge dut.pclk);
    check_reg(ADDR_TSR, 8'h00, "Cleanup TSR");
    check_reg(ADDR_TIE, 8'h00, "Cleanup TIE");
    check_reg(ADDR_TCR, 8'h00, "Cleanup TCR");
    check_interrupt(1'b0, "Cleanup interrupt");
    $display("%0t: [base_test] --- End-of-test cleanup done ---", $time);
  endtask

  // Return clk_in period in ns for a given clk_div (ker_clk = 200 MHz -> 5 ns)
  function int get_clk_in_period_ns(bit [1:0] clk_div);
    case (clk_div)
      2'b00: return 5;
      2'b01: return 10;
      2'b10: return 20;
      2'b11: return 40;
    endcase
  endfunction

  // Wait for interrupt rising edge with timeout protection
  task wait_for_interrupt(int timeout_ns, output bit timed_out, output time elapsed_ns);
    time t_start = $time;
    timed_out = 1'b0;

    // Guard fork: isolates disable fork to ONLY the two inner threads
    fork
      begin
        fork
          begin
            wait (dut.interrupt === 1'b1);
          end
          begin
            #(timeout_ns * 1ns);
            timed_out = 1'b1;
          end
        join_any
        disable fork;
      end
    join

    elapsed_ns = ($time - t_start) / 1ns;
    if (timed_out) begin
      err_cnt++;
      $display("%0t: [base_test] [ERROR] Timeout waiting for interrupt after %0d ns (test_err=%0d)",
               $time, timeout_ns, err_cnt);
    end
    else begin
      $display("%0t: [base_test] Interrupt detected after %0t ns", $time, elapsed_ns);
    end
  endtask

  // Verify wrap timing against expected clk_in cycles + CDC sync margin
  function void check_wrap_timing(time elapsed_ns, int exp_cycles, bit [1:0] clk_div, string tag = "");
    int period_ns = get_clk_in_period_ns(clk_div);
    int exp_ns    = exp_cycles * period_ns;
    // Allow 4 pclk cycles (80 ns) + 3 clk_in cycles for CDC & clock phase alignment
    int margin_ns = 80 + (3 * period_ns);
    int min_ns    = (exp_ns > margin_ns) ? (exp_ns - margin_ns) : 0;
    int max_ns    = exp_ns + margin_ns;

    if ((elapsed_ns < min_ns) || (elapsed_ns > max_ns)) begin
      err_cnt++;
      $display("%0t: [base_test] [ERROR] %s timing OUT OF RANGE: elapsed=%0t ns, expected=%0d ns [%0d..%0d ns] (div=%2b, cyc=%0d, test_err=%0d)",
               $time, tag, elapsed_ns, exp_ns, min_ns, max_ns, clk_div, exp_cycles, err_cnt);
    end
    else begin
      $display("%0t: [base_test] %s timing MATCH: elapsed=%0t ns (expected=%0d ns, range=[%0d..%0d ns])",
               $time, tag, elapsed_ns, exp_ns, min_ns, max_ns);
    end
  endfunction

  // Randomize helper: pick a random 2-bit clk_div different from old_div
  function bit [1:0] rand_new_clk_div(bit [1:0] old_div);
    bit [1:0] new_div;
    do begin
      new_div = $urandom_range(0, 3);
    end while (new_div == old_div);
    return new_div;
  endfunction

  // Randomize helper: pick a random 8-bit value different from old_val (optional non-zero)
  function bit [7:0] rand_new_byte(bit [7:0] old_val, bit non_zero = 1'b0);
    bit [7:0] new_val;
    do begin
      new_val = non_zero ? $urandom_range(1, 255) : $urandom_range(0, 255);
    end while (new_val == old_val);
    return new_val;
  endfunction

  // Virtual test body to be overridden by each testcase class
  virtual task run_test();
    $display("%0t: [base_test] Empty base_test::run_test()", $time);
  endtask

  // Print final report with EXACTLY ONE PASSED or FAILED keyword for regress.pl
  function void report_result();
    int total_err = this.err_cnt + env.scb.err_cnt;
    env.scb.report();
    $display("===========================================================");
    $display("%0t: [base_test] Testcase         : %s", $time, test_name);
    $display("%0t: [base_test] Base Test Errors : %0d", $time, this.err_cnt);
    $display("%0t: [base_test] Scoreboard Errors: %0d", $time, env.scb.err_cnt);
    $display("%0t: [base_test] Total Errors     : %0d", $time, total_err);
    if (total_err == 0)
      $display("%0t: [base_test] FINAL RESULT     : %s PASSED", $time, test_name);
    else
      $display("%0t: [base_test] FINAL RESULT     : %s FAILED", $time, test_name);
    $display("===========================================================");
  endfunction

  // Entry point called from testbench.sv
  virtual task run();
    $display("%0t: [testbench] Run %s", $time, test_name);
    build();
    env.run();
    wait_reset_done();
    run_test();
    $display("%0t: [base_test] End simulation", $time);
    report_result();
    $finish;
  endtask
endclass
