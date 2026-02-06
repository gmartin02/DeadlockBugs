// ring_deadlock3.v
module ring_node_bug #(
  parameter integer ID = 0
)(
  input  wire clk,
  input  wire rst_n,

  // incoming grant/token from previous node
  input  wire grant_in,

  // local "want" (request to move token forward)
  input  wire want,

  // dependency that (BUG) creates circular wait: node only forwards if NEXT has grant
  input  wire next_has_grant,

  // outgoing grant/token to next node
  output reg  grant_out
);

  // BUGGY forwarding rule:
  // forward only if:
  //  - I want to forward (want)
  //  - I currently have grant_in
  //  - AND next_has_grant is already high  <-- circular dependency
  //
  // This breaks token rings because the whole ring can require "someone else already has it".
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      grant_out <= 1'b0; // important: start empty -> deadlock stable point
    end else begin
      grant_out <= want && grant_in && next_has_grant; //DEADLOCK BUG HERE
    end
  end

endmodule

module ring_deadlock3_top (
  input wire clk,
  input wire rst_n
);
  // For formal demo, keep wants high to force “progress expected”
  wire wantA = 1'b1;
  wire wantB = 1'b1;
  wire wantC = 1'b1;

  // Grants on the ring edges
  wire gA_in, gA_out;
  wire gB_in, gB_out;
  wire gC_in, gC_out;

  // Connect ring: A->B->C->A
  assign gA_in = gC_out;
  assign gB_in = gA_out;
  assign gC_in = gB_out;

  // "next_has_grant" is simply the next node's incoming grant (or outgoing—either works).
  // We'll use next node's INCOMING for clarity:
  wire nextA_has_grant = gB_in; // A depends on whether B "has grant coming in"
  wire nextB_has_grant = gC_in; // B depends on C
  wire nextC_has_grant = gA_in; // C depends on A

  ring_node_bug #(.ID(0)) uA (
    .clk(clk),
    .rst_n(rst_n),
    .grant_in(gA_in),
    .want(wantA),
    .next_has_grant(nextA_has_grant),
    .grant_out(gA_out)
  );

  ring_node_bug #(.ID(1)) uB (
    .clk(clk),
    .rst_n(rst_n),
    .grant_in(gB_in),
    .want(wantB),
    .next_has_grant(nextB_has_grant),
    .grant_out(gB_out)
  );

  ring_node_bug #(.ID(2)) uC (
    .clk(clk),
    .rst_n(rst_n),
    .grant_in(gC_in),
    .want(wantC),
    .next_has_grant(nextC_has_grant),
    .grant_out(gC_out)
  );

  // Expose for bind via hierarchical refs:
  // wantA/wantB/wantC and gA_out/gB_out/gC_out are visible here.

endmodule
