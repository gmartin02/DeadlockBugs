bind tpu tpu_props #(.W(SYSTOLIC_ARRAY_WIDTH)) props_i (
  .clk(clk),
  .rst(rst),
  .vpu_data_out_1(vpu_data_out_1),
  .vpu_data_out_2(vpu_data_out_2),
  .vpu_valid_out_1(vpu_valid_out_1),
  .vpu_valid_out_2(vpu_valid_out_2),
  .ub_wr_data_in(ub_wr_data_in),
  .ub_wr_valid_in(ub_wr_valid_in)
);
