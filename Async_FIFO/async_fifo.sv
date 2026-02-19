// ============================================================
// Async FIFO (modular, learning-friendly)
// - Parameterized data width (default 2 bits)
// - Depth = 2**ADDR_BITS (default 4 entries)
// - Gray-code pointers + 2FF synchronizers
// - Split into sensible submodules:
//     * cdc_sync2         : 2-flop CDC synchronizer (vector)
//     * gray_ptr          : binary + gray pointer with conditional increment
//     * fifo_mem_1r1w     : simple dual-clock 1R/1W memory (behavioral)
//     * async_fifo_top    : ties it all together, full/empty logic
// ============================================================

// ----------------------------
// 2-FF CDC synchronizer (vector)
// ----------------------------
module cdc_sync2 #(
  parameter int WIDTH = 1
)(
  input  logic             clk,
  input  logic             rst_n,     // active-low reset
  input  logic [WIDTH-1:0] d,
  output logic [WIDTH-1:0] q
);
  logic [WIDTH-1:0] q1;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      q1 <= '0;
      q  <= '0;
    end else begin
      q1 <= d;
      q  <= q1;
    end
  end
endmodule


// ----------------------------
// Binary pointer + Gray pointer generator
// - PTR_BITS includes wrap bit: PTR_BITS = ADDR_BITS + 1
// ----------------------------
module gray_ptr #(
  parameter int PTR_BITS = 3
)(
  input  logic                clk,
  input  logic                rst_n,     // active-low reset
  input  logic                inc,       // increment when 1
  output logic [PTR_BITS-1:0] bin,
  output logic [PTR_BITS-1:0] gray,
  output logic [PTR_BITS-1:0] bin_next,  // convenient for address / comparisons
  output logic [PTR_BITS-1:0] gray_next
);

  function automatic logic [PTR_BITS-1:0] bin2gray(input logic [PTR_BITS-1:0] b);
    return (b >> 1) ^ b;
  endfunction

  always_comb begin
    bin_next  = bin + (inc ? 1 : 0);
    gray_next = bin2gray(bin_next);
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      bin  <= '0;
      gray <= '0;
    end else begin
      bin  <= bin_next;
      gray <= gray_next;
    end
  end
endmodule


// ----------------------------
// Simple 1-write / 1-read dual-clock FIFO memory
// Behavioral model (fine for learning + most sims)
// ----------------------------
module fifo_mem_1r1w #(
  parameter int DATA_BITS = 2,
  parameter int ADDR_BITS = 2
)(
  // write port
  input  logic                  wr_clk,
  input  logic                  wr_en,
  input  logic [ADDR_BITS-1:0]  wr_addr,
  input  logic [DATA_BITS-1:0]  wr_data,

  // read port
  input  logic                  rd_clk,
  input  logic                  rd_en,
  input  logic [ADDR_BITS-1:0]  rd_addr,
  output logic [DATA_BITS-1:0]  rd_data
);
  localparam int DEPTH = (1 << ADDR_BITS);

  logic [DATA_BITS-1:0] mem [0:DEPTH-1];

  // write
  always_ff @(posedge wr_clk) begin
    if (wr_en) begin
      mem[wr_addr] <= wr_data;
    end
  end

  // read (registered output)
  always_ff @(posedge rd_clk) begin
    if (rd_en) begin
      rd_data <= mem[rd_addr];
    end
  end
endmodule


