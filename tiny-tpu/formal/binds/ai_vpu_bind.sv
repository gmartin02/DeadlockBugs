`timescale 1ns/1ps
`ifndef AI_VPU_BIND_SV
`define AI_VPU_BIND_SV

`include "../props/ai_vpu_props.sv"

bind vpu ai_vpu_deadlock_checker #(
  .DEADLOCK_WIN(32),
  .MAX_LAT_FWD(32),
  .MAX_LAT_TRANS(64),
  .MAX_LAT_BWD(32),
  .MAX_LAT_BIAS(16),
  .MAX_LAT_LR(16),
  .MAX_LAT_LOSS(32),
  .MAX_LAT_LRD(16)
) ai_vpu_deadlock_checker_i (
  .clk(clk),
  .rst(rst),
  .vpu_data_pathway(vpu_data_pathway),

  .vpu_valid_in_1(vpu_valid_in_1),
  .vpu_valid_in_2(vpu_valid_in_2),
  .vpu_valid_out_1(vpu_valid_out_1),
  .vpu_valid_out_2(vpu_valid_out_2),

  .bias_valid_1_in(bias_valid_1_in),
  .bias_valid_2_in(bias_valid_2_in),
  .bias_valid_1_out(bias_valid_1_out),
  .bias_valid_2_out(bias_valid_2_out),

  .b_to_lr_valid_in_1(b_to_lr_valid_in_1),
  .b_to_lr_valid_in_2(b_to_lr_valid_in_2),

  .lr_valid_1_in(lr_valid_1_in),
  .lr_valid_2_in(lr_valid_2_in),
  .lr_valid_1_out(lr_valid_1_out),
  .lr_valid_2_out(lr_valid_2_out),

  .lr_to_loss_valid_in_1(lr_to_loss_valid_in_1),
  .lr_to_loss_valid_in_2(lr_to_loss_valid_in_2),

  .loss_valid_1_in(loss_valid_1_in),
  .loss_valid_2_in(loss_valid_2_in),
  .loss_valid_1_out(loss_valid_1_out),
  .loss_valid_2_out(loss_valid_2_out),

  .loss_to_lrd_valid_in_1(loss_to_lrd_valid_in_1),
  .loss_to_lrd_valid_in_2(loss_to_lrd_valid_in_2),

  .lr_d_valid_1_in(lr_d_valid_1_in),
  .lr_d_valid_2_in(lr_d_valid_2_in),
  .lr_d_valid_1_out(lr_d_valid_1_out),
  .lr_d_valid_2_out(lr_d_valid_2_out),

  .last_H_data_1_out(last_H_data_1_out),
  .last_H_data_2_out(last_H_data_2_out)
);

`endif // AI_VPU_BIND_SV