class driver;
  virtual dut_if    vif;
  mailbox #(packet) s2d_mb;
  event             xfer_done;

  function new(virtual dut_if vif, mailbox #(packet) s2d_mb);
    this.vif    = vif;
    this.s2d_mb = s2d_mb;
  endfunction

  task run();
    packet pkt;

    // Initialize APB master signals to IDLE
    vif.psel    = 1'b0;
    vif.penable = 1'b0;
    vif.pwrite  = 1'b0;
    vif.paddr   = 8'h00;
    vif.pwdata  = 8'h00;

    wait (vif.presetn === 1'b1);
    @(posedge vif.pclk);

    forever begin
      if (s2d_mb.num() == 0) begin
        s2d_mb.get(pkt);
        @(posedge vif.pclk);
      end
      else begin
        s2d_mb.get(pkt);
      end

      // Guard if reset occurs before starting transfer
      if (vif.presetn !== 1'b1) begin
        vif.psel    <= 1'b0;
        vif.penable <= 1'b0;
        wait (vif.presetn === 1'b1);
        @(posedge vif.pclk);
      end

      $display("%0t: [driver] Get packet from stimulus (%s addr=8'h%02h wdata=8'h%02h)",
               $time, (pkt.pwrite ? "WRITE" : "READ "), pkt.paddr, pkt.pwdata);

      // Phase 1: APB Setup phase
      vif.psel    <= 1'b1;
      vif.penable <= 1'b0;
      vif.pwrite  <= pkt.pwrite;
      vif.paddr   <= pkt.paddr;
      vif.pwdata  <= pkt.pwdata;

      // Phase 2: APB Access phase
      @(posedge vif.pclk);
      vif.penable <= 1'b1;

      // Wait until transfer completes (pready == 1 at posedge pclk)
      do begin
        @(posedge vif.pclk);
      end while (vif.pready !== 1'b1 && vif.presetn === 1'b1);

      if (pkt.pwrite == 1'b0) begin
        pkt.prdata = vif.prdata;
        $display("%0t: [driver] APB READ completed addr=8'h%02h rdata=8'h%02h",
                 $time, pkt.paddr, pkt.prdata);
      end
      else begin
        $display("%0t: [driver] APB WRITE completed addr=8'h%02h wdata=8'h%02h",
                 $time, pkt.paddr, pkt.pwdata);
      end

      // Return bus to IDLE for 1 full pclk cycle (matches Spec waveform)
      vif.psel    <= 1'b0;
      vif.penable <= 1'b0;

      // Handshake back to base_test Write/Read task
      -> xfer_done;
      @(posedge vif.pclk);
    end
  endtask
endclass