class scoreboard;
  mailbox #(packet) m2s_mb;

  // Shadow Register Reference Model
  bit [7:0] exp_tcr;
  bit [7:0] exp_tdr;
  bit [7:0] exp_tie;
  bit       tdr_loaded_flag; // Tracks if TDR was loaded before timer_en rises

  // Error & check counters
  int err_cnt;
  int chk_cnt;

  // Sampling variables for Functional Covergroups
  bit [7:0] cov_addr;
  bit       cov_rw;
  bit [1:0] cov_clk_div;
  bit       cov_count_dir;
  bit       cov_load;
  bit       cov_timer_en;
  bit [7:0] cov_tdr;
  bit [1:0] cov_tie;
  bit [1:0] cov_tsr_w1c;
  bit       cov_run_load_mode;

  // 1. APB Address & R/W Coverage
  covergroup apb_cg;
    cp_apb_addr: coverpoint cov_addr {
      bins tcr  = {ADDR_TCR};
      bins tsr  = {ADDR_TSR};
      bins tdr  = {ADDR_TDR};
      bins tie  = {ADDR_TIE};
      bins rsvd = {[8'h04:8'hFF]};
    }
    cp_apb_rw: coverpoint cov_rw {
      bins rd = {1'b0};
      bins wr = {1'b1};
    }
    cx_addr_rw: cross cp_apb_addr, cp_apb_rw;
  endgroup

  // 2. TCR Configuration Fields Coverage
  covergroup tcr_cg;
    cp_clk_div: coverpoint cov_clk_div {
      bins div1 = {2'b00};
      bins div2 = {2'b01};
      bins div4 = {2'b10};
      bins div8 = {2'b11};
    }
    cp_count_dir: coverpoint cov_count_dir {
      bins cnt_up   = {1'b0};
      bins cnt_down = {1'b1};
    }
    cp_load: coverpoint cov_load {
      bins normal = {1'b0};
      bins load   = {1'b1};
    }
    cp_timer_en: coverpoint cov_timer_en {
      bins dis = {1'b0};
      bins en  = {1'b1};
    }
  endgroup

  // 3. TDR Value Coverage
  covergroup tdr_cg;
    cp_tdr_val: coverpoint cov_tdr {
      bins zero     = {8'h00};
      bins min_val  = {8'h01};
      bins low      = {[8'h02:8'h55]};
      bins mid      = {[8'h56:8'hAA]};
      bins high     = {[8'hAB:8'hFD]};
      bins near_max = {8'hFE};
      bins max_val  = {8'hFF};
    }
  endgroup

  // 4. TIE Mask Coverage
  covergroup tie_cg;
    cp_tie_mask: coverpoint cov_tie {
      bins none     = {2'b00};
      bins ovf_only = {2'b01};
      bins udf_only = {2'b10};
      bins both     = {2'b11};
    }
  endgroup

  // 5. TSR W1C Coverage
  covergroup tsr_w1c_cg;
    cp_tsr_w1c: coverpoint cov_tsr_w1c {
      bins no_clr    = {2'b00};
      bins clr_ovf   = {2'b01};
      bins clr_udf   = {2'b10};
      bins clr_both  = {2'b11};
    }
  endgroup

  // 6. 16-Combination Run Cross Coverage (4 clk_div x 2 Up/Down x 2 Load/No-Load)
  covergroup comb_run_cg;
    cp_run_div: coverpoint cov_clk_div {
      bins div1 = {2'b00};
      bins div2 = {2'b01};
      bins div4 = {2'b10};
      bins div8 = {2'b11};
    }
    cp_run_dir: coverpoint cov_count_dir {
      bins cnt_up   = {1'b0};
      bins cnt_down = {1'b1};
    }
    cp_run_load_mode: coverpoint cov_run_load_mode {
      bins no_load  = {1'b0};
      bins load_tdr = {1'b1};
    }
    cx_div_dir_ld: cross cp_run_div, cp_run_dir, cp_run_load_mode;
  endgroup

  function new(mailbox #(packet) m2s_mb);
    this.m2s_mb     = m2s_mb;
    this.err_cnt    = 0;
    this.chk_cnt    = 0;
    reset_model();
    this.apb_cg      = new();
    this.tcr_cg      = new();
    this.tdr_cg      = new();
    this.tie_cg      = new();
    this.tsr_w1c_cg  = new();
    this.comb_run_cg = new();
  endfunction

  function void reset_model();
    this.exp_tcr         = 8'h00;
    this.exp_tdr         = 8'h00;
    this.exp_tie         = 8'h00;
    this.tdr_loaded_flag = 1'b0;
  endfunction

  task run();
    packet pkt;
    forever begin
      m2s_mb.get(pkt);
      if (pkt.is_reset) begin
        reset_model();
        $display("%0t: [scoreboard] Reference model reset to 0x00", $time);
      end
      else begin
        sample_coverage(pkt);
        if (pkt.pwrite)
          update_model(pkt);
        else
          check_read(pkt);
      end
    end
  endtask

  function void sample_coverage(packet pkt);
    cov_addr = pkt.paddr;
    cov_rw   = pkt.pwrite;
    apb_cg.sample();

    if (pkt.pwrite) begin
      case (pkt.paddr)
        ADDR_TCR: begin
          cov_clk_div   = pkt.pwdata[4:3];
          cov_load      = pkt.pwdata[2];
          cov_count_dir = pkt.pwdata[1];
          cov_timer_en  = pkt.pwdata[0];
          tcr_cg.sample();

          // Detect timer_en rising 0 -> 1 to sample 16-combination cross
          if ((exp_tcr[0] == 1'b0) && (pkt.pwdata[0] == 1'b1)) begin
            cov_run_load_mode = tdr_loaded_flag;
            comb_run_cg.sample();
          end
        end
        ADDR_TDR: begin
          cov_tdr = pkt.pwdata;
          tdr_cg.sample();
        end
        ADDR_TIE: begin
          cov_tie = pkt.pwdata[1:0];
          tie_cg.sample();
        end
        ADDR_TSR: begin
          cov_tsr_w1c = pkt.pwdata[1:0];
          tsr_w1c_cg.sample();
        end
        default: ;
      endcase
    end
  endfunction

  function void update_model(packet pkt);
    case (pkt.paddr)
      ADDR_TCR: begin
        // Track whether a non-zero/intentional TDR load was executed prior to timer_en=1
        if (pkt.pwdata[2] == 1'b1) begin
          tdr_loaded_flag = (exp_tdr != 8'h00);
        end
        else if ((exp_tcr[0] == 1'b1) && (pkt.pwdata[0] == 1'b0)) begin
          // Clear load tracking when timer stops
          tdr_loaded_flag = 1'b0;
        end
        exp_tcr = pkt.pwdata & 8'h1F; // Bits [7:5] are Rsvd
        $display("%0t: [scoreboard] Model update TCR = 8'h%02h", $time, exp_tcr);
      end
      ADDR_TDR: begin
        exp_tdr = pkt.pwdata;
        $display("%0t: [scoreboard] Model update TDR = 8'h%02h", $time, exp_tdr);
      end
      ADDR_TIE: begin
        exp_tie = pkt.pwdata & 8'h03; // Bits [7:2] are Rsvd
        $display("%0t: [scoreboard] Model update TIE = 8'h%02h", $time, exp_tie);
      end
      ADDR_TSR: begin
        $display("%0t: [scoreboard] Observed W1C write to TSR = 8'h%02h", $time, pkt.pwdata);
      end
      default: begin
        $display("%0t: [scoreboard] Ignored write to Reserved addr=8'h%02h data=8'h%02h",
                 $time, pkt.paddr, pkt.pwdata);
      end
    endcase
  endfunction

  function void check_read(packet pkt);
    bit [7:0] expected;
    chk_cnt++;

    case (pkt.paddr)
      ADDR_TCR: begin
        expected = exp_tcr;
        compare_data("TCR", pkt.paddr, pkt.prdata, expected);
      end
      ADDR_TDR: begin
        expected = exp_tdr;
        compare_data("TDR", pkt.paddr, pkt.prdata, expected);
      end
      ADDR_TIE: begin
        expected = exp_tie;
        compare_data("TIE", pkt.paddr, pkt.prdata, expected);
      end
      ADDR_TSR: begin
        // TSR[1:0] are hardware-set R/W1C (checked explicitly in testcase); verify Rsvd bits [7:2] == 0
        if (pkt.prdata[7:2] !== 6'b000000) begin
          err_cnt++;
          $display("%0t: [scoreboard] [ERROR] TSR reserved bits [7:2] non-zero! actual=8'h%02h (err_cnt=%0d)",
                   $time, pkt.prdata, err_cnt);
        end
        else begin
          $display("%0t: [scoreboard] TSR read OK: rdata=8'h%02h (Rsvd[7:2]==0)", $time, pkt.prdata);
        end
      end
      default: begin
        expected = 8'h00;
        compare_data("RESERVED", pkt.paddr, pkt.prdata, expected);
      end
    endcase
  endfunction

  function void compare_data(string reg_name, bit [7:0] addr, bit [7:0] actual, bit [7:0] expected);
    if (actual !== expected) begin
      err_cnt++;
      $display("%0t: [scoreboard] [ERROR] %s (addr=8'h%02h) MISMATCH! actual=8'h%02h expected=8'h%02h (err_cnt=%0d)",
               $time, reg_name, addr, actual, expected, err_cnt);
    end
    else begin
      $display("%0t: [scoreboard] %s (addr=8'h%02h) comparison MATCH: 8'h%02h",
               $time, reg_name, addr, actual);
    end
  endfunction

  function void report();
    $display("-----------------------------------------------------------");
    $display("%0t: [scoreboard] Summary: Total Checks = %0d, Scoreboard Errors = %0d",
             $time, chk_cnt, err_cnt);
    $display("%0t: [scoreboard] Functional Coverage:", $time);
    $display("    apb_cg      = %6.2f%%", apb_cg.get_inst_coverage());
    $display("    tcr_cg      = %6.2f%%", tcr_cg.get_inst_coverage());
    $display("    tdr_cg      = %6.2f%%", tdr_cg.get_inst_coverage());
    $display("    tie_cg      = %6.2f%%", tie_cg.get_inst_coverage());
    $display("    tsr_w1c_cg  = %6.2f%%", tsr_w1c_cg.get_inst_coverage());
    $display("    comb_run_cg = %6.2f%%", comb_run_cg.get_inst_coverage());
    $display("-----------------------------------------------------------");
  endfunction
endclass