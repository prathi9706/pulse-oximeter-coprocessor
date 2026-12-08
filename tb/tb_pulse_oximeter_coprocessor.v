`timescale 1ns / 1ps
// =============================================================================
// Testbench : tb_pulse_oximeter_coprocessor   (top-level, end-to-end)
// DUT       : pulse_oximeter_coprocessor
//             icg_operand_isolation -> wallace_tree_multiplier -> carry_save_accumulator
// Checks against the SPECIFICATION (not against the DUT's own timing):
//   1) reset: all outputs 0, gated_clk idle
//   2) idle: no gated_clk pulses and no switching on the multiplier inputs
//   3) single burst of samples: the last product reaches mult_result, and once
//      the pipeline drains accumulated_pulse has grown by the sum of ALL products
//   4) several random bursts separated by idle gaps
//   5) one long continuous stream of 200 samples
//   6) maximum-value stress (255 x 255) for overflow-free operation
// Inputs are driven 1 ns after each rising clk edge.
// =============================================================================
module tb_pulse_oximeter_coprocessor;

    reg         clk;
    reg         reset_n;
    reg         sample_valid;
    reg  [7:0]  red_ac_in;
    reg  [7:0]  ir_dc_in;
    wire        gated_clk;
    wire [15:0] mult_result;
    wire [23:0] accumulated_pulse;

    parameter DRAIN_CYCLES = 6;      // generous time for the pipeline to empty

    reg  [23:0] ref_sum;             // sum of valid products sent in this test
    reg  [23:0] acc_start;           // accumulator value when this test began
    reg  [23:0] acc_delta;
    reg  [15:0] last_product;
    integer errors, checks, i, burst, n_samples;
    integer gated_edges, iso_toggles;
    reg     seen_last;               // last product of the burst reached mult_result

    pulse_oximeter_coprocessor dut (
        .clk              (clk),
        .reset_n          (reset_n),
        .sample_valid     (sample_valid),
        .red_ac_in        (red_ac_in),
        .ir_dc_in         (ir_dc_in),
        .gated_clk        (gated_clk),
        .mult_result      (mult_result),
        .accumulated_pulse(accumulated_pulse)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---------------- Activity monitors ----------------
    always @(posedge gated_clk) gated_edges = gated_edges + 1;
    always @(dut.red_ac_iso or dut.ir_dc_iso) iso_toggles = iso_toggles + 1;

    // The newest product must reach mult_result at some point while draining.
    always @(posedge clk) #2
        if (reset_n && mult_result === last_product) seen_last = 1'b1;

    // ---------------- Stimulus helpers ----------------
    task send_sample;
        input [7:0] r;
        input [7:0] ir;
        begin
            @(posedge clk); #1;
            sample_valid = 1'b1;
            red_ac_in    = r;
            ir_dc_in     = ir;
            ref_sum      = ref_sum + r * ir;
            last_product = r * ir;
            n_samples    = n_samples + 1;
            seen_last    = 1'b0;
        end
    endtask

    task go_idle;
        input integer n;
        begin
            @(posedge clk); #1;
            sample_valid = 1'b0;
            red_ac_in    = $random;     // garbage on the bus must be isolated
            ir_dc_in     = $random;
            repeat (n - 1) @(posedge clk);
        end
    endtask

    // Start a new test: remember the accumulator so each test is independent.
    task begin_test;
        begin
            acc_start = accumulated_pulse;
            ref_sum   = 24'd0;
            n_samples = 0;
        end
    endtask

    task check_after_drain;
        input [8*32-1:0] label;
        begin
            acc_delta = accumulated_pulse - acc_start;   // modulo 2^24, like the DUT
            checks = checks + 2;
            if (acc_delta !== ref_sum) begin
                errors = errors + 1;
                $display("[FAIL] %0s: %0d samples, accumulated %0d, expected %0d (missing %0d)",
                         label, n_samples, acc_delta, ref_sum, ref_sum - acc_delta);
            end else
                $display("[PASS] %0s: %0d samples, accumulated %0d",
                         label, n_samples, acc_delta);
            if (!seen_last) begin
                errors = errors + 1;
                $display("[FAIL] %0s: last product %0d never appeared on mult_result",
                         label, last_product);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_pulse_oximeter_coprocessor.vcd");
        $dumpvars(0, tb_pulse_oximeter_coprocessor);

        errors = 0; checks = 0; ref_sum = 0; last_product = 0;
        gated_edges = 0; iso_toggles = 0; n_samples = 0; acc_start = 0; seen_last = 0;
        reset_n = 1'b0; sample_valid = 1'b0;
        red_ac_in = 8'd0; ir_dc_in = 8'd0;

        // ---------------- Test 1: reset ----------------
        red_ac_in = 8'd200; ir_dc_in = 8'd200; sample_valid = 1'b1;
        repeat (4) @(posedge clk); #1;
        checks = checks + 1;
        if (mult_result !== 0 || accumulated_pulse !== 0 || gated_edges !== 0) begin
            errors = errors + 1;
            $display("[FAIL] Reset: mult=%0d acc=%0d gated_edges=%0d",
                     mult_result, accumulated_pulse, gated_edges);
        end else
            $display("[PASS] Test 1: reset -> outputs 0, gated_clk idle");
        sample_valid = 1'b0;
        @(negedge clk); reset_n = 1'b1;

        // ---------------- Test 2: idle power check ----------------
        gated_edges = 0; iso_toggles = 0;
        for (i = 0; i < 20; i = i + 1) begin
            @(posedge clk); #1;
            red_ac_in = $random; ir_dc_in = $random;   // noisy, but not valid
        end
        checks = checks + 1;
        if (gated_edges != 0 || iso_toggles != 0) begin
            errors = errors + 1;
            $display("[FAIL] Idle: %0d gated_clk pulses, %0d isolated-bus toggles",
                     gated_edges, iso_toggles);
        end else
            $display("[PASS] Test 2: idle -> no gated_clk pulses, multiplier inputs frozen");

        // ---------------- Test 3: single burst ----------------
        // 10x1, 20x2, 30x3, 40x4 -> products 10, 40, 90, 160 -> sum 300
        begin_test;
        send_sample(8'd10, 8'd1);
        send_sample(8'd20, 8'd2);
        send_sample(8'd30, 8'd3);
        send_sample(8'd40, 8'd4);
        go_idle(DRAIN_CYCLES);
        check_after_drain("Test 3 single burst");

        // ---------------- Test 4: random bursts with gaps ----------------
        begin_test;
        for (burst = 0; burst < 10; burst = burst + 1) begin
            for (i = 0; i < 1 + ($random & 7); i = i + 1)
                send_sample($random, $random);
            go_idle(DRAIN_CYCLES + ($random & 3));
        end
        check_after_drain("Test 4 random bursts");

        // ---------------- Test 5: long continuous stream ----------------
        begin_test;
        for (i = 0; i < 200; i = i + 1)
            send_sample($random, $random);
        go_idle(DRAIN_CYCLES);
        check_after_drain("Test 5 200-sample stream");

        // ---------------- Test 6: maximum-value stress ----------------
        begin_test;
        for (i = 0; i < 50; i = i + 1)
            send_sample(8'd255, 8'd255);
        go_idle(DRAIN_CYCLES);
        check_after_drain("Test 6 255x255 stress");

        $display("------------------------------------------------------");
        if (errors == 0)
            $display("ALL TESTS PASSED  (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d errors out of %0d checks", errors, checks);
        $display("------------------------------------------------------");
        $finish;
    end

endmodule
