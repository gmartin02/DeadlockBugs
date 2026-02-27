`timescale 1ns/1ps
`ifndef AI_VPU_PROPS_SV
`define AI_VPU_PROPS_SV

module ai_vpu_deadlock_checker #(
  parameter int unsigned DEADLOCK_WIN   = 32,
  parameter int unsigned MAX_LAT_FWD    = 32,
  parameter int unsigned MAX_LAT_TRANS  = 64,
  parameter int unsigned MAX_LAT_BWD    = 32,
  parameter int unsigned MAX_LAT_BIAS   = 16,
  parameter int unsigned MAX_LAT_LR     = 16,
  parameter int unsigned MAX_LAT_LOSS   = 32,
  parameter int unsigned MAX_LAT_LRD    = 16
)(
  input logic clk,
  input logic rst,

  input logic [3:0] vpu_data_pathway,

  // top-level IO valids
  input logic vpu_valid_in_1,
  input logic vpu_valid_in_2,
  input logic vpu_valid_out_1,
  input logic vpu_valid_out_2,

  // internal valids
  input logic bias_valid_1_in,
  input logic bias_valid_2_in,
  input logic bias_valid_1_out,
  input logic bias_valid_2_out,

  input logic b_to_lr_valid_in_1,
  input logic b_to_lr_valid_in_2,

  input logic lr_valid_1_in,
  input logic lr_valid_2_in,
  input logic lr_valid_1_out,
  input logic lr_valid_2_out,

  input logic lr_to_loss_valid_in_1,
  input logic lr_to_loss_valid_in_2,

  input logic loss_valid_1_in,
  input logic loss_valid_2_in,
  input logic loss_valid_1_out,
  input logic loss_valid_2_out,

  input logic loss_to_lrd_valid_in_1,
  input logic loss_to_lrd_valid_in_2,

  input logic lr_d_valid_1_in,
  input logic lr_d_valid_2_in,
  input logic lr_d_valid_1_out,
  input logic lr_d_valid_2_out,

  // cache state (observable progress)
  input logic [15:0] last_H_data_1_out,
  input logic [15:0] last_H_data_2_out
);

  // ---------------------------
  // Path helpers
  // ---------------------------
  function automatic bit is_fwd (input logic [3:0] p);  return (p == 4'b1100); endfunction
  function automatic bit is_trans(input logic [3:0] p); return (p == 4'b1111); endfunction
  function automatic bit is_bwd (input logic [3:0] p);  return (p == 4'b0001); endfunction

  // ---------------------------
  // Busy detection
  // ---------------------------
  logic busy_any;
  always_comb begin
    busy_any =
      vpu_valid_in_1  || vpu_valid_in_2  ||
      bias_valid_1_in || bias_valid_2_in ||
      bias_valid_1_out|| bias_valid_2_out||
      b_to_lr_valid_in_1 || b_to_lr_valid_in_2 ||
      lr_valid_1_in   || lr_valid_2_in   ||
      lr_valid_1_out  || lr_valid_2_out  ||
      lr_to_loss_valid_in_1 || lr_to_loss_valid_in_2 ||
      loss_valid_1_in || loss_valid_2_in ||
      loss_valid_1_out|| loss_valid_2_out||
      loss_to_lrd_valid_in_1 || loss_to_lrd_valid_in_2 ||
      lr_d_valid_1_in || lr_d_valid_2_in ||
      lr_d_valid_1_out|| lr_d_valid_2_out||
      vpu_valid_out_1 || vpu_valid_out_2;
  end

  // ---------------------------
  // Progress pulse: compares current vs $past (clocked)
  // ---------------------------
  logic progress_pulse;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      progress_pulse <= 1'b1; // avoid counting during/just after reset
    end else begin
      progress_pulse <=
        (vpu_data_pathway        != $past(vpu_data_pathway))        ||
        (vpu_valid_in_1          != $past(vpu_valid_in_1))          ||
        (vpu_valid_in_2          != $past(vpu_valid_in_2))          ||
        (bias_valid_1_in         != $past(bias_valid_1_in))         ||
        (bias_valid_2_in         != $past(bias_valid_2_in))         ||
        (bias_valid_1_out        != $past(bias_valid_1_out))        ||
        (bias_valid_2_out        != $past(bias_valid_2_out))        ||
        (b_to_lr_valid_in_1      != $past(b_to_lr_valid_in_1))      ||
        (b_to_lr_valid_in_2      != $past(b_to_lr_valid_in_2))      ||
        (lr_valid_1_in           != $past(lr_valid_1_in))           ||
        (lr_valid_2_in           != $past(lr_valid_2_in))           ||
        (lr_valid_1_out          != $past(lr_valid_1_out))          ||
        (lr_valid_2_out          != $past(lr_valid_2_out))          ||
        (lr_to_loss_valid_in_1   != $past(lr_to_loss_valid_in_1))   ||
        (lr_to_loss_valid_in_2   != $past(lr_to_loss_valid_in_2))   ||
        (loss_valid_1_in         != $past(loss_valid_1_in))         ||
        (loss_valid_2_in         != $past(loss_valid_2_in))         ||
        (loss_valid_1_out        != $past(loss_valid_1_out))        ||
        (loss_valid_2_out        != $past(loss_valid_2_out))        ||
        (loss_to_lrd_valid_in_1  != $past(loss_to_lrd_valid_in_1))  ||
        (loss_to_lrd_valid_in_2  != $past(loss_to_lrd_valid_in_2))  ||
        (lr_d_valid_1_in         != $past(lr_d_valid_1_in))         ||
        (lr_d_valid_2_in         != $past(lr_d_valid_2_in))         ||
        (lr_d_valid_1_out        != $past(lr_d_valid_1_out))        ||
        (lr_d_valid_2_out        != $past(lr_d_valid_2_out))        ||
        (vpu_valid_out_1         != $past(vpu_valid_out_1))         ||
        (vpu_valid_out_2         != $past(vpu_valid_out_2))         ||
        (last_H_data_1_out       != $past(last_H_data_1_out))       ||
        (last_H_data_2_out       != $past(last_H_data_2_out));
    end
  end

  // ---------------------------
  // Deadlock stall counter (busy + no progress)
  // ---------------------------
  localparam int unsigned CNT_W = (DEADLOCK_WIN < 2) ? 1 : $clog2(DEADLOCK_WIN+1);
  logic [CNT_W-1:0] stall_cnt;

  always_ff @(posedge clk or posedge rst) begin
    if (rst) begin
      stall_cnt <= '0;
    end else begin
      if (!busy_any) begin
        stall_cnt <= '0;
      end else if (progress_pulse) begin
        stall_cnt <= '0;
      end else begin
        if (stall_cnt != DEADLOCK_WIN[CNT_W-1:0])
          stall_cnt <= stall_cnt + 1'b1;
      end
    end
  end

  // ---------------------------
  // Optional environment assumptions (enable if desired)
  // ---------------------------
  ASM_pathway_stable_while_busy: assume property (@(posedge clk) disable iff (rst)
    busy_any |-> $stable(vpu_data_pathway)
  );

  // ASM_input_valids_held_until_progress: assume property (@(posedge clk) disable iff (rst)
  //   (vpu_valid_in_1 || vpu_valid_in_2) |-> (vpu_valid_in_1 || vpu_valid_in_2) until progress_pulse
  // );

  // ---------------------------
  // AST: Global deadlock detector
  // ---------------------------
  AST_deadlock_busy_no_progress_window: assert property (@(posedge clk) disable iff (rst)
    !(busy_any && (stall_cnt == DEADLOCK_WIN[CNT_W-1:0]))
  ) else $fatal(1, "DEADLOCK: busy but no observable progress for DEADLOCK_WIN cycles");

  // ---------------------------
  // AST: Per-path bounded eventual output
  // ---------------------------
  AST_fwd_lane1_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_fwd(vpu_data_pathway) && vpu_valid_in_1) |-> ##[0:MAX_LAT_FWD] vpu_valid_out_1
  ) else $error("DEADLOCK: FWD lane1 no eventual output");

  AST_fwd_lane2_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_fwd(vpu_data_pathway) && vpu_valid_in_2) |-> ##[0:MAX_LAT_FWD] vpu_valid_out_2
  ) else $error("DEADLOCK: FWD lane2 no eventual output");

  AST_trans_lane1_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_trans(vpu_data_pathway) && vpu_valid_in_1) |-> ##[0:MAX_LAT_TRANS] vpu_valid_out_1
  ) else $error("DEADLOCK: TRANS lane1 no eventual output");

  AST_trans_lane2_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_trans(vpu_data_pathway) && vpu_valid_in_2) |-> ##[0:MAX_LAT_TRANS] vpu_valid_out_2
  ) else $error("DEADLOCK: TRANS lane2 no eventual output");

  AST_bwd_lane1_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_bwd(vpu_data_pathway) && vpu_valid_in_1) |-> ##[0:MAX_LAT_BWD] vpu_valid_out_1
  ) else $error("DEADLOCK: BWD lane1 no eventual output");

  AST_bwd_lane2_eventually_produces_output: assert property (@(posedge clk) disable iff (rst)
    (is_bwd(vpu_data_pathway) && vpu_valid_in_2) |-> ##[0:MAX_LAT_BWD] vpu_valid_out_2
  ) else $error("DEADLOCK: BWD lane2 no eventual output");

  // ---------------------------
  // AST: Module-local bounded progress
  // ---------------------------
  AST_bias_lane1_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[3] && bias_valid_1_in) |-> ##[0:MAX_LAT_BIAS] bias_valid_1_out
  ) else $error("DEADLOCK: bias lane1 no output");

  AST_bias_lane2_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[3] && bias_valid_2_in) |-> ##[0:MAX_LAT_BIAS] bias_valid_2_out
  ) else $error("DEADLOCK: bias lane2 no output");

  AST_lr_lane1_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[2] && lr_valid_1_in) |-> ##[0:MAX_LAT_LR] lr_valid_1_out
  ) else $error("DEADLOCK: lr lane1 no output");

  AST_lr_lane2_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[2] && lr_valid_2_in) |-> ##[0:MAX_LAT_LR] lr_valid_2_out
  ) else $error("DEADLOCK: lr lane2 no output");

  AST_loss_lane1_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[1] && loss_valid_1_in) |-> ##[0:MAX_LAT_LOSS] loss_valid_1_out
  ) else $error("DEADLOCK: loss lane1 no output");

  AST_loss_lane2_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[1] && loss_valid_2_in) |-> ##[0:MAX_LAT_LOSS] loss_valid_2_out
  ) else $error("DEADLOCK: loss lane2 no output");

  AST_lrd_lane1_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[0] && lr_d_valid_1_in) |-> ##[0:MAX_LAT_LRD] lr_d_valid_1_out
  ) else $error("DEADLOCK: lrd lane1 no output");

  AST_lrd_lane2_valid_in_eventually_valid_out: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[0] && lr_d_valid_2_in) |-> ##[0:MAX_LAT_LRD] lr_d_valid_2_out
  ) else $error("DEADLOCK: lrd lane2 no output");

  // ---------------------------
  // AST: Cache update sanity
  // ---------------------------
  AST_cache_lane1_updates_when_loss_enabled: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[1] && lr_valid_1_out) |=> (last_H_data_1_out != $past(last_H_data_1_out))
  ) else $error("CACHE: lane1 last_H_data_1_out did not update");

  AST_cache_lane2_updates_when_loss_enabled: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[1] && lr_valid_2_out) |=> (last_H_data_2_out != $past(last_H_data_2_out))
  ) else $error("CACHE: lane2 last_H_data_2_out did not update");

  // ---------------------------
  // COV: Useful reachability / debug covers
  // ---------------------------
  COV_reach_fwd_pathway: cover property (@(posedge clk) disable iff (rst)
    is_fwd(vpu_data_pathway) && (vpu_valid_in_1 || vpu_valid_in_2)
  );

  COV_reach_trans_pathway: cover property (@(posedge clk) disable iff (rst)
    is_trans(vpu_data_pathway) && (vpu_valid_in_1 || vpu_valid_in_2)
  );

  COV_reach_bwd_pathway: cover property (@(posedge clk) disable iff (rst)
    is_bwd(vpu_data_pathway) && (vpu_valid_in_1 || vpu_valid_in_2)
  );

endmodule

`endif // AI_VPU_PROPS_SV