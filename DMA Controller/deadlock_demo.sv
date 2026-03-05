// =============================================================================
// deadlock_demo.sv
// =============================================================================
// Two-channel DMA controller with a shared arbiter.
//
// DEADLOCK SCENARIO:
//   Channel A holds a lock on the write bus and is waiting for Channel B
//   to release the read bus before it can complete its transfer and release.
//   Channel B holds a lock on the read bus and is waiting for Channel A
//   to release the write bus before it can complete its transfer and release.
//   Neither can proceed — classic circular wait deadlock.
//
// The deadlock is reachable because:
//   1. Channel A acquires write_grant first, then requests read_grant
//   2. Channel B acquires read_grant first, then requests write_grant
//   3. If both acquire their first grant simultaneously, neither can get
//      their second grant and both are stuck waiting forever
//
// This is a hardware analogue of the dining philosophers problem.
// =============================================================================

`timescale 1ns/1ps

// -----------------------------------------------------------------------------
// Shared resource arbiter
// Grants exclusive access to one requester at a time.
// A channel must explicitly release before another can acquire.
// -----------------------------------------------------------------------------
module arbiter (
    input  logic clk,
    input  logic rst,

    // Channel A
    input  logic a_req,
    input  logic a_release,
    output logic a_grant,

    // Channel B
    input  logic b_req,
    input  logic b_release,
    output logic b_grant
);
    typedef enum logic [1:0] {
        FREE,
        GRANTED_A,
        GRANTED_B
    } arb_state_t;

    arb_state_t state;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state   <= FREE;
            a_grant <= 1'b0;
            b_grant <= 1'b0;
        end else begin
            case (state)
                FREE: begin
                    // Channel A gets priority when both request simultaneously
                    if (a_req) begin
                        state   <= GRANTED_A;
                        a_grant <= 1'b1;
                        b_grant <= 1'b0;
                    end else if (b_req) begin
                        state   <= GRANTED_B;
                        b_grant <= 1'b1;
                        a_grant <= 1'b0;
                    end
                end
                GRANTED_A: begin
                    if (a_release) begin
                        state   <= FREE;
                        a_grant <= 1'b0;
                        // Immediately grant to B if it was waiting
                        if (b_req) begin
                            state   <= GRANTED_B;
                            b_grant <= 1'b1;
                        end
                    end
                end
                GRANTED_B: begin
                    if (b_release) begin
                        state   <= FREE;
                        b_grant <= 1'b0;
                        // Immediately grant to A if it was waiting
                        if (a_req) begin
                            state   <= GRANTED_A;
                            a_grant <= 1'b1;
                        end
                    end
                end
            endcase
        end
    end

endmodule


// -----------------------------------------------------------------------------
// DMA Channel
// Performs a read-then-write transfer.
// Must hold BOTH the read bus and write bus simultaneously to complete.
// Acquires them in a fixed order — this is the deadlock root cause.
// -----------------------------------------------------------------------------
module dma_channel #(
    // If ACQUIRE_READ_FIRST=1, acquires read bus first then write bus
    // If ACQUIRE_READ_FIRST=0, acquires write bus first then read bus
    parameter int ACQUIRE_READ_FIRST = 1
) (
    input  logic clk,
    input  logic rst,

    // Trigger
    input  logic start,

    // Read bus arbiter interface
    output logic read_req,
    output logic read_release,
    input  logic read_grant,

    // Write bus arbiter interface
    output logic write_req,
    output logic write_release,
    input  logic write_grant,

    // Status
    output logic busy,
    output logic done
);

    typedef enum logic [2:0] {
        IDLE,
        ACQUIRE_FIRST,   // waiting for first resource
        ACQUIRE_SECOND,  // holding first, waiting for second
        TRANSFER,        // holding both, doing transfer
        RELEASE,         // releasing both resources
        COMPLETE
    } chan_state_t;

    chan_state_t state;
    logic [3:0] transfer_count;

    // Which resource is acquired first depends on parameter
    logic first_grant, second_grant;

    assign first_grant  = ACQUIRE_READ_FIRST ? read_grant  : write_grant;
    assign second_grant = ACQUIRE_READ_FIRST ? write_grant : read_grant;

    always_ff @(posedge clk or posedge rst) begin
        if (rst) begin
            state          <= IDLE;
            read_req       <= 1'b0;
            read_release   <= 1'b0;
            write_req      <= 1'b0;
            write_release  <= 1'b0;
            busy           <= 1'b0;
            done           <= 1'b0;
            transfer_count <= '0;
        end else begin
            // Default — deassert pulses
            read_release  <= 1'b0;
            write_release <= 1'b0;
            done          <= 1'b0;

            case (state)
                IDLE: begin
                    if (start) begin
                        state <= ACQUIRE_FIRST;
                        busy  <= 1'b1;
                        // Request first resource
                        if (ACQUIRE_READ_FIRST) begin
                            read_req  <= 1'b1;
                            write_req <= 1'b0;
                        end else begin
                            write_req <= 1'b1;
                            read_req  <= 1'b0;
                        end
                    end
                end

                ACQUIRE_FIRST: begin
                    // Waiting for first grant
                    if (first_grant) begin
                        state <= ACQUIRE_SECOND;
                        // Now request second resource while holding first
                        // THIS IS THE DEADLOCK POINT:
                        // If the other channel already holds the second
                        // resource and is also waiting for our first resource,
                        // neither can proceed.
                        if (ACQUIRE_READ_FIRST) begin
                            write_req <= 1'b1;  // request write while holding read
                        end else begin
                            read_req  <= 1'b1;  // request read while holding write
                        end
                    end
                end

                ACQUIRE_SECOND: begin
                    // Holding first resource, waiting for second
                    // DEADLOCK STATE — if the other channel holds the second
                    // resource and is in its own ACQUIRE_SECOND waiting for
                    // our first resource, we are stuck here forever
                    if (second_grant) begin
                        state          <= TRANSFER;
                        transfer_count <= 4'd8;  // simulate 8-cycle transfer
                    end
                end

                TRANSFER: begin
                    if (transfer_count > 0) begin
                        transfer_count <= transfer_count - 1;
                    end else begin
                        state <= RELEASE;
                    end
                end

                RELEASE: begin
                    read_release  <= 1'b1;
                    write_release <= 1'b1;
                    read_req      <= 1'b0;
                    write_req     <= 1'b0;
                    state         <= COMPLETE;
                end

                COMPLETE: begin
                    busy  <= 1'b0;
                    done  <= 1'b1;
                    state <= IDLE;
                end
            endcase
        end
    end

endmodule


// -----------------------------------------------------------------------------
// Top level — two DMA channels sharing read and write bus arbiters
//
// DEADLOCK PATH:
//   Cycle N:   Both channels receive start=1
//   Cycle N+1: Channel A requests read_bus (ACQUIRE_READ_FIRST=1)
//              Channel B requests write_bus (ACQUIRE_READ_FIRST=0)
//   Cycle N+2: Channel A granted read_bus, requests write_bus
//              Channel B granted write_bus, requests read_bus
//   Cycle N+3: Channel A stuck in ACQUIRE_SECOND waiting for write_bus
//              Channel B stuck in ACQUIRE_SECOND waiting for read_bus
//              write_bus held by Channel B — won't release until it gets read_bus
//              read_bus held by Channel A — won't release until it gets write_bus
//              DEADLOCK
// -----------------------------------------------------------------------------
module deadlock_demo (
    input  logic clk,
    input  logic rst,

    // Start both channels simultaneously to trigger deadlock
    input  logic start_a,
    input  logic start_b,

    output logic busy_a,
    output logic busy_b,
    output logic done_a,
    output logic done_b
);

    // Read bus arbiter signals
    logic a_read_req,   a_read_release,  a_read_grant;
    logic b_read_req,   b_read_release,  b_read_grant;

    // Write bus arbiter signals
    logic a_write_req,  a_write_release, a_write_grant;
    logic b_write_req,  b_write_release, b_write_grant;

    // Read bus arbiter — shared between both channels
    arbiter read_bus_arb (
        .clk       (clk),
        .rst       (rst),
        .a_req     (a_read_req),
        .a_release (a_read_release),
        .a_grant   (a_read_grant),
        .b_req     (b_read_req),
        .b_release (b_read_release),
        .b_grant   (b_read_grant)
    );

    // Write bus arbiter — shared between both channels
    arbiter write_bus_arb (
        .clk       (clk),
        .rst       (rst),
        .a_req     (a_write_req),
        .a_release (a_write_release),
        .a_grant   (a_write_grant),
        .b_req     (b_write_req),
        .b_release (b_write_release),
        .b_grant   (b_write_grant)
    );

    // Channel A: acquires READ bus first, then WRITE bus
    dma_channel #(.ACQUIRE_READ_FIRST(1)) channel_a (
        .clk           (clk),
        .rst           (rst),
        .start         (start_a),
        .read_req      (a_read_req),
        .read_release  (a_read_release),
        .read_grant    (a_read_grant),
        .write_req     (a_write_req),
        .write_release (a_write_release),
        .write_grant   (a_write_grant),
        .busy          (busy_a),
        .done          (done_a)
    );

    // Channel B: acquires WRITE bus first, then READ bus
    // Opposite order from Channel A — this is what makes deadlock possible
    dma_channel #(.ACQUIRE_READ_FIRST(0)) channel_b (
        .clk           (clk),
        .rst           (rst),
        .start         (start_b),
        .read_req      (b_read_req),
        .read_release  (b_read_release),
        .read_grant    (b_read_grant),
        .write_req     (b_write_req),
        .write_release (b_write_release),
        .write_grant   (b_write_grant),
        .busy          (busy_b),
        .done          (done_b)
    );

endmodule
