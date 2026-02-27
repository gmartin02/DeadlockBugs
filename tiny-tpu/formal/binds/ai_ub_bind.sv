// ai_ub_bind.sv 

bind unified_buffer ai_ub_props #(
  .UNIFIED_BUFFER_WIDTH(UNIFIED_BUFFER_WIDTH),
  .SYSTOLIC_ARRAY_WIDTH(SYSTOLIC_ARRAY_WIDTH),
  .DEADLOCK_BOUND(32),
  .MAX_XFER_CYCLES(256),
  .GD_DONE_BOUND(16)
) ub_deadlock_formal_i (
  .clk(clk),
  .rst(rst),

  .ub_rd_start_in(ub_rd_start_in),
  .ub_rd_transpose(ub_rd_transpose),
  .ub_ptr_select(ub_ptr_select),
  .ub_rd_addr_in(ub_rd_addr_in),
  .ub_rd_row_size(ub_rd_row_size),
  .ub_rd_col_size(ub_rd_col_size),

  .ub_wr_data_in(ub_wr_data_in),
  .ub_wr_valid_in(ub_wr_valid_in),
  .ub_wr_host_data_in(ub_wr_host_data_in),
  .ub_wr_host_valid_in(ub_wr_host_valid_in),

  // array outputs inside the UB exist as unpacked arrays
  .ub_rd_input_data_out(ub_rd_input_data_out),
  .ub_rd_input_valid_out(ub_rd_input_valid_out),
  .ub_rd_weight_data_out(ub_rd_weight_data_out),
  .ub_rd_weight_valid_out(ub_rd_weight_valid_out),
  .ub_rd_bias_data_out(ub_rd_bias_data_out),
  .ub_rd_Y_data_out(ub_rd_Y_data_out),
  .ub_rd_H_data_out(ub_rd_H_data_out),

  .ub_rd_col_size_out(ub_rd_col_size_out),
  .ub_rd_col_size_valid_out(ub_rd_col_size_valid_out),

  // internal regs
  .wr_ptr(wr_ptr),

  .rd_input_ptr(rd_input_ptr),
  .rd_input_row_size(rd_input_row_size),
  .rd_input_col_size(rd_input_col_size),
  .rd_input_time_counter(rd_input_time_counter),
  .rd_input_transpose(rd_input_transpose),

  .rd_weight_ptr(rd_weight_ptr),
  .rd_weight_row_size(rd_weight_row_size),
  .rd_weight_col_size(rd_weight_col_size),
  .rd_weight_time_counter(rd_weight_time_counter),
  .rd_weight_transpose(rd_weight_transpose),
  .rd_weight_skip_size(rd_weight_skip_size),

  .rd_bias_ptr(rd_bias_ptr),
  .rd_bias_row_size(rd_bias_row_size),
  .rd_bias_col_size(rd_bias_col_size),
  .rd_bias_time_counter(rd_bias_time_counter),

  .rd_Y_ptr(rd_Y_ptr),
  .rd_Y_row_size(rd_Y_row_size),
  .rd_Y_col_size(rd_Y_col_size),
  .rd_Y_time_counter(rd_Y_time_counter),

  .rd_H_ptr(rd_H_ptr),
  .rd_H_row_size(rd_H_row_size),
  .rd_H_col_size(rd_H_col_size),
  .rd_H_time_counter(rd_H_time_counter),

  .rd_grad_bias_ptr(rd_grad_bias_ptr),
  .rd_grad_bias_row_size(rd_grad_bias_row_size),
  .rd_grad_bias_col_size(rd_grad_bias_col_size),
  .rd_grad_bias_time_counter(rd_grad_bias_time_counter),

  .rd_grad_weight_ptr(rd_grad_weight_ptr),
  .rd_grad_weight_row_size(rd_grad_weight_row_size),
  .rd_grad_weight_col_size(rd_grad_weight_col_size),
  .rd_grad_weight_time_counter(rd_grad_weight_time_counter),

  .value_old_in(value_old_in),
  .grad_descent_valid_in(grad_descent_valid_in),
  .value_updated_out(value_updated_out),
  .grad_descent_done_out(grad_descent_done_out),
  .grad_descent_ptr(grad_descent_ptr),
  .grad_bias_or_weight(grad_bias_or_weight)
);
