// ai_ub_props.sv (Jasper-friendly: NO $past() anywhere)
// Labeled properties for easier debug in Jasper (unique, searchable names)
//
// Fixes:
// - Eliminates $past() entirely (Jasper "not sensitive to clock" goes away)
// - No property instance used inside sequences
// - Progress is detected by comparing against explicitly-registered previous values
//
// NOTE: This checker assumes it is bound into unified_buffer so it can see internals.
`timescale 1ns/1ps

module ai_ub_props #(
  parameter int UNIFIED_BUFFER_WIDTH   = 128,
  parameter int SYSTOLIC_ARRAY_WIDTH   = 2,
  parameter int DEADLOCK_BOUND         = 32,
  parameter int MAX_XFER_CYCLES        = 256,
  parameter int GD_DONE_BOUND          = 16
)(
  input  logic clk,
  input  logic rst,

  // ====== UB command interface (inputs) ======
  input  logic        ub_rd_start_in,
  input  logic        ub_rd_transpose,
  input  logic [8:0]  ub_ptr_select,
  input  logic [15:0] ub_rd_addr_in,
  input  logic [15:0] ub_rd_row_size,
  input  logic [15:0] ub_rd_col_size,

  input  logic [15:0] ub_wr_data_in [SYSTOLIC_ARRAY_WIDTH],
  input  logic        ub_wr_valid_in [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] ub_wr_host_data_in [SYSTOLIC_ARRAY_WIDTH],
  input  logic        ub_wr_host_valid_in [SYSTOLIC_ARRAY_WIDTH],

  // ====== UB observable outputs ======
  input  logic [15:0] ub_rd_input_data_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic        ub_rd_input_valid_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] ub_rd_weight_data_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic        ub_rd_weight_valid_out [SYSTOLIC_ARRAY_WIDTH],

  input  logic [15:0] ub_rd_bias_data_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] ub_rd_Y_data_out    [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] ub_rd_H_data_out    [SYSTOLIC_ARRAY_WIDTH],

  input  logic [15:0] ub_rd_col_size_out,
  input  logic        ub_rd_col_size_valid_out,

  // ====== INTERNALS (bind these) ======
  input  logic [15:0] wr_ptr,

  input  logic [15:0] rd_input_ptr,
  input  logic [15:0] rd_input_row_size,
  input  logic [15:0] rd_input_col_size,
  input  logic [15:0] rd_input_time_counter,
  input  logic        rd_input_transpose,

  input  logic signed [15:0] rd_weight_ptr,
  input  logic [15:0]        rd_weight_row_size,
  input  logic [15:0]        rd_weight_col_size,
  input  logic [15:0]        rd_weight_time_counter,
  input  logic               rd_weight_transpose,
  input  logic [15:0]        rd_weight_skip_size,

  input  logic [15:0] rd_bias_ptr,
  input  logic [15:0] rd_bias_row_size,
  input  logic [15:0] rd_bias_col_size,
  input  logic [15:0] rd_bias_time_counter,

  input  logic [15:0] rd_Y_ptr,
  input  logic [15:0] rd_Y_row_size,
  input  logic [15:0] rd_Y_col_size,
  input  logic [15:0] rd_Y_time_counter,

  input  logic [15:0] rd_H_ptr,
  input  logic [15:0] rd_H_row_size,
  input  logic [15:0] rd_H_col_size,
  input  logic [15:0] rd_H_time_counter,

  input  logic [15:0] rd_grad_bias_ptr,
  input  logic [15:0] rd_grad_bias_row_size,
  input  logic [15:0] rd_grad_bias_col_size,
  input  logic [15:0] rd_grad_bias_time_counter,

  input  logic [15:0] rd_grad_weight_ptr,
  input  logic [15:0] rd_grad_weight_row_size,
  input  logic [15:0] rd_grad_weight_col_size,
  input  logic [15:0] rd_grad_weight_time_counter,

  input  logic [15:0] value_old_in [SYSTOLIC_ARRAY_WIDTH],
  input  logic        grad_descent_valid_in [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] value_updated_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic        grad_descent_done_out [SYSTOLIC_ARRAY_WIDTH],
  input  logic [15:0] grad_descent_ptr,
  input  logic        grad_bias_or_weight
);

  // ------------------------------------------------------------
  // Helpers (no $past)
  // ------------------------------------------------------------
  function automatic logic any1(input logic a [SYSTOLIC_ARRAY_WIDTH]);
    logic t;
    t = 1'b0;
    for (int k = 0; k < SYSTOLIC_ARRAY_WIDTH; k++) t |= a[k];
    return t;
  endfunction

  function automatic logic any_write;
    logic t;
    t = 1'b0;
    for (int k = 0; k < SYSTOLIC_ARRAY_WIDTH; k++) begin
      t |= ub_wr_valid_in[k] | ub_wr_host_valid_in[k];
    end
    return t;
  endfunction

  // ------------------------------------------------------------
  // Active flags
  // ------------------------------------------------------------
  logic input_active, weight_active, bias_active, y_active, h_active, gb_active, gw_active;

  always_comb begin
    input_active  = (rd_input_row_size  != 0) || (rd_input_col_size  != 0);
    weight_active = (rd_weight_row_size != 0) || (rd_weight_col_size != 0);
    bias_active   = (rd_bias_row_size   != 0) || (rd_bias_col_size   != 0);
    y_active      = (rd_Y_row_size      != 0) || (rd_Y_col_size      != 0);
    h_active      = (rd_H_row_size      != 0) || (rd_H_col_size      != 0);
    gb_active     = (rd_grad_bias_row_size   != 0) || (rd_grad_bias_col_size   != 0);
    gw_active     = (rd_grad_weight_row_size != 0) || (rd_grad_weight_col_size != 0);
  end

  // ------------------------------------------------------------
  // Previous-sample registers (replace $past)
  // ------------------------------------------------------------
  logic [15:0]        wr_ptr_q;

  logic [15:0]        rd_input_ptr_q, rd_input_time_counter_q;

  logic signed [15:0] rd_weight_ptr_q;
  logic [15:0]        rd_weight_time_counter_q;
  logic               ub_rd_col_size_valid_out_q;
  logic [15:0]        ub_rd_col_size_out_q;

  logic [15:0]        rd_bias_ptr_q, rd_bias_time_counter_q;
  logic [15:0]        ub_rd_bias_data_out_q [SYSTOLIC_ARRAY_WIDTH];

  logic [15:0]        rd_Y_ptr_q, rd_Y_time_counter_q;
  logic [15:0]        ub_rd_Y_data_out_q [SYSTOLIC_ARRAY_WIDTH];

  logic [15:0]        rd_H_ptr_q, rd_H_time_counter_q;
  logic [15:0]        ub_rd_H_data_out_q [SYSTOLIC_ARRAY_WIDTH];

  logic [15:0]        rd_grad_bias_time_counter_q;
  logic [15:0]        rd_grad_weight_time_counter_q;
  logic [15:0]        grad_descent_ptr_q;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      wr_ptr_q <= '0;

      rd_input_ptr_q          <= '0;
      rd_input_time_counter_q <= '0;

      rd_weight_ptr_q          <= '0;
      rd_weight_time_counter_q <= '0;
      ub_rd_col_size_valid_out_q <= 1'b0;
      ub_rd_col_size_out_q       <= '0;

      rd_bias_ptr_q          <= '0;
      rd_bias_time_counter_q <= '0;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_bias_data_out_q[i] <= '0;

      rd_Y_ptr_q          <= '0;
      rd_Y_time_counter_q <= '0;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_Y_data_out_q[i] <= '0;

      rd_H_ptr_q          <= '0;
      rd_H_time_counter_q <= '0;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_H_data_out_q[i] <= '0;

      rd_grad_bias_time_counter_q   <= '0;
      rd_grad_weight_time_counter_q <= '0;
      grad_descent_ptr_q            <= '0;
    end else begin
      wr_ptr_q <= wr_ptr;

      rd_input_ptr_q          <= rd_input_ptr;
      rd_input_time_counter_q <= rd_input_time_counter;

      rd_weight_ptr_q          <= rd_weight_ptr;
      rd_weight_time_counter_q <= rd_weight_time_counter;
      ub_rd_col_size_valid_out_q <= ub_rd_col_size_valid_out;
      ub_rd_col_size_out_q       <= ub_rd_col_size_out;

      rd_bias_ptr_q          <= rd_bias_ptr;
      rd_bias_time_counter_q <= rd_bias_time_counter;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_bias_data_out_q[i] <= ub_rd_bias_data_out[i];

      rd_Y_ptr_q          <= rd_Y_ptr;
      rd_Y_time_counter_q <= rd_Y_time_counter;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_Y_data_out_q[i] <= ub_rd_Y_data_out[i];

      rd_H_ptr_q          <= rd_H_ptr;
      rd_H_time_counter_q <= rd_H_time_counter;
      for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) ub_rd_H_data_out_q[i] <= ub_rd_H_data_out[i];

      rd_grad_bias_time_counter_q   <= rd_grad_bias_time_counter;
      rd_grad_weight_time_counter_q <= rd_grad_weight_time_counter;
      grad_descent_ptr_q            <= grad_descent_ptr;
    end
  end

  // ------------------------------------------------------------
  // Progress signals (no $past)
  // ------------------------------------------------------------
  logic input_prog, weight_prog, bias_prog, y_prog, h_prog, gd_prog, wr_prog;

  always_comb begin
    input_prog =
      (rd_input_time_counter != rd_input_time_counter_q) ||
      (rd_input_ptr          != rd_input_ptr_q)          ||
      any1(ub_rd_input_valid_out);

    weight_prog =
      (rd_weight_time_counter != rd_weight_time_counter_q) ||
      (rd_weight_ptr          != rd_weight_ptr_q)          ||
      any1(ub_rd_weight_valid_out)                         ||
      (ub_rd_col_size_valid_out != ub_rd_col_size_valid_out_q) ||
      (ub_rd_col_size_out       != ub_rd_col_size_out_q);

    bias_prog =
      (rd_bias_time_counter != rd_bias_time_counter_q) ||
      (rd_bias_ptr          != rd_bias_ptr_q);
    for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) begin
      bias_prog |= (ub_rd_bias_data_out[i] != ub_rd_bias_data_out_q[i]);
    end

    y_prog =
      (rd_Y_time_counter != rd_Y_time_counter_q) ||
      (rd_Y_ptr          != rd_Y_ptr_q);
    for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) begin
      y_prog |= (ub_rd_Y_data_out[i] != ub_rd_Y_data_out_q[i]);
    end

    h_prog =
      (rd_H_time_counter != rd_H_time_counter_q) ||
      (rd_H_ptr          != rd_H_ptr_q);
    for (int i = 0; i < SYSTOLIC_ARRAY_WIDTH; i++) begin
      h_prog |= (ub_rd_H_data_out[i] != ub_rd_H_data_out_q[i]);
    end

    gd_prog =
      (rd_grad_bias_time_counter   != rd_grad_bias_time_counter_q)   ||
      (rd_grad_weight_time_counter != rd_grad_weight_time_counter_q) ||
      (grad_descent_ptr            != grad_descent_ptr_q)            ||
      any1(grad_descent_done_out);

    wr_prog = (wr_ptr != wr_ptr_q);
  end

  // ------------------------------------------------------------
  // Assumptions (environment sanity / fairness)
  // ------------------------------------------------------------

  // UB_ASSUME_00_start_is_pulse
  UB_ASSUME_00_start_is_pulse:
    assume property (@(posedge clk) disable iff (rst)
      ub_rd_start_in |-> ##1 !ub_rd_start_in
    );

  // UB_ASSUME_01_cmd_stable_on_start
  UB_ASSUME_01_cmd_stable_on_start:
    assume property (@(posedge clk) disable iff (rst)
      ub_rd_start_in |-> $stable({ub_ptr_select, ub_rd_transpose, ub_rd_addr_in, ub_rd_row_size, ub_rd_col_size})
    );

  // UB_ASSUME_02_cmd_in_range_0_to_6
  UB_ASSUME_02_cmd_in_range_0_to_6:
    assume property (@(posedge clk) disable iff (rst)
      ub_rd_start_in |-> (ub_ptr_select <= 9'd6)
    );

  // UB_ASSUME_03_sizes_bounded_for_completion
  UB_ASSUME_03_sizes_bounded_for_completion:
    assume property (@(posedge clk) disable iff (rst)
      ub_rd_start_in |-> ((ub_rd_row_size + ub_rd_col_size) <= MAX_XFER_CYCLES)
    );

  // UB_ASSUME_04_addr_in_range
  UB_ASSUME_04_addr_in_range:
    assume property (@(posedge clk) disable iff (rst)
      ub_rd_start_in |-> (ub_rd_addr_in < UNIFIED_BUFFER_WIDTH)
    );

  // UB_ASSUME_05_gd_eventually_done (optional fairness)
  UB_ASSUME_05_gd_eventually_done:
    assume property (@(posedge clk) disable iff (rst)
      any1(grad_descent_valid_in) |-> ##[1:GD_DONE_BOUND] any1(grad_descent_done_out)
    );

  // ------------------------------------------------------------
  // Deadlock / progress assertions
  // ------------------------------------------------------------

  // UB_ASSERT_00_no_input_stall
  UB_ASSERT_00_no_input_stall:
    assert property (@(posedge clk) disable iff (rst)
      input_active |-> ##[0:DEADLOCK_BOUND] input_prog
    );

  // UB_ASSERT_01_no_weight_stall
  UB_ASSERT_01_no_weight_stall:
    assert property (@(posedge clk) disable iff (rst)
      weight_active |-> ##[0:DEADLOCK_BOUND] weight_prog
    );

  // UB_ASSERT_02_no_bias_stall
  UB_ASSERT_02_no_bias_stall:
    assert property (@(posedge clk) disable iff (rst)
      bias_active |-> ##[0:DEADLOCK_BOUND] bias_prog
    );

  // UB_ASSERT_03_no_Y_stall
  UB_ASSERT_03_no_Y_stall:
    assert property (@(posedge clk) disable iff (rst)
      y_active |-> ##[0:DEADLOCK_BOUND] y_prog
    );

  // UB_ASSERT_04_no_H_stall
  UB_ASSERT_04_no_H_stall:
    assert property (@(posedge clk) disable iff (rst)
      h_active |-> ##[0:DEADLOCK_BOUND] h_prog
    );

  // UB_ASSERT_05_no_grad_descent_stall
  UB_ASSERT_05_no_grad_descent_stall:
    assert property (@(posedge clk) disable iff (rst)
      (gb_active || gw_active) |-> ##[0:DEADLOCK_BOUND] gd_prog
    );

  // UB_ASSERT_06_input_finishes_bounded
  UB_ASSERT_06_input_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 0)) |-> ##[1:MAX_XFER_CYCLES] !input_active
    );

  // UB_ASSERT_07_weight_finishes_bounded
  UB_ASSERT_07_weight_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 1)) |-> ##[1:MAX_XFER_CYCLES] !weight_active
    );

  // UB_ASSERT_08_bias_finishes_bounded
  UB_ASSERT_08_bias_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 2)) |-> ##[1:MAX_XFER_CYCLES] !bias_active
    );

  // UB_ASSERT_09_Y_finishes_bounded
  UB_ASSERT_09_Y_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 3)) |-> ##[1:MAX_XFER_CYCLES] !y_active
    );

  // UB_ASSERT_10_H_finishes_bounded
  UB_ASSERT_10_H_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 4)) |-> ##[1:MAX_XFER_CYCLES] !h_active
    );

  // UB_ASSERT_11_grad_bias_finishes_bounded
  UB_ASSERT_11_grad_bias_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 5)) |-> ##[1:MAX_XFER_CYCLES] !gb_active
    );

  // UB_ASSERT_12_grad_weight_finishes_bounded
  UB_ASSERT_12_grad_weight_finishes_bounded:
    assert property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 6)) |-> ##[1:MAX_XFER_CYCLES] !gw_active
    );

  // UB_ASSERT_13_write_makes_progress
  UB_ASSERT_13_write_makes_progress:
    assert property (@(posedge clk) disable iff (rst)
      any_write() |-> ##[0:1] wr_prog
    );

  // ------------------------------------------------------------
  // Covers
  // ------------------------------------------------------------

  // UB_COVER_00_input_transaction_has_valid
  UB_COVER_00_input_transaction_has_valid:
    cover property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 0)) ##[1:MAX_XFER_CYCLES] any1(ub_rd_input_valid_out)
    );

  // UB_COVER_01_weight_transaction_col_size_and_valid
  UB_COVER_01_weight_transaction_col_size_and_valid:
    cover property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 1)) ##[0:4] ub_rd_col_size_valid_out ##[1:MAX_XFER_CYCLES] any1(ub_rd_weight_valid_out)
    );

  // UB_COVER_02_overlap_input_and_weight_active
  UB_COVER_02_overlap_input_and_weight_active:
    cover property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select == 0)) ##[0:8]
      (ub_rd_start_in && (ub_ptr_select == 1)) ##[1:16]
      (input_active && weight_active)
    );

  // UB_COVER_03_grad_descent_done_seen
  UB_COVER_03_grad_descent_done_seen:
    cover property (@(posedge clk) disable iff (rst)
      (ub_rd_start_in && (ub_ptr_select inside {9'd5,9'd6})) ##[1:MAX_XFER_CYCLES]
      any1(grad_descent_done_out)
    );

  // UB_COVER_04_possible_deadlock_signature_input
  UB_COVER_04_possible_deadlock_signature_input:
    cover property (@(posedge clk) disable iff (rst)
      input_active ##1 (!input_prog)[*DEADLOCK_BOUND]
    );

  // UB_COVER_05_possible_deadlock_signature_weight
  UB_COVER_05_possible_deadlock_signature_weight:
    cover property (@(posedge clk) disable iff (rst)
      weight_active ##1 (!weight_prog)[*DEADLOCK_BOUND]
    );

endmodule
