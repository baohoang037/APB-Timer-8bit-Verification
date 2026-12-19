class monitor;
  virtual dut_if    vif;
  mailbox #(packet) m2s_mb;

  function new(virtual dut_if vif, mailbox #(packet) m2s_mb);
    this.vif    = vif;
    this.m2s_mb = m2s_mb;
  endfunction

  task run();
    fork
      // Thread 1: Capture completed APB transfers
      forever begin
        @(posedge vif.pclk);
        if (vif.presetn === 1'b1 &&
            vif.psel    === 1'b1 &&
            vif.penable === 1'b1 &&
            vif.pready  === 1'b1) begin
          packet pkt = new();
          pkt.is_reset  = 1'b0;
          pkt.pwrite    = vif.pwrite;
          pkt.paddr     = vif.paddr;
          pkt.pwdata    = vif.pwdata;
          pkt.prdata    = vif.prdata;
          pkt.interrupt = vif.interrupt;
          pkt.timestamp = $time;
          $display("%0t: [monitor] Captured APB %s, sent to scoreboard",
                   $time, pkt.sprint());
          m2s_mb.put(pkt);
        end
      end

      // Thread 2: Capture on-the-fly reset assertion
      forever begin
        @(negedge vif.presetn);
        begin
          packet rst_pkt = new();
          rst_pkt.is_reset  = 1'b1;
          rst_pkt.timestamp = $time;
          $display("%0t: [monitor] Detected presetn=0, sent reset notification to scoreboard", $time);
          m2s_mb.put(rst_pkt);
        end
      end
    join
  endtask
endclass
