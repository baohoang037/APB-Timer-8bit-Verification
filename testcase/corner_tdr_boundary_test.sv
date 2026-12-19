class corner_tdr_boundary_test extends base_test;

  function new();
    super.new("corner_tdr_boundary_test");
  endfunction

  virtual task run_test();
    bit [7:0] boundary_vals[4] = '{8'h00, 8'h01, 8'hFE, 8'hFF};
    bit [7:0] tmp, tdr_val, exp_tsr, tie_val;
    bit [1:0] c_div, old_div;
    bit       c_dir, timed_out;
    int       i, j, round, exp_cyc, period_ns;
    time      elapsed_ns, t_first_int;

    old_div = $urandom_range(0, 3);
    $display("%0t: [%s] Start randomized boundary TDR corner test {0x00, 0x01, 0xFE, 0xFF}",
             $time, test_name);

    // Run 2 rounds (both count-up and count-down coverage on boundary TDR values)
    for (round = 0; round < 2; round++) begin
      // Shuffle boundary values (Fisher-Yates) so order is randomized every seed
      for (i = 3; i > 0; i--) begin
        j = $urandom_range(0, i);
        tmp = boundary_vals[i];
        boundary_vals[i] = boundary_vals[j];
        boundary_vals[j] = tmp;
      end

      for (i = 0; i < 4; i++) begin
        tdr_val   = boundary_vals[i];
        c_div     = rand_new_clk_div(old_div);
        old_div   = c_div;
        c_dir     = (round == 0) ? $urandom_range(0, 1) : (i[0]);
        exp_tsr   = c_dir ? 8'h02 : 8'h01;
        tie_val   = ($urandom_range(0, 1) == 0) ? exp_tsr : 8'h03;
        exp_cyc   = c_dir ? (int'(tdr_val) + 1) : (256 - int'(tdr_val));
        period_ns = get_clk_in_period_ns(c_div);

        $display("%0t: [%s] Round %0d.%0d: tdr=8'h%02h div=%2b dir=%0b tie=8'h%02h (exp_cyc=%0d)",
                 $time, test_name, round, i, tdr_val, c_div, c_dir, tie_val, exp_cyc);

        write_reg(ADDR_TIE, tie_val);
        load_tdr(tdr_val, c_div, c_dir);
        write_reg(ADDR_TCR, make_tcr(c_div, 1'b0, c_dir, 1'b1));

        // Handle TDR=0x00 + count_down=1 flexibly (1-cycle 0->255 or full 256-cycle wrap)
        if ((tdr_val == 8'h00) && (c_dir == 1'b1)) begin
          wait_for_interrupt(256 * period_ns + 2000, timed_out, elapsed_ns);
          if (!timed_out && (elapsed_ns < (128 * period_ns))) begin
            t_first_int = $time;
            check_reg(ADDR_TSR, 8'h02, "Boundary 0x00 Down initial TSR");
            write_reg(ADDR_TSR, 8'h02);
            wait_for_interrupt(256 * period_ns + 2000, timed_out, elapsed_ns);
            if (!timed_out) begin
              check_wrap_timing(($time - t_first_int) / 1ns, 256, c_div, "Boundary 0x00 Down full");
            end
          end
          else if (!timed_out) begin
            check_wrap_timing(elapsed_ns, 256, c_div, "Boundary 0x00 Down");
          end
        end
        else begin
          wait_for_interrupt(exp_cyc * period_ns + 2000, timed_out, elapsed_ns);
          if (!timed_out) begin
            check_wrap_timing(elapsed_ns, exp_cyc, c_div,
                              $sformatf("Boundary TDR=0x%02h dir=%0b", tdr_val, c_dir));
          end
        end

        stop_timer();
        check_reg(ADDR_TSR, exp_tsr, $sformatf("Boundary TSR (tdr=0x%02h)", tdr_val));
        check_interrupt(1'b1, $sformatf("Boundary interrupt (tdr=0x%02h)", tdr_val));
        write_reg(ADDR_TSR, exp_tsr);
        check_interrupt(1'b0, $sformatf("Boundary interrupt clear (tdr=0x%02h)", tdr_val));
      end
    end

    cleanup_timer();
  endtask

endclass