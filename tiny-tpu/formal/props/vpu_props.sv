module vpu_props (
  input logic clk,
  input logic rst,
  input logic [3:0] vpu_data_pathway,

  // Inputs from systolic array
  input logic signed [15:0] vpu_data_in_1,
  input logic signed [15:0] vpu_data_in_2,
  input logic vpu_valid_in_1,
  input logic vpu_valid_in_2,

  // Inputs from UB
  input logic signed [15:0] bias_scalar_in_1,
  input logic signed [15:0] bias_scalar_in_2,
  input logic signed [15:0] lr_leak_factor_in,
  input logic signed [15:0] Y_in_1,
  input logic signed [15:0] Y_in_2,
  input logic signed [15:0] inv_batch_size_times_two_in,
  input logic signed [15:0] H_in_1,
  input logic signed [15:0] H_in_2,

  // Outputs to UB
  input logic signed [15:0] vpu_data_out_1,
  input logic signed [15:0] vpu_data_out_2,
  input logic vpu_valid_out_1,
  input logic vpu_valid_out_2,

  // Internal signals (optional sanity checks can use these)
  // bias
  input logic [15:0] bias_data_1_in,
  input logic bias_valid_1_in,
  input logic [15:0] bias_data_2_in,
  input logic bias_valid_2_in,
  input logic [15:0] bias_z_data_out_1,
  input logic bias_valid_1_out,
  input logic [15:0] bias_z_data_out_2,
  input logic bias_valid_2_out,

  // bias to lr intermediate values
  input logic [15:0] b_to_lr_data_in_1,
  input logic b_to_lr_valid_in_1,
  input logic [15:0] b_to_lr_data_in_2,
  input logic b_to_lr_valid_in_2,

  // lr
  input logic [15:0] lr_data_1_in,
  input logic lr_valid_1_in,
  input logic [15:0] lr_data_2_in,
  input logic lr_valid_2_in,
  input logic [15:0] lr_data_1_out,
  input logic lr_valid_1_out,
  input logic [15:0] lr_data_2_out,
  input logic lr_valid_2_out,

  // lr to loss intermediate values
  input logic [15:0] lr_to_loss_data_in_1,
  input logic lr_to_loss_valid_in_1,
  input logic [15:0] lr_to_loss_data_in_2,
  input logic lr_to_loss_valid_in_2,

  // loss
  input logic [15:0] loss_data_1_in,
  input logic loss_valid_1_in,
  input logic [15:0] loss_data_2_in,
  input logic loss_valid_2_in,
  input logic [15:0] loss_data_1_out,
  input logic loss_valid_1_out,
  input logic [15:0] loss_data_2_out,
  input logic loss_valid_2_out,

  // loss to lrd intermediate values
  input logic [15:0] loss_to_lrd_data_in_1,
  input logic loss_to_lrd_valid_in_1,
  input logic [15:0] loss_to_lrd_data_in_2,
  input logic loss_to_lrd_valid_in_2,

  // lr_d
  input logic [15:0] lr_d_data_1_in,
  input logic lr_d_valid_1_in,
  input logic [15:0] lr_d_data_2_in,
  input logic lr_d_valid_2_in,
  input logic [15:0] lr_d_data_1_out,
  input logic lr_d_valid_1_out,
  input logic [15:0] lr_d_data_2_out,
  input logic lr_d_valid_2_out,
  input logic [15:0] lr_d_H_in_1,
  input logic [15:0] lr_d_H_in_2,

  // temp 'last H matrix' cache
  input logic [15:0] last_H_data_1_in,
  input logic [15:0] last_H_data_2_in,
  input logic [15:0] last_H_data_1_out,
  input logic [15:0] last_H_data_2_out
);

  // Tunables
  localparam int MAXLAT           = 128; // global bounded liveness

  // Helper code to calculate how many inputs are being calculated
  int signed inflight_1, inflight_2;
  int signed inflight_1_n, inflight_2_n;

  always @(*) begin
    inflight_1_n = inflight_1 + (vpu_valid_in_1  ? 1 : 0) - (vpu_valid_out_1 ? 1 : 0);
    inflight_2_n = inflight_2 + (vpu_valid_in_2  ? 1 : 0) - (vpu_valid_out_2 ? 1 : 0);
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      inflight_1 <= 0;
      inflight_2 <= 0;
    end else begin
      inflight_1 <= inflight_1_n;
      inflight_2 <= inflight_2_n;
    end
  end

  // Assumptions for valid pathaways
  ASM_valid_data_pathways: assume property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway == 4'b0000) ||
    (vpu_data_pathway == 4'b1100) ||
    (vpu_data_pathway == 4'b1111) ||
    (vpu_data_pathway == 4'b0001)
  );

  ASM_mode_changes_only_when_inputs_idle: assume property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway != $past(vpu_data_pathway)) |-> (!vpu_valid_in_1 && !vpu_valid_in_2) ##1 (!vpu_valid_in_1 && !vpu_valid_in_2)
  );

  ASM_mode_changes_only_when_empty: assume property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway != $past(vpu_data_pathway)) |-> ((inflight_1 + inflight_2) == 0)
  );

  // Check to see if there are any valid out signals without a valid in
  AST_no_underflow_1: assert property (@(posedge clk) disable iff (rst)
    inflight_1_n >= 0
  );

  AST_no_underflow_2: assert property (@(posedge clk) disable iff (rst)
    inflight_2_n >= 0
  );

  // Helper code to tell us what the mode is while there are calulations being performed
  logic [3:0] mode_latched;
  always @(posedge clk or posedge rst) begin
    if (rst) mode_latched <= 4'b0000;
    else if ((inflight_1_n + inflight_2_n) == 0) mode_latched <= vpu_data_pathway;
  end
  
  // Keep the mode stable while there are calulcations being done
  ASM_mode_stable_while_busy: assume property (@(posedge clk) disable iff (rst)
    ((inflight_1_n + inflight_2_n) != 0) |-> (vpu_data_pathway == mode_latched)
  );

  // Deadlock liveness assertions
  AST_no_deadlock_1: assert property (@(posedge clk) disable iff (rst)
    (inflight_1_n != 0) |-> ##[0:MAXLAT] vpu_valid_out_1
  );

  AST_no_deadlock_2: assert property (@(posedge clk) disable iff (rst)
    (inflight_2_n != 0) |-> ##[0:MAXLAT] vpu_valid_out_2
  );

  // If data enters in a mode, it must eventually produce an output beat on same lane
  AST_eventual_service_1: assert property (@(posedge clk) disable iff (rst)
    (vpu_valid_in_1 && (vpu_data_pathway != 4'b0000)) |-> ##[0:MAXLAT] vpu_valid_out_1
  );
  AST_eventual_service_2: assert property (@(posedge clk) disable iff (rst)
    (vpu_valid_in_2 && (vpu_data_pathway != 4'b0000)) |-> ##[0:MAXLAT] vpu_valid_out_2
  );
  
  AST_drain_after_stop_and_quiet_1: assert property (@(posedge clk) disable iff (rst)
    ($past(vpu_valid_in_1) && !vpu_valid_in_1) ##0 (!vpu_valid_in_1[*MAXLAT])
    |-> ##[0:MAXLAT] (inflight_1 == 0)
  );
  // In bypass mode out mirrors in
  AST_bypass_when_0000: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway == 4'b0000) |-> (
      (vpu_valid_out_1 == vpu_valid_in_1) &&
      (vpu_valid_out_2 == vpu_valid_in_2) &&
      (vpu_data_out_1  == vpu_data_in_1) &&
      (vpu_data_out_2  == vpu_data_in_2)
    )
  );

  // Initial assertion to ensure connection
  AST_bias_gets_valid_when_enabled_1: assert property (@(posedge clk) disable iff (rst)
    vpu_data_pathway[3] |-> (bias_valid_1_in == vpu_valid_in_1)
  );

  // Covers
  COV_fwd_pass: cover property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway ==4'b1100) ##1 (vpu_valid_in_1 || vpu_valid_in_2)
  );


endmodule