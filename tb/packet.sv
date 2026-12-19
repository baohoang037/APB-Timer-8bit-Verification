// Register address definitions
localparam bit [7:0] ADDR_TCR = 8'h00;
localparam bit [7:0] ADDR_TSR = 8'h01;
localparam bit [7:0] ADDR_TDR = 8'h02;
localparam bit [7:0] ADDR_TIE = 8'h03;

class packet;
  // APB transaction fields
  rand bit        pwrite;    // 1: Write, 0: Read
  rand bit [7:0]  paddr;
  rand bit [7:0]  pwdata;
       bit [7:0]  prdata;

  // Observed status / control metadata
       bit        interrupt;
       bit        is_reset;  // 1: Reset notification packet (Monitor -> Scoreboard)
       time       timestamp;

  function new();
    this.pwrite    = 1'b0;
    this.paddr     = 8'h00;
    this.pwdata    = 8'h00;
    this.prdata    = 8'h00;
    this.interrupt = 1'b0;
    this.is_reset  = 1'b0;
    this.timestamp = 0;
  endfunction

  function packet clone();
    packet c = new();
    c.pwrite    = this.pwrite;
    c.paddr     = this.paddr;
    c.pwdata    = this.pwdata;
    c.prdata    = this.prdata;
    c.interrupt = this.interrupt;
    c.is_reset  = this.is_reset;
    c.timestamp = this.timestamp;
    return c;
  endfunction

  function string sprint();
    if (is_reset)
      return "RESET_EVENT";
    else
      return $sformatf("%s addr=8'h%02h wdata=8'h%02h rdata=8'h%02h int=%0b",
                       (pwrite ? "WRITE" : "READ "), paddr, pwdata, prdata, interrupt);
  endfunction
endclass
