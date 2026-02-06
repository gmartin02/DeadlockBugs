// ring_deadlock3_props.sv
module ring_deadlock3_props;

  // Bind into ring_deadlock3_top
  wire clk   = ring_deadlock3_top.clk;
  wire rst_n = ring_deadlock3_top.rst_n;

  wire wantA = ring_deadlock3_top.wantA;
  wire wantB = ring_deadlock3_top.wantB;
  wire wantC = ring_deadlock3_top.wantC;

  wire gA = ring_deadlock3_top.gA_out;
  wire gB = ring_deadlock3_top.gB_out;
  wire gC = ring_deadlock3_top.gC_out;

  // ---------------------------------------------------------------------------
  // Reset modeling WITHOUT $initstate (works in Jasper flows that don't support it)
  // ---------------------------------------------------------------------------

  // Track that we've seen reset asserted at least once
  reg seen_reset_low;

  always @(posedge clk) begin
    if (!rst_n) seen_reset_low <= 1'b1;
  end

  // Before we've ever seen reset low, force reset to be low.
  // This prevents Jasper from choosing rst_n=1 forever.
  assume_reset_starts_low: assume property (@(posedge clk)
    (!seen_reset_low) |-> (!rst_n)
  );

  // Once reset is low, require it to deassert within a small bound.
  // (Bounded is more solver-friendly; adjust 1:5 if you want.)
  assume_reset_deasserts: assume property (@(posedge clk)
    (seen_reset_low && !rst_n) |-> ##[1:5] rst_n
  );

  // After deassertion, keep it high forever.
  assume_reset_stays_high: assume property (@(posedge clk)
    (seen_reset_low && rst_n) |=> rst_n
  );

  // Optional sanity covers (helpful in wave/debug)
  cover_reset_low_seen: cover property (@(posedge clk) !rst_n);
  cover_reset_release:  cover property (@(posedge clk) seen_reset_low && $rose(rst_n));

  // ---------------------------------------------------------------------------
  // Assumption: after reset, all nodes continuously want to move/participate
  // ---------------------------------------------------------------------------
  property a_wants_high;
    @(posedge clk) disable iff (!rst_n)
      1'b1 |-> (wantA && wantB && wantC);
  endproperty
  assume_wants_high: assume property (a_wants_high);

  // ---------------------------------------------------------------------------
  // Progress event: any grant asserted
  // ---------------------------------------------------------------------------
  sequence any_grant;
    gA || gB || gC;
  endsequence

  // LIVENESS: if everyone wants progress, eventually some grant should show up.
  // This FAILS on the buggy ring (deadlock).
  property p_eventually_any_grant;
    @(posedge clk) disable iff (!rst_n)
      (wantA && wantB && wantC) |-> ##[0:$] any_grant;
  endproperty
  assert_eventually_any_grant: assert property (p_eventually_any_grant);

  // A very explicit deadlock cover: after reset, grants stay 0 for 12 cycles
  property c_stuck_all_zero_12;
    @(posedge clk) disable iff (!rst_n)
      (!gA && !gB && !gC) ##1 (!gA && !gB && !gC)[*12];
  endproperty
  cover_stuck: cover property (c_stuck_all_zero_12);

endmodule