// ============================================================
// Top-level async FIFO
// ============================================================
module async_fifo #(
  parameter int DATA_BITS = 2,  // default requested
  parameter int ADDR_BITS = 2   // default depth=4
)(
  // Write domain
  input  logic                  wr_clk,
  input  logic                  wr_rst_n,
  input  logic                  wr_en,
  input  logic [DATA_BITS-1:0]  wr_data,
  output logic                  full,

  // Read domain
  input  logic                  rd_clk,
  input  logic                  rd_rst_n,
  input  logic                  rd_en,
  output logic [DATA_BITS-1:0]  rd_data,
  output logic                  empty
);

  localparam int PTR_BITS = ADDR_BITS + 1;

  // Write pointer signals
  logic [PTR_BITS-1:0] wr_bin,  wr_gray;
  logic [PTR_BITS-1:0] wr_bin_n, wr_gray_n;

  // Read pointer signals
  logic [PTR_BITS-1:0] rd_bin,  rd_gray;
  logic [PTR_BITS-1:0] rd_bin_n, rd_gray_n;

  // Synced Gray pointers
  logic [PTR_BITS-1:0] rd_gray_wclk; // rd_gray synchronized into write clock domain
  logic [PTR_BITS-1:0] wr_gray_rclk; // wr_gray synchronized into read clock domain

  // Accept conditions (only advance pointer when op is accepted)
  logic wr_accept, rd_accept;
  assign wr_accept = wr_en && !full;
  assign rd_accept = rd_en && !empty;

  // ----------------------------
  // Pointer generators
  // ----------------------------
  gray_ptr #(.PTR_BITS(PTR_BITS)) u_wr_ptr (
    .clk       (wr_clk),
    .rst_n     (wr_rst_n),
    .inc       (wr_accept),
    .bin       (wr_bin),
    .gray      (wr_gray),
    .bin_next  (wr_bin_n),
    .gray_next (wr_gray_n)
  );

  gray_ptr #(.PTR_BITS(PTR_BITS)) u_rd_ptr (
    .clk       (rd_clk),
    .rst_n     (rd_rst_n),
    .inc       (rd_accept),
    .bin       (rd_bin),
    .gray      (rd_gray),
    .bin_next  (rd_bin_n),
    .gray_next (rd_gray_n)
  );

  // ----------------------------
  // Dual-clock memory
  // ----------------------------
  fifo_mem_1r1w #(
    .DATA_BITS(DATA_BITS),
    .ADDR_BITS(ADDR_BITS)
  ) u_mem (
    .wr_clk  (wr_clk),
    .wr_en   (wr_accept),
    .wr_addr (wr_bin[ADDR_BITS-1:0]),
    .wr_data (wr_data),

    .rd_clk  (rd_clk),
    .rd_en   (rd_accept),
    .rd_addr (rd_bin[ADDR_BITS-1:0]),
    .rd_data (rd_data)
  );

  // ----------------------------
  // Cross-domain pointer sync (Gray)
  // ----------------------------
  cdc_sync2 #(.WIDTH(PTR_BITS)) u_sync_rd_to_wr (
    .clk   (wr_clk),
    .rst_n (wr_rst_n),
    .d     (rd_gray),
    .q     (rd_gray_wclk)
  );

  cdc_sync2 #(.WIDTH(PTR_BITS)) u_sync_wr_to_rd (
    .clk   (rd_clk),
    .rst_n (rd_rst_n),
    .d     (wr_gray),
    .q     (wr_gray_rclk)
  );

  // ----------------------------
  // FULL logic (write domain)
  // full when next write gray == synced read gray with top two bits inverted
  // ----------------------------
  logic [PTR_BITS-1:0] rd_gray_wclk_inv;

  always_comb begin
    rd_gray_wclk_inv = rd_gray_wclk;

    // Standard async FIFO full detection in Gray space:
    // invert the top 2 bits (works when PTR_BITS >= 2; which it is for ADDR_BITS>=1)
    rd_gray_wclk_inv[PTR_BITS-1 -: 2] = ~rd_gray_wclk[PTR_BITS-1 -: 2];
  end

  always_ff @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
      full <= 1'b0;
    end else begin
      full <= (wr_gray_n == rd_gray_wclk_inv);
    end
  end

  // ----------------------------
  // EMPTY logic (read domain)
  // empty when next read gray == synced write gray
  // ----------------------------
  always_ff @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      empty <= 1'b1;
    end else begin
      empty <= (rd_gray_n == wr_gray_rclk);
    end
  end

endmodule
