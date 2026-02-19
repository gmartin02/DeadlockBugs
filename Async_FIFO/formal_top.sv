module formal_top;

    logic wr_clk, wr_rst_n, wr_en, full;
    logic [1:0] wr_data;

    // Read domain
    logic rd_clk, rd_rst_n, rd_en, empty;
    logic [1:0] rd_data;

    async_fifo #(
    .DATA_BITS(2),
    .ADDR_BITS(2)
    ) dut (
    .wr_clk(wr_clk),
    .wr_rst_n(wr_rst_n),
    .wr_en(wr_en),
    .wr_data(wr_data),
    .full(full),

    .rd_clk(rd_clk),
    .rd_rst_n(rd_rst_n),
    .rd_en(rd_en),
    .rd_data(rd_data),
    .empty(empty)
    );

    async_fifo_formal #(
    .DATA_BITS(2),
    .ADDR_BITS(2)
    ) props (
    .wr_clk(wr_clk),
    .wr_rst_n(wr_rst_n),
    .wr_en(wr_en),
    .wr_data(wr_data),
    .full(full),

    .rd_clk(rd_clk),
    .rd_rst_n(rd_rst_n),
    .rd_en(rd_en),
    .rd_data(rd_data),
    .empty(empty)
    );

endmodule