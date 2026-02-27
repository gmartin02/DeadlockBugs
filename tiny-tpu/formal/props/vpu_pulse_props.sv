module vpu_pulse_props (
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

  // Internal signals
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

  localparam int MAXLAT = 300;
  localparam int MAX_TOK_INFLIGHT = 4;

  ASM_valid_data_pathways: assume property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway == 4'b0000) ||
    (vpu_data_pathway == 4'b1100) ||
    (vpu_data_pathway == 4'b1111) ||
    (vpu_data_pathway == 4'b0001)
  );

  // Lane 1 input valid is a pulse
  ASM1_IN_PULSE: assume property (@(posedge clk) disable iff (rst)
    vpu_valid_in_1 |-> ##1 !vpu_valid_in_1
  );

  // Lane 1 output valid is a pulse
  ASM1_OUT_PULSE: assume property (@(posedge clk) disable iff (rst)
    vpu_valid_out_1 |-> ##1 !vpu_valid_out_1
  );

  // Lane 2 input valid is a pulse
  ASM2_IN_PULSE: assume property (@(posedge clk) disable iff (rst)
    vpu_valid_in_2 |-> ##1 !vpu_valid_in_2
  );

  // Lane 2 output valid is a pulse
  ASM2_OUT_PULSE: assume property (@(posedge clk) disable iff (rst)
    vpu_valid_out_2 |-> ##1 !vpu_valid_out_2
  );


  logic v_in1_d, v_out1_d;
  logic launch1_edge, done1_edge;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      v_in1_d  <= 1'b0;
      v_out1_d <= 1'b0;
    end else begin
      v_in1_d  <= vpu_valid_in_1;
      v_out1_d <= vpu_valid_out_1;
    end
  end

  assign launch1_edge = vpu_valid_in_1  && !v_in1_d;
  assign done1_edge   = vpu_valid_out_1 && !v_out1_d;

  logic v_in2_d, v_out2_d;
  logic launch2_edge, done2_edge;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      v_in2_d  <= 1'b0;
      v_out2_d <= 1'b0;
    end else begin
      v_in2_d  <= vpu_valid_in_2;
      v_out2_d <= vpu_valid_out_2;
    end
  end

  assign launch2_edge = vpu_valid_in_2  && !v_in2_d;
  assign done2_edge   = vpu_valid_out_2 && !v_out2_d;

  // Only one launch per lane in flight
  logic launched1_once, launched2_once;
  always @(posedge clk or posedge rst) begin
    if (rst) launched1_once <= 1'b0;
    else if (launch1_edge) launched1_once <= 1'b1;
    else if (done1_edge)   launched1_once <= 1'b0;
  end

  always @(posedge clk or posedge rst) begin
    if (rst) launched2_once <= 1'b0;
    else if (launch2_edge) launched2_once <= 1'b1;
    else if (done2_edge)   launched2_once <= 1'b0;
  end

  ASM1_ONE_IN_FLIGHT: assume property (@(posedge clk) disable iff (rst)
    launched1_once |-> !launch1_edge
  );

  ASM2_ONE_IN_FLIGHT: assume property (@(posedge clk) disable iff (rst)
    launched2_once |-> !launch2_edge
  );

  logic in_flight1, in_flight2;
  logic [3:0] mode1_latched, mode2_latched;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      in_flight1    <= 1'b0;
      mode1_latched <= 4'b0000;
    end else begin
      if (launch1_edge) begin
        in_flight1    <= 1'b1;
        mode1_latched <= vpu_data_pathway;
      end
      if (done1_edge) begin
        in_flight1 <= 1'b0;
      end
    end
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      in_flight2    <= 1'b0;
      mode2_latched <= 4'b0000;
    end else begin
      if (launch2_edge) begin
        in_flight2    <= 1'b1;
        mode2_latched <= vpu_data_pathway;
      end
      if (done2_edge) begin
        in_flight2 <= 1'b0;
      end
    end
  end

  ASM1_MODE_STABLE_WHILE_IN_FLIGHT: assume property (@(posedge clk) disable iff (rst)
    in_flight1 |-> (vpu_data_pathway == mode1_latched)
  );

  ASM2_MODE_STABLE_WHILE_IN_FLIGHT: assume property (@(posedge clk) disable iff (rst)
    in_flight2 |-> (vpu_data_pathway == mode2_latched)
  );



  // Helped to find true latency of each valid datapathway (no longer needed)\
  COV1_LAT_0:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##0  done1_edge);
  COV1_LAT_1:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##1  done1_edge);
  COV1_LAT_2:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##2  done1_edge);
  COV1_LAT_3:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##3  done1_edge);
  COV1_LAT_4:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##4  done1_edge);
  COV1_LAT_5:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##5  done1_edge);
  COV1_LAT_6:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##6  done1_edge);
  COV1_LAT_7:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##7  done1_edge);
  COV1_LAT_8:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##8  done1_edge);
  COV1_LAT_9:  cover property (@(posedge clk) disable iff (rst) launch1_edge ##9  done1_edge);
  COV1_LAT_10: cover property (@(posedge clk) disable iff (rst) launch1_edge ##10 done1_edge);
  COV1_LAT_11: cover property (@(posedge clk) disable iff (rst) launch1_edge ##11 done1_edge);
  COV1_LAT_12: cover property (@(posedge clk) disable iff (rst) launch1_edge ##12 done1_edge);
  COV1_LAT_13: cover property (@(posedge clk) disable iff (rst) launch1_edge ##13 done1_edge);
  COV1_LAT_14: cover property (@(posedge clk) disable iff (rst) launch1_edge ##14 done1_edge);
  COV1_LAT_15: cover property (@(posedge clk) disable iff (rst) launch1_edge ##15 done1_edge);
  COV1_LAT_16: cover property (@(posedge clk) disable iff (rst) launch1_edge ##16 done1_edge);
  COV1_LAT_17: cover property (@(posedge clk) disable iff (rst) launch1_edge ##17 done1_edge);
  COV1_LAT_18: cover property (@(posedge clk) disable iff (rst) launch1_edge ##18 done1_edge);
  COV1_LAT_19: cover property (@(posedge clk) disable iff (rst) launch1_edge ##19 done1_edge);
  COV1_LAT_20: cover property (@(posedge clk) disable iff (rst) launch1_edge ##20 done1_edge);
  COV1_LAT_21: cover property (@(posedge clk) disable iff (rst) launch1_edge ##21 done1_edge);
  COV1_LAT_22: cover property (@(posedge clk) disable iff (rst) launch1_edge ##22 done1_edge);
  COV1_LAT_23: cover property (@(posedge clk) disable iff (rst) launch1_edge ##23 done1_edge);
  COV1_LAT_24: cover property (@(posedge clk) disable iff (rst) launch1_edge ##24 done1_edge);
  COV1_LAT_25: cover property (@(posedge clk) disable iff (rst) launch1_edge ##25 done1_edge);
  COV1_LAT_26: cover property (@(posedge clk) disable iff (rst) launch1_edge ##26 done1_edge);
  COV1_LAT_27: cover property (@(posedge clk) disable iff (rst) launch1_edge ##27 done1_edge);
  COV1_LAT_28: cover property (@(posedge clk) disable iff (rst) launch1_edge ##28 done1_edge);
  COV1_LAT_29: cover property (@(posedge clk) disable iff (rst) launch1_edge ##29 done1_edge);
  COV1_LAT_30: cover property (@(posedge clk) disable iff (rst) launch1_edge ##30 done1_edge);
  COV1_LAT_31: cover property (@(posedge clk) disable iff (rst) launch1_edge ##31 done1_edge);

  COV2_LAT_0:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##0  done2_edge);
  COV2_LAT_1:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##1  done2_edge);
  COV2_LAT_2:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##2  done2_edge);
  COV2_LAT_3:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##3  done2_edge);
  COV2_LAT_4:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##4  done2_edge);
  COV2_LAT_5:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##5  done2_edge);
  COV2_LAT_6:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##6  done2_edge);
  COV2_LAT_7:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##7  done2_edge);
  COV2_LAT_8:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##8  done2_edge);
  COV2_LAT_9:  cover property (@(posedge clk) disable iff (rst) launch2_edge ##9  done2_edge);
  COV2_LAT_10: cover property (@(posedge clk) disable iff (rst) launch2_edge ##10 done2_edge);
  COV2_LAT_11: cover property (@(posedge clk) disable iff (rst) launch2_edge ##11 done2_edge);
  COV2_LAT_12: cover property (@(posedge clk) disable iff (rst) launch2_edge ##12 done2_edge);
  COV2_LAT_13: cover property (@(posedge clk) disable iff (rst) launch2_edge ##13 done2_edge);
  COV2_LAT_14: cover property (@(posedge clk) disable iff (rst) launch2_edge ##14 done2_edge);
  COV2_LAT_15: cover property (@(posedge clk) disable iff (rst) launch2_edge ##15 done2_edge);
  COV2_LAT_16: cover property (@(posedge clk) disable iff (rst) launch2_edge ##16 done2_edge);
  COV2_LAT_17: cover property (@(posedge clk) disable iff (rst) launch2_edge ##17 done2_edge);
  COV2_LAT_18: cover property (@(posedge clk) disable iff (rst) launch2_edge ##18 done2_edge);
  COV2_LAT_19: cover property (@(posedge clk) disable iff (rst) launch2_edge ##19 done2_edge);
  COV2_LAT_20: cover property (@(posedge clk) disable iff (rst) launch2_edge ##20 done2_edge);
  COV2_LAT_21: cover property (@(posedge clk) disable iff (rst) launch2_edge ##21 done2_edge);
  COV2_LAT_22: cover property (@(posedge clk) disable iff (rst) launch2_edge ##22 done2_edge);
  COV2_LAT_23: cover property (@(posedge clk) disable iff (rst) launch2_edge ##23 done2_edge);
  COV2_LAT_24: cover property (@(posedge clk) disable iff (rst) launch2_edge ##24 done2_edge);
  COV2_LAT_25: cover property (@(posedge clk) disable iff (rst) launch2_edge ##25 done2_edge);
  COV2_LAT_26: cover property (@(posedge clk) disable iff (rst) launch2_edge ##26 done2_edge);
  COV2_LAT_27: cover property (@(posedge clk) disable iff (rst) launch2_edge ##27 done2_edge);
  COV2_LAT_28: cover property (@(posedge clk) disable iff (rst) launch2_edge ##28 done2_edge);
  COV2_LAT_29: cover property (@(posedge clk) disable iff (rst) launch2_edge ##29 done2_edge);
  COV2_LAT_30: cover property (@(posedge clk) disable iff (rst) launch2_edge ##30 done2_edge);
  COV2_LAT_31: cover property (@(posedge clk) disable iff (rst) launch2_edge ##31 done2_edge);


  // Using above covers found what the latency should be and check them here
  AST1_FWD_LAT_2: assert property (@(posedge clk) disable iff (rst)
    (launch1_edge && (vpu_data_pathway == 4'b1100)) |-> ##2 done1_edge
  );
  AST1_TRANS_LAT_4: assert property (@(posedge clk) disable iff (rst)
    (launch1_edge && (vpu_data_pathway == 4'b1111)) |-> ##4 done1_edge
  );
  AST1_BWD_LAT_1: assert property (@(posedge clk) disable iff (rst)
    (launch1_edge && (vpu_data_pathway == 4'b0001)) |-> ##1 done1_edge
  );

  AST2_FWD_LAT_2: assert property (@(posedge clk) disable iff (rst)
    (launch2_edge && (vpu_data_pathway == 4'b1100)) |-> ##2 done2_edge
  );
  AST2_TRANS_LAT_4: assert property (@(posedge clk) disable iff (rst)
    (launch2_edge && (vpu_data_pathway == 4'b1111)) |-> ##4 done2_edge
  );
  AST2_BWD_LAT_1: assert property (@(posedge clk) disable iff (rst)
    (launch2_edge && (vpu_data_pathway == 4'b0001)) |-> ##1 done2_edge
  );

  int unsigned inflight_tok_1;
  int unsigned inflight_tok_2;

  int signed delta1, delta2;
  int signed tmp1, tmp2;

  int unsigned inflight_tok_1_n;
  int unsigned inflight_tok_2_n;

  always @(*) begin
    delta1 = (launch1_edge ?  1 : 0) - (done1_edge ?  1 : 0);
    delta2 = (launch2_edge ?  1 : 0) - (done2_edge ?  1 : 0);

    // do arithmetic in signed space
    tmp1 = $signed(inflight_tok_1) + delta1;
    tmp2 = $signed(inflight_tok_2) + delta2;

    // clamp at 0 to avoid wrap
    inflight_tok_1_n = (tmp1 < 0) ? 0 : tmp1;
    inflight_tok_2_n = (tmp2 < 0) ? 0 : tmp2;
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      inflight_tok_1 <= 0;
      inflight_tok_2 <= 0;
    end else begin
      inflight_tok_1 <= inflight_tok_1_n;
      inflight_tok_2 <= inflight_tok_2_n;
    end
  end

  ASM_NO_UNDERFLOW_ENV_1: assume property (@(posedge clk) disable iff (rst)
    !(done1_edge && (inflight_tok_1 == 0) && !launch1_edge)
  );

  ASM_NO_UNDERFLOW_ENV_2: assume property (@(posedge clk) disable iff (rst)
    !(done2_edge && (inflight_tok_2 == 0) && !launch2_edge)
  );

  // Underflow: disallow done without something outstanding (but allow same-cycle launch+done)
  AST_NO_UNDERFLOW_TOK_1: assert property (@(posedge clk) disable iff (rst)
    !(done1_edge && (inflight_tok_1 == 0) && !launch1_edge)
  );
  AST_NO_UNDERFLOW_TOK_2: assert property (@(posedge clk) disable iff (rst)
    !(done2_edge && (inflight_tok_2 == 0) && !launch2_edge)
  );

  // Outstanding AFTER this cycle’s launch/done effects
  logic outstanding1, outstanding2;
  assign outstanding1 = (inflight_tok_1_n != 0);
  assign outstanding2 = (inflight_tok_2_n != 0);

  // No deadlock: if something remains outstanding, must complete within MAXLAT
  AST_NO_DEADLOCK_TOK_1: assert property (@(posedge clk) disable iff (rst)
    outstanding1 |-> ##[0:MAXLAT] done1_edge
  );
  AST_NO_DEADLOCK_TOK_2: assert property (@(posedge clk) disable iff (rst)
    outstanding2 |-> ##[0:MAXLAT] done2_edge
  );

  // Optional covers
  COV_TOK_L1_ZERO_LAT_OK: cover property (@(posedge clk) disable iff (rst)
    launch1_edge && done1_edge && !outstanding1
  );
  COV_TOK_L2_ZERO_LAT_OK: cover property (@(posedge clk) disable iff (rst)
    launch2_edge && done2_edge && !outstanding2
  );

  AST1_NO_ZERO_LAT_NONBYPASS: assert property (@(posedge clk) disable iff (rst)
    (launch1_edge && (vpu_data_pathway != 4'b0000)) |-> !done1_edge
  );

  AST2_NO_ZERO_LAT_NONBYPASS: assert property (@(posedge clk) disable iff (rst)
    (launch2_edge && (vpu_data_pathway != 4'b0000)) |-> !done2_edge
  );


  // Bias module gets data+valid when enabled (lane 1/2)
  AST_bias_gets_data_and_valid_1: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[3]) |-> (bias_data_1_in == vpu_data_in_1 && bias_valid_1_in == vpu_valid_in_1)
  );

  AST_bias_gets_data_and_valid_2: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway[3]) |-> (bias_data_2_in == vpu_data_in_2 && bias_valid_2_in == vpu_valid_in_2)
  );

  // If fully disabled (0000) => pure bypass SYS->OUT
  AST_bypass_when_disabled: assert property (@(posedge clk) disable iff (rst)
    (vpu_data_pathway == 4'b0000) |-> (
      vpu_valid_out_1 == vpu_valid_in_1 &&
      vpu_valid_out_2 == vpu_valid_in_2 &&
      vpu_data_out_1  == vpu_data_in_1 &&
      vpu_data_out_2  == vpu_data_in_2
    )
  );

  // Lane progress (weak but useful): any asserted input valid eventually leads to output valid
  //AST_progress_lane1: assert property (@(posedge clk) disable iff (rst)
  //  vpu_valid_in_1 |-> ##[0:MAXLAT] vpu_valid_out_1
  //);

  //AST_progress_lane2: assert property (@(posedge clk) disable iff (rst)
  //  vpu_valid_in_2 |-> ##[0:MAXLAT] vpu_valid_out_2
  //);

  // Covers
  COV_forward_pass:   cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1100 && (vpu_valid_in_1 || vpu_valid_in_2)));
  COV_transition:     cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1111 && (vpu_valid_in_1 || vpu_valid_in_2)));
  COV_backward_pass:  cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b0001 && (vpu_valid_in_1 || vpu_valid_in_2)));

  COV1_FWD_COMPLETE:  cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1100) && vpu_valid_in_1 ##2 vpu_valid_out_1);
  COV1_TRANS_COMPLETE:cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1111) && vpu_valid_in_1 ##4 vpu_valid_out_1);
  COV1_BWD_COMPLETE:  cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b0001) && vpu_valid_in_1 ##1 vpu_valid_out_1);

  COV2_FWD_COMPLETE:  cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1100) && vpu_valid_in_2 ##2 vpu_valid_out_2);
  COV2_TRANS_COMPLETE:cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b1111) && vpu_valid_in_2 ##4 vpu_valid_out_2);
  COV2_BWD_COMPLETE:  cover property (@(posedge clk) disable iff (rst) (vpu_data_pathway==4'b0001) && vpu_valid_in_2 ##1 vpu_valid_out_2);

endmodule