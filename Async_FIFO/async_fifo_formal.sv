module async_fifo_formal #(
    parameter int DATA_BITS = 2,  // default requested
    parameter int ADDR_BITS = 2   // default depth=4
)(
    // Write domain
    input  logic                  wr_clk,
    input  logic                  wr_rst_n,
    input  logic                  wr_en,
    input  logic [DATA_BITS-1:0]  wr_data,
    input logic                  full,

    // Read domain
    input  logic                  rd_clk,
    input  logic                  rd_rst_n,
    input  logic                  rd_en,
    input  logic [DATA_BITS-1:0]  rd_data,
    input  logic                  empty
);
  
    localparam int DEPTH = (1 << ADDR_BITS);

    // ============================================================
    // RESET ASSUMPTIONS (Minimal + Realistic)
    // ============================================================

    assume_wr_reset_eventually_release:
        assume property (@(posedge wr_clk)
            ##[1:10] wr_rst_n
        );

    assume_rd_reset_eventually_release:
        assume property (@(posedge rd_clk)
            ##[1:10] rd_rst_n
        );

    assume_wr_reset_no_reassert:
        assume property (@(posedge wr_clk)
            wr_rst_n |=> wr_rst_n
        );

    assume_rd_reset_no_reassert:
        assume property (@(posedge rd_clk)
            rd_rst_n |=> rd_rst_n
        );

    // ============================================================
    // INTERNAL POINTER OBSERVATION
    // ============================================================

    logic [ADDR_BITS:0] dut_wr_bin;
    logic [ADDR_BITS:0] dut_rd_bin;

    // Adjust hierarchy if needed
    assign dut_wr_bin = $root.formal_top.dut.wr_bin;
    assign dut_rd_bin = $root.formal_top.dut.rd_bin;

    // ============================================================
    // ROBUSTNESS ASSERTIONS
    // ============================================================

    assert_no_overflow_pointer_stability:
        assert property (@(posedge wr_clk)
            disable iff (!wr_rst_n)
            (full && wr_en)
                |=> (dut_wr_bin == $past(dut_wr_bin))
        );

    assert_no_underflow_pointer_stability:
        assert property (@(posedge rd_clk)
            disable iff (!rd_rst_n)
            (empty && rd_en)
                |=> (dut_rd_bin == $past(dut_rd_bin))
        );

    assert_write_pointer_increments_on_accept:
        assert property (@(posedge wr_clk)
            disable iff (!wr_rst_n)
            wr_en && !full 
                |=> (dut_wr_bin == $past(dut_wr_bin) + {{ADDR_BITS{1'b0}},1'b1})
        );

    assert_read_pointer_increments_on_accept:
        assert property (@(posedge rd_clk)
            disable iff (!rd_rst_n)
            rd_en && !empty
                |=> (dut_rd_bin == $past(dut_rd_bin) + {{ADDR_BITS{1'b0}},1'b1})
        );

    // ============================================================
    // FLAG SANITY ASSERTIONS
    // ============================================================

    assert_empty_blocks_read_accept:
        assert property (@(posedge rd_clk)
            disable iff (!rd_rst_n)
            empty |-> !(rd_en && !empty)
        );

    assert_full_blocks_write_accept:
        assert property (@(posedge wr_clk)
            disable iff (!wr_rst_n)
            full |-> !(wr_en && !full)
        );

    assert_empty_asserted_during_reset:
        assert property (@(posedge rd_clk)
            !rd_rst_n |-> empty
        );

    // ============================================================
    // DEBUG COVERS (Helpful for Vacuity Checking)
    // ============================================================

    cover_write_accept:
        cover property (@(posedge wr_clk)
            disable iff (!wr_rst_n)
            wr_en && !full
        );

    cover_read_accept:
        cover property (@(posedge rd_clk)
            disable iff (!rd_rst_n)
            rd_en && !empty
        );

    cover_fifo_full:
        cover property (@(posedge wr_clk)
            disable iff (!wr_rst_n)
            full
        );

    cover_fifo_empty:
        cover property (@(posedge rd_clk)
            disable iff (!rd_rst_n)
            empty
        );

endmodule