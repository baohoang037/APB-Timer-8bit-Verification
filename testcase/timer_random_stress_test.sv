class timer_rand_cfg;
  rand bit [1:0] clk_div;
  rand bit       count_down;
  rand bit       do_load;
  rand bit [7:0] tdr_val;
  rand bit [1:0] tie_mask;
  rand bit       do_pause;
  rand bit       do_rsvd_access;
  rand bit [7:0] rsvd_addr;
  rand bit [7:0] rsvd_data;

  // Previous state to enforce (new != old) constraints
  bit [1:0] prev_clk_div;
  bit [7:0] prev_tdr_val;

  constraint c_new_div {
    clk_div != prev_clk_div;
  }

  constraint c_tdr_range {
    if (do_load == 1'b1) {
      tdr_val != 8'h00;
      tdr_val != prev_tdr_val;
      tdr_val dist {
        8'h01          := 2,
        [8'h02:8'h55]  := 3,
        [8'h56:8'hAA]  := 3,
        [8'hAB:8'hFD]  := 3,
        8'hFE          := 2,
        8'hFF          := 2
      };
    }
    else {
      tdr_val == 8'h00;
    }
  }

  constraint c_rsvd_addr {
    rsvd_addr inside {[8'h04:8'hFF]};
  }

  function void post_randomize();
    prev_clk_div = clk_div;
    if (do_load) prev_tdr_val = tdr_val;
  endfunction
endclass

class timer_random_stress_test extends base_test;

  function new();
    super.new("timer_random_stress_test");
  endfunction

  virtual task run_test();
    timer_rand_cfg cfg = new();
    bit [7:0]      exp_tsr, tsr_val, w1c_neg;
    int            iter, num_iters, period_ns, exp_cyc, poll_cnt, max_polls;
    bit            timed_out, int_expected;
    time           elapsed_ns;

    num_iters        = 24;
    cfg.prev_clk_div = $urandom_range(0, 3);
    cfg.prev_tdr_val = 8'h00;

    $display("%0t: [%s] Start %0d-iteration Constrained-Random Stress Test",
             $time, test_name, num_iters);

    for (iter = 0; iter < num_iters; iter++) begin
      if (!cfg.randomize()) begin
        err_cnt++;
        $display("%0t: [%s] [ERROR] Randomize failed at iter %0d", $time, test_name, iter);
        break;
      end

      exp_tsr      = cfg.count_down ? 8'h02 : 8'h01;
      int_expected = ((cfg.tie_mask & exp_tsr[1:0]) != 2'b00);
      period_ns    = get_clk_in_period_ns(cfg.clk_div);

      if (cfg.do_load)
        exp_cyc = cfg.count_down ? (int'(cfg.tdr_val) + 1) : (256 - int'(cfg.tdr_val));
      else
        exp_cyc = 256;

      $display("%0t: [%s] Iter %0d: div=%2b dir=%0b load=%0b tdr=0x%02h tie=%2b pause=%0b",
               $time, test_name, iter, cfg.clk_div, cfg.count_down,
               cfg.do_load, cfg.tdr_val, cfg.tie_mask, cfg.do_pause);

      // Optional random reserved region check
      if (cfg.do_rsvd_access) begin
        write_reg(cfg.rsvd_addr, cfg.rsvd_data);
        check_reg(cfg.rsvd_addr, 8'h00, $sformatf("Iter %0d Rsvd", iter));
      end

      // Configure TIE and TCR while timer_en=0 (Rule 2)
      write_reg(ADDR_TIE, {6'b0, cfg.tie_mask});
      if (cfg.do_load) begin
        load_tdr(cfg.tdr_val, cfg.clk_div, cfg.count_down);
      end
      else begin
        write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b0, cfg.count_down, 1'b0));
      end

      // Start counting
      write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b0, cfg.count_down, 1'b1));

      // Optional short pause & resume when plenty of cycles remain
      if (cfg.do_pause && (exp_cyc > 60)) begin
        #(10 * period_ns * 1ns);
        write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b0, cfg.count_down, 1'b0));
        repeat ($urandom_range(2, 6)) @(posedge dut.pclk);
        write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b0, cfg.count_down, 1'b1));
      end

      // Wait for event via Interrupt or Polling depending on TIE mask
      if (int_expected) begin
        wait_for_interrupt(256 * period_ns + 2500, timed_out, elapsed_ns);
        stop_timer();
        check_reg(ADDR_TSR, exp_tsr, $sformatf("Iter %0d Int TSR", iter));
        check_interrupt(1'b1, $sformatf("Iter %0d Int=1", iter));
      end
      else begin
        poll_cnt  = 0;
        max_polls = 500;
        do begin
          read_reg(ADDR_TSR, tsr_val);
          if (dut.interrupt !== 1'b0) begin
            err_cnt++;
            $display("%0t: [%s] [ERROR] Iter %0d unexpected interrupt=1 while masked (tie=%2b)",
                     $time, test_name, iter, cfg.tie_mask);
          end
          poll_cnt++;
        end while (((tsr_val & exp_tsr) == 8'h00) && (poll_cnt < max_polls));

        stop_timer();
        if ((tsr_val & exp_tsr) == 8'h00) begin
          err_cnt++;
          $display("%0t: [%s] [ERROR] Iter %0d polling timeout (TSR=0x%02h)",
                   $time, test_name, iter, tsr_val);
        end
      end

      // Exercise W1C negative clear (0x00) occasionally to hit tsr_w1c_cg bins
      if ((iter % 4) == 0) begin
        w1c_neg = 8'h00;
        write_reg(ADDR_TSR, w1c_neg);
        check_reg(ADDR_TSR, exp_tsr, $sformatf("Iter %0d W1C 0x00 keep flag", iter));
      end

      // Clear TSR (alternate exact bit vs 0x03 to hit all tsr_w1c_cg bins)
      if ((iter % 3) == 0)
        write_reg(ADDR_TSR, 8'h03);
      else
        write_reg(ADDR_TSR, exp_tsr);

      check_reg(ADDR_TSR, 8'h00, $sformatf("Iter %0d TSR cleared", iter));
      check_interrupt(1'b0, $sformatf("Iter %0d interrupt cleared", iter));

      // Reset internal counter to 0 before next iteration so No-Load starts cleanly at 0
      write_reg(ADDR_TDR, 8'h00);
      write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b1, cfg.count_down, 1'b0));
      write_reg(ADDR_TCR, make_tcr(cfg.clk_div, 1'b0, cfg.count_down, 1'b0));
    end

    cleanup_timer();
  endtask

endclass