`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.07.2026 19:23:56
// Design Name: 
// Module Name: evm_fsm
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


// ============================================================
// Project  : Electronic Voting Machine (EVM)
// Module   : evm_fsm (Top-Level)
// Features : 6 Candidates | FSM-controlled | Anti-double-vote
//            Admin Interlock | Hardware Winner Detection
// ============================================================

// ============================================================
// Project  : Electronic Voting Machine (EVM)
// Module   : evm_fsm (Top-Level)
// Features : 6 Candidates | FSM-controlled | Anti-double-vote
//            Admin Interlock | Hardware Winner Detection
// Vivado-compatible Verilog (no local regs in named blocks)
// ============================================================

module evm_fsm (
    input  wire        clk,
    input  wire        rst_n,          // Active-low reset

    // Admin control
    input  wire        admin_activate, // Election officer key
    input  wire        admin_close,    // Close voting session

    // Candidate vote buttons (6 candidates)
    input  wire [5:0]  vote_btn,       // vote_btn[0]=C1 ... vote_btn[5]=C6

    // Status outputs
    output reg  [2:0]  state_out,      // Current FSM state
    output reg         vote_accepted,  // Pulses HIGH for 1 clk when vote counted
    output reg         voting_active,  // HIGH when voting is open
    output reg         results_ready,  // HIGH when results are displayed

    // Vote counts (8-bit each, max 255 votes per candidate)
    output reg  [7:0]  count_c1,
    output reg  [7:0]  count_c2,
    output reg  [7:0]  count_c3,
    output reg  [7:0]  count_c4,
    output reg  [7:0]  count_c5,
    output reg  [7:0]  count_c6,

    // Winner output
    output reg  [2:0]  winner,         // 1-6 = winning candidate, 0 = tie
    output reg  [7:0]  winner_votes    // Winning vote count
);

    // --------------------------------------------------------
    // FSM State Encoding (Gray code for glitch reduction)
    // --------------------------------------------------------
    localparam [2:0]
        STATE_IDLE       = 3'b000,
        STATE_VOTING     = 3'b001,
        STATE_PROCESSING = 3'b011,
        STATE_RESULTS    = 3'b010,
        STATE_LOCKOUT    = 3'b110;

    reg [2:0] current_state, next_state;

    // --------------------------------------------------------
    // Internal registers
    // --------------------------------------------------------
    reg [5:0] vote_btn_prev;
    reg [5:0] vote_captured;
    reg       processing_done;

    // Module-level temporaries for winner computation
    // (Vivado requires regs declared at module scope, not inside begin:end blocks)
    reg [7:0] w_max_val;
    reg [2:0] w_max_cand;
    reg       w_is_tie;

    // --------------------------------------------------------
    // Sequential block: state + counters + winner
    // --------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_state   <= STATE_IDLE;
            count_c1        <= 8'd0;
            count_c2        <= 8'd0;
            count_c3        <= 8'd0;
            count_c4        <= 8'd0;
            count_c5        <= 8'd0;
            count_c6        <= 8'd0;
            vote_btn_prev   <= 6'd0;
            vote_captured   <= 6'd0;
            processing_done <= 1'b0;
            vote_accepted   <= 1'b0;
            winner          <= 3'd0;
            winner_votes    <= 8'd0;

        end else begin
            current_state   <= next_state;
            vote_btn_prev   <= vote_btn;
            processing_done <= 1'b0;
            vote_accepted   <= 1'b0;

            // ---- Capture rising edge of vote button (VOTING state only) ----
            if (current_state == STATE_VOTING) begin
                if ((vote_btn & ~vote_btn_prev) != 6'd0) begin
                    // Anti-double-vote: strict if-else priority chain
                    // Only ONE candidate is captured per clock edge
                    if      (vote_btn[0] & ~vote_btn_prev[0]) vote_captured <= 6'b000001;
                    else if (vote_btn[1] & ~vote_btn_prev[1]) vote_captured <= 6'b000010;
                    else if (vote_btn[2] & ~vote_btn_prev[2]) vote_captured <= 6'b000100;
                    else if (vote_btn[3] & ~vote_btn_prev[3]) vote_captured <= 6'b001000;
                    else if (vote_btn[4] & ~vote_btn_prev[4]) vote_captured <= 6'b010000;
                    else if (vote_btn[5] & ~vote_btn_prev[5]) vote_captured <= 6'b100000;
                end
            end

            // ---- Increment counter in PROCESSING state ----
            if (current_state == STATE_PROCESSING && !processing_done) begin
                case (vote_captured)
                    6'b000001: count_c1 <= count_c1 + 8'd1;
                    6'b000010: count_c2 <= count_c2 + 8'd1;
                    6'b000100: count_c3 <= count_c3 + 8'd1;
                    6'b001000: count_c4 <= count_c4 + 8'd1;
                    6'b010000: count_c5 <= count_c5 + 8'd1;
                    6'b100000: count_c6 <= count_c6 + 8'd1;
                    default:   ; // No valid vote
                endcase
                processing_done <= 1'b1;
                vote_accepted   <= 1'b1;
                vote_captured   <= 6'd0;
            end

            // ---- Clear counters when session resets to IDLE ----
            if (next_state == STATE_IDLE && current_state == STATE_RESULTS) begin
                count_c1     <= 8'd0;
                count_c2     <= 8'd0;
                count_c3     <= 8'd0;
                count_c4     <= 8'd0;
                count_c5     <= 8'd0;
                count_c6     <= 8'd0;
                winner       <= 3'd0;
                winner_votes <= 8'd0;
            end

            // ---- Compute winner every cycle while in RESULTS state ----
            // Uses module-level regs w_max_val, w_max_cand, w_is_tie
            // This is a multi-variable magnitude comparator in hardware
            if (current_state == STATE_RESULTS) begin
                // First pass: find maximum vote count
                w_max_val  = 8'd0;
                w_max_cand = 3'd0;
                if (count_c1 > w_max_val) begin w_max_val = count_c1; w_max_cand = 3'd1; end
                if (count_c2 > w_max_val) begin w_max_val = count_c2; w_max_cand = 3'd2; end
                if (count_c3 > w_max_val) begin w_max_val = count_c3; w_max_cand = 3'd3; end
                if (count_c4 > w_max_val) begin w_max_val = count_c4; w_max_cand = 3'd4; end
                if (count_c5 > w_max_val) begin w_max_val = count_c5; w_max_cand = 3'd5; end
                if (count_c6 > w_max_val) begin w_max_val = count_c6; w_max_cand = 3'd6; end

                // Second pass: tie detection
                w_is_tie = 1'b0;
                if (w_max_val > 8'd0) begin
                    if ((count_c1 == w_max_val) && (w_max_cand != 3'd1)) w_is_tie = 1'b1;
                    if ((count_c2 == w_max_val) && (w_max_cand != 3'd2)) w_is_tie = 1'b1;
                    if ((count_c3 == w_max_val) && (w_max_cand != 3'd3)) w_is_tie = 1'b1;
                    if ((count_c4 == w_max_val) && (w_max_cand != 3'd4)) w_is_tie = 1'b1;
                    if ((count_c5 == w_max_val) && (w_max_cand != 3'd5)) w_is_tie = 1'b1;
                    if ((count_c6 == w_max_val) && (w_max_cand != 3'd6)) w_is_tie = 1'b1;
                end

                winner       <= w_is_tie ? 3'd0 : w_max_cand;
                winner_votes <= w_max_val;
            end

        end
    end

    // --------------------------------------------------------
    // Combinational: Next-state logic
    // --------------------------------------------------------
    always @(*) begin
        next_state = current_state;

        case (current_state)
            STATE_IDLE: begin
                if (admin_activate)
                    next_state = STATE_VOTING;
                else if (|vote_btn)        // Vote without admin key -> LOCKOUT
                    next_state = STATE_LOCKOUT;
            end

            STATE_VOTING: begin
                if (admin_close)
                    next_state = STATE_RESULTS;
                else if (|(vote_btn & ~vote_btn_prev))
                    next_state = STATE_PROCESSING;
            end

            STATE_PROCESSING: begin
                if (processing_done)
                    next_state = STATE_VOTING;
            end

            STATE_RESULTS: begin
                if (admin_activate && admin_close)  // Both signals -> reset session
                    next_state = STATE_IDLE;
            end

            STATE_LOCKOUT: begin
                next_state = STATE_LOCKOUT;  // Only hw reset recovers
            end

            default: next_state = STATE_IDLE;
        endcase
    end

    // --------------------------------------------------------
    // Output logic (combinational)
    // --------------------------------------------------------
    always @(*) begin
        state_out     = current_state;
        voting_active = (current_state == STATE_VOTING ||
                         current_state == STATE_PROCESSING);
        results_ready = (current_state == STATE_RESULTS);
    end

endmodule
ev
