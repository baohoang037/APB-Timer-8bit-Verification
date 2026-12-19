class stimulus;
  mailbox #(packet) s2d_mb;

  function new(mailbox #(packet) s2d_mb);
    this.s2d_mb = s2d_mb;
  endfunction

  // Send a single packet to driver (keep handle so Read task receives prdata)
  task send_pkt(packet pkt);
    $display("%0t: [stimulus] Sent packet to driver (%s addr=8'h%02h wdata=8'h%02h)",
             $time, (pkt.pwrite ? "WRITE" : "READ "), pkt.paddr, pkt.pwdata);
    s2d_mb.put(pkt);
  endtask
endclass
