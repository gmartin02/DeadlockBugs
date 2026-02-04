module tpu_props #(parameter int W=2) (
  input logic clk,
  input logic rst,

  // tap the top-level/internal signals you care about (see bind section)
  input logic [15:0] vpu_data_out_1,
  input logic [15:0] vpu_data_out_2,
  input logic        vpu_valid_out_1,
  input logic        vpu_valid_out_2,
  input logic [15:0] ub_wr_data_in [0:W-1],
  input logic        ub_wr_valid_in[0:W-1]
);

  // These are pure combinational assigns in your RTL, so they should prove instantly
  a_wr_data0_matches:  assert property (@(posedge clk) disable iff (rst)
    ub_wr_data_in[0] == vpu_data_out_1
  );

  a_wr_data1_matches:  assert property (@(posedge clk) disable iff (rst)
    ub_wr_data_in[1] == vpu_data_out_2
  );

  a_wr_valid0_matches: assert property (@(posedge clk) disable iff (rst)
    ub_wr_valid_in[0] == vpu_valid_out_1
  );

  a_wr_valid1_matches: assert property (@(posedge clk) disable iff (rst)
    ub_wr_valid_in[1] == vpu_valid_out_2
  );

endmodule
