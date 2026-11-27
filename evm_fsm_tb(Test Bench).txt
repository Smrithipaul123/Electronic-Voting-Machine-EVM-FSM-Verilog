`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 01.07.2026 19:27:57
// Design Name: 
// Module Name: evm_fsm_tb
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
// Module   : evm_fsm_tb (Testbench)
// Vivado-compatible: no $dumpfile, no inline integer init,
//                    no local regs in named blocks
// ============================================================

`timescale 1ns / 1ps

module evm_fsm_tb;

    // ---- DUT signals ----
    reg        clk;
    reg        rst_n;
    reg        admin_activate;
    reg        admin_close;
    reg [5:0]  vote_btn;

    wire [2:0] state_out;
    wire       vote_accepted;
    wire       voting_active;
    wire       results_ready;
    wire [7:0] count_c1, count_c2, count_c3, count_c4, count_c5, count_c6;
    wire [2:0] winner;
    wire [7:0] winner_votes;

    // ---- Test counters (NO inline initialisation - Vivado requirement) ----
    integer pass_count;
    integer fail_count;

    // ---- Instantiate DUT ----
    evm_fsm dut (
        .clk           (clk),
        .rst_n         (rst_n),
        .admin_activate(admin_activate),
        .admin_close   (admin_close),
        .vote_btn      (vote_btn),
        .state_out     (state_out),
        .vote_accepted (vote_accepted),
        .voting_active (voting_active),
        .results_ready (results_ready),
        .count_c1      (count_c1),
        .count_c2      (count_c2),
        .count_c3      (count_c3),
        .count_c4      (count_c4),
        .count_c5      (count_c5),
        .count_c6      (count_c6),
        .winner        (winner),
        .winner_votes  (winner_votes)
    );

    // ---- Clock: 10 ns period (100 MHz) ----
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---- Task: cast one vote ----
    task cast_vote;
        input [5:0] btn;
        begin
            @(posedge clk); #1;
            vote_btn = btn;
            @(posedge clk); #1;
            vote_btn = 6'd0;
            repeat(3) @(posedge clk);
        end
    endtask

    // ---- Task: self-checking assertion ----
    task check;
        input [199:0] test_name; // fixed width - Vivado requires constant port widths
        input         condition;
        begin
            if (condition) begin
                $display("  [PASS] %0s", test_name);
                pass_count = pass_count + 1;
            end else begin
                $display("  [FAIL] %0s", test_name);
                fail_count = fail_count + 1;
            end
        end
    endtask

    // ---- Main test sequence ----
    initial begin
        // Initialise counters here (not inline) - Vivado-safe
        pass_count = 0;
        fail_count = 0;

        // Initialise inputs
        rst_n          = 1'b0;
        admin_activate = 1'b0;
        admin_close    = 1'b0;
        vote_btn       = 6'd0;

        $display("=======================================================");
        $display("  EVM FSM Testbench  -  6 Candidates");
        $display("=======================================================");

        repeat(4) @(posedge clk);
        rst_n = 1'b1;
        @(posedge clk); #1;

        // ------------------------------------------------
        $display("\n--- TEST 1: Reset / IDLE State ---");
        check("System starts in IDLE       ", state_out == 3'b000);
        check("voting_active=0 at reset    ", voting_active == 1'b0);
        check("results_ready=0 at reset    ", results_ready == 1'b0);

        // ------------------------------------------------
        $display("\n--- TEST 2: Admin Interlock ---");
        // Voter presses button without admin key -> LOCKOUT
        vote_btn = 6'b000001;
        @(posedge clk); #1;
        vote_btn = 6'd0;
        @(posedge clk); #1;
        check("Unauth vote -> LOCKOUT      ", state_out == 3'b110);

        // Hardware reset recovers from LOCKOUT
        rst_n = 1'b0; repeat(2) @(posedge clk); rst_n = 1'b1;
        @(posedge clk); #1;
        check("Reset clears LOCKOUT->IDLE  ", state_out == 3'b000);

        // ------------------------------------------------
        $display("\n--- TEST 3: Admin Activation ---");
        admin_activate = 1'b1;
        @(posedge clk); #1;
        admin_activate = 1'b0;
        @(posedge clk); #1;
        check("Admin key -> VOTING         ", state_out == 3'b001);
        check("voting_active=1 in VOTING   ", voting_active == 1'b1);

        // ------------------------------------------------
        $display("\n--- TEST 4: Normal Voting (6 candidates) ---");
        repeat(5) cast_vote(6'b000001); // C1: 5 votes
        repeat(3) cast_vote(6'b000010); // C2: 3 votes
        repeat(4) cast_vote(6'b000100); // C3: 4 votes
        repeat(1) cast_vote(6'b001000); // C4: 1 vote
        repeat(2) cast_vote(6'b010000); // C5: 2 votes
        repeat(6) cast_vote(6'b100000); // C6: 6 votes

        check("C1 count = 5                ", count_c1 == 8'd5);
        check("C2 count = 3                ", count_c2 == 8'd3);
        check("C3 count = 4                ", count_c3 == 8'd4);
        check("C4 count = 1                ", count_c4 == 8'd1);
        check("C5 count = 2                ", count_c5 == 8'd2);
        check("C6 count = 6                ", count_c6 == 8'd6);
        check("Still VOTING after votes    ", state_out == 3'b001);

        // ------------------------------------------------
        $display("\n--- TEST 5: Anti-Double-Vote ---");
        // C1 + C2 pressed simultaneously -> only ONE counted (priority to C1)
        @(posedge clk); #1;
        vote_btn = 6'b000011;
        @(posedge clk); #1;
        vote_btn = 6'd0;
        repeat(3) @(posedge clk);
        // 21 previous + 1 new = 22 total (not 23)
        check("Only 1 vote on double-press ",
              (count_c1+count_c2+count_c3+count_c4+count_c5+count_c6) == 8'd22);
        check("Still VOTING after dbl-press", state_out == 3'b001);

        // ------------------------------------------------
        $display("\n--- TEST 6: Close Voting / Winner ---");
        admin_close = 1'b1;
        @(posedge clk); #1;
        admin_close = 1'b0;
        repeat(5) @(posedge clk); #1;
        check("Admin close -> RESULTS      ", state_out == 3'b010);
        check("results_ready = 1           ", results_ready == 1'b1);
        check("voting_active=0 in RESULTS  ", voting_active == 1'b0);

        repeat(2) @(posedge clk); #1;
        // C1 grabbed the double-vote (priority), so C1=6, C6=6 -> TIE
        check("C1=C6=6 -> TIE (winner=0)  ", winner == 3'd0);
        check("winner_votes = 6            ", winner_votes == 8'd6);
        $display("  TIE: C1 and C6 both have %0d votes", winner_votes);

        // ------------------------------------------------
        $display("\n--- TEST 7: Tie Detection (fresh session) ---");
        rst_n = 1'b0; repeat(2) @(posedge clk); rst_n = 1'b1;
        @(posedge clk); #1;
        admin_activate = 1'b1; @(posedge clk); #1; admin_activate = 1'b0;
        @(posedge clk); #1;
        repeat(3) cast_vote(6'b000001); // C1: 3
        repeat(3) cast_vote(6'b000010); // C2: 3  -> TIE
        admin_close = 1'b1; @(posedge clk); #1; admin_close = 1'b0;
        repeat(5) @(posedge clk); #1;
        check("Tie -> winner = 0           ", winner == 3'd0);
        $display("  winner=%0d (0=TIE), winner_votes=%0d", winner, winner_votes);

        // ------------------------------------------------
        $display("\n--- TEST 8: Session Reset ---");
        admin_activate = 1'b1; admin_close = 1'b1;
        @(posedge clk); #1;
        admin_activate = 1'b0; admin_close = 1'b0;
        @(posedge clk); #1;
        check("RESULTS->IDLE on dual admin ", state_out == 3'b000);

        // ------------------------------------------------
        $display("\n--- TEST 9: New Clean Session ---");
        admin_activate = 1'b1; @(posedge clk); #1; admin_activate = 1'b0;
        @(posedge clk); #1;
        check("New session in VOTING       ", state_out == 3'b001);
        cast_vote(6'b001000); // C4
        cast_vote(6'b001000); // C4
        admin_close = 1'b1; @(posedge clk); #1; admin_close = 1'b0;
        repeat(5) @(posedge clk); #1;
        check("New session winner = C4     ", winner == 3'd4);
        check("C4 wins with 2 votes        ", winner_votes == 8'd2);
        $display("  C4=%0d votes, Winner=Candidate %0d", count_c4, winner);

        // ------------------------------------------------
        $display("\n=======================================================");
        $display("  RESULTS: %0d PASSED  |  %0d FAILED", pass_count, fail_count);
        $display("=======================================================");
        if (fail_count == 0)
            $display("  ALL TESTS PASSED - Design verified!");
        else
            $display("  SOME TESTS FAILED - Check waveform.");
        $finish;
    end

    // ---- Timeout watchdog ----
    initial begin
        #500000;
        $display("[TIMEOUT] Simulation exceeded limit!");
        $finish;
    end

endmodule
