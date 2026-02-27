module ub_props #(
  parameter int UNIFIED_BUFFER_WIDTH = 128,
  parameter int SYSTOLIC_ARRAY_WIDTH = 2
)(
  input logic clk,
  input logic rst,

  input logic [15:0] ub_wr_data_in [SYSTOLIC_ARRAY_WIDTH],
  input logic ub_wr_valid_in [SYSTOLIC_ARRAY_WIDTH],
  input logic [15:0] ub_wr_host_data_in [SYSTOLIC_ARRAY_WIDTH],
  input logic ub_wr_host_valid_in  [SYSTOLIC_ARRAY_WIDTH],

  input logic ub_rd_start_in,
  input logic ub_rd_transpose,
  input logic [8:0]  ub_ptr_select,
  input logic [15:0] ub_rd_addr_in,
  input logic [15:0] ub_rd_row_size,
  input logic [15:0] ub_rd_col_size,

  input logic [15:0] learning_rate_in,

  input logic [15:0] ub_rd_input_data_out_0,
  input logic [15:0] ub_rd_input_data_out_1,
  input logic ub_rd_input_valid_out_0,
  input logic ub_rd_input_valid_out_1,

  input logic [15:0] ub_rd_weight_data_out_0,
  input logic [15:0] ub_rd_weight_data_out_1,
  input logic ub_rd_weight_valid_out_0,
  input logic ub_rd_weight_valid_out_1,

  input logic [15:0] ub_rd_bias_data_out_0,
  input logic [15:0] ub_rd_bias_data_out_1,
  input logic [15:0] ub_rd_Y_data_out_0,
  input logic [15:0] ub_rd_Y_data_out_1,
  input logic [15:0] ub_rd_H_data_out_0,
  input logic [15:0] ub_rd_H_data_out_1,

  input logic [15:0] ub_rd_col_size_out,
  input logic ub_rd_col_size_valid_out,

  input logic [15:0] wr_ptr,
  input logic [15:0] rd_input_ptr,
  input logic [15:0] rd_input_time_counter,
  input logic [15:0] rd_input_row_size,
  input logic [15:0] rd_input_col_size
);

  //Give bouunds to memory addresses and ptr select to match the size of the memory 
  ASM_addr_bounds: assume property (@(posedge clk) disable iff (rst) ub_rd_addr_in < UNIFIED_BUFFER_WIDTH);
  ASM_ptr_select_in_range: assume property (@(posedge clk) disable iff (rst) ub_ptr_select <= 9'd6);

  //Command fields are knownn when start is asserted
  ASM_stable_command_fields: assume property (
    @(posedge clk) disable iff (rst) 
    (ub_rd_start_in |-> !$isunknown({ub_ptr_select, ub_rd_addr_in, ub_rd_row_size, ub_rd_col_size, ub_rd_transpose}))
  );
  
  //Keep col sizes within the width of the systolic array
  ASM_input_col_size: assume property (@(posedge clk) disable iff (rst) ub_rd_start_in |-> (ub_rd_col_size <= SYSTOLIC_ARRAY_WIDTH));
  
  //Check if wr_ptr can go beyond the size of the buffer
  AST_wr_ptr_bounds: assert property (@(posedge clk) disable iff (rst) wr_ptr < UNIFIED_BUFFER_WIDTH);

  //Sample assertion to verify connection, not important for verification
  AST_reset_fell: assert property (@(posedge clk) disable iff (rst) $fell(rst) |-> !rst);

  //Ensure that ptr_select only takes values programmed
  AST_ptr_select_in_range: assert property (@(posedge clk) disable iff (rst) ub_rd_start_in |-> (ub_ptr_select <= 9'd6));

  //Ensure that the address is within the width of the UB
  AST_addr_in_range_on_start: assert property (@(posedge clk) disable iff (rst) ub_rd_start_in |-> (ub_rd_addr_in < UNIFIED_BUFFER_WIDTH));

  //Make sure the pointer is defined on start
  AST_ptr_known_on_input_start: assert property (@(posedge clk) disable iff (rst) (ub_rd_start_in && (ub_ptr_select == 9'd0)) |-> !$isunknown(rd_input_ptr));

  logic any_write;
  int unsigned write_count;

  always_comb begin
    any_write    = 1'b0;
    write_count  = 0;
    for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) begin
      if (ub_wr_valid_in[i] || ub_wr_host_valid_in[i]) begin
        any_write = 1'b1;
        write_count++;
      end
    end
  end
  
  //If a write happens the first one must be in range
  AST_no_write_beyond_depth: assert property (@(posedge clk) disable iff (rst) any_write |-> wr_ptr < UNIFIED_BUFFER_WIDTH);

  //If multiple writes happen in the same cycle, last write must be in range
  AST_last_write_in_range: assert property (@(posedge clk) disable iff (rst) (write_count) != 0 |-> (wr_ptr + (write_count-1)) < UNIFIED_BUFFER_WIDTH);
  //No read when empty
  //AST_no_read_when_empty: assert property (@(posedge clk) disable iff (rst) ub_rd_start_in 

  AST_no_input_valid_idle: assert property (
     @(posedge clk) disable iff (rst)
     (rd_input_time_counter == '0 &&
      rd_input_row_size     == '0 &&
      rd_input_col_size     == '0)
     |-> (!ub_rd_input_valid_out_0 && !ub_rd_input_valid_out_1)
 );

endmodule
