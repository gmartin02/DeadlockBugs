bind vpu vpu_pulse_props fv_inst (
  .clk(clk),
  .rst(rst),
  .vpu_data_pathway(vpu_data_pathway),

  // Inputs from systolic array
  .vpu_data_in_1(vpu_data_in_1),
  .vpu_data_in_2(vpu_data_in_2),
  .vpu_valid_in_1(vpu_valid_in_1),
  .vpu_valid_in_2(vpu_valid_in_2),

  // Inputs from UB
  .bias_scalar_in_1(bias_scalar_in_1),
  .bias_scalar_in_2(bias_scalar_in_2),
  .lr_leak_factor_in(lr_leak_factor_in),
  .Y_in_1(Y_in_1),
  .Y_in_2(Y_in_2),
  .inv_batch_size_times_two_in(inv_batch_size_times_two_in),
  .H_in_1(H_in_1),
  .H_in_2(H_in_2),

  // Outputs to UB
  .vpu_data_out_1(vpu_data_out_1),
  .vpu_data_out_2(vpu_data_out_2),
  .vpu_valid_out_1(vpu_valid_out_1),
  .vpu_valid_out_2(vpu_valid_out_2),

  // Internal signals
  .bias_data_1_in(bias_data_1_in),
  .bias_valid_1_in(bias_valid_1_in),
  .bias_data_2_in(bias_data_2_in),
  .bias_valid_2_in(bias_valid_2_in),
  .bias_z_data_out_1(bias_z_data_out_1),
  .bias_valid_1_out(bias_valid_1_out),
  .bias_z_data_out_2(bias_z_data_out_2),
  .bias_valid_2_out(bias_valid_2_out),

  .b_to_lr_data_in_1(b_to_lr_data_in_1),
  .b_to_lr_valid_in_1(b_to_lr_valid_in_1),
  .b_to_lr_data_in_2(b_to_lr_data_in_2),
  .b_to_lr_valid_in_2(b_to_lr_valid_in_2),

  .lr_data_1_in(lr_data_1_in),
  .lr_valid_1_in(lr_valid_1_in),
  .lr_data_2_in(lr_data_2_in),
  .lr_valid_2_in(lr_valid_2_in),
  .lr_data_1_out(lr_data_1_out),
  .lr_valid_1_out(lr_valid_1_out),
  .lr_data_2_out(lr_data_2_out),
  .lr_valid_2_out(lr_valid_2_out),

  .lr_to_loss_data_in_1(lr_to_loss_data_in_1),
  .lr_to_loss_valid_in_1(lr_to_loss_valid_in_1),
  .lr_to_loss_data_in_2(lr_to_loss_data_in_2),
  .lr_to_loss_valid_in_2(lr_to_loss_valid_in_2),

  .loss_data_1_in(loss_data_1_in),
  .loss_valid_1_in(loss_valid_1_in),
  .loss_data_2_in(loss_data_2_in),
  .loss_valid_2_in(loss_valid_2_in),
  .loss_data_1_out(loss_data_1_out),
  .loss_valid_1_out(loss_valid_1_out),
  .loss_data_2_out(loss_data_2_out),
  .loss_valid_2_out(loss_valid_2_out),

  .loss_to_lrd_data_in_1(loss_to_lrd_data_in_1),
  .loss_to_lrd_valid_in_1(loss_to_lrd_valid_in_1),
  .loss_to_lrd_data_in_2(loss_to_lrd_data_in_2),
  .loss_to_lrd_valid_in_2(loss_to_lrd_valid_in_2),

  .lr_d_data_1_in(lr_d_data_1_in),
  .lr_d_valid_1_in(lr_d_valid_1_in),
  .lr_d_data_2_in(lr_d_data_2_in),
  .lr_d_valid_2_in(lr_d_valid_2_in),
  .lr_d_data_1_out(lr_d_data_1_out),
  .lr_d_valid_1_out(lr_d_valid_1_out),
  .lr_d_data_2_out(lr_d_data_2_out),
  .lr_d_valid_2_out(lr_d_valid_2_out),
  .lr_d_H_in_1(lr_d_H_in_1),
  .lr_d_H_in_2(lr_d_H_in_2),

  .last_H_data_1_in(last_H_data_1_in),
  .last_H_data_2_in(last_H_data_2_in),
  .last_H_data_1_out(last_H_data_1_out),
  .last_H_data_2_out(last_H_data_2_out)
);