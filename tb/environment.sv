class environment;
  virtual dut_if    vif;
  mailbox #(packet) s2d_mb;
  mailbox #(packet) m2s_mb;

  stimulus          stim;
  driver            drv;
  monitor           mon;
  scoreboard        scb;

  function new(virtual dut_if vif);
    this.vif = vif;
  endfunction

  function void build();
    $display("%0t: [environment] build", $time);
    s2d_mb = new();
    m2s_mb = new();
    stim   = new(s2d_mb);
    drv    = new(vif, s2d_mb);
    mon    = new(vif, m2s_mb);
    scb    = new(m2s_mb);
  endfunction

  task run();
    $display("%0t: [environment] run", $time);
    fork
      drv.run();
      mon.run();
      scb.run();
    join_none
  endtask
endclass
