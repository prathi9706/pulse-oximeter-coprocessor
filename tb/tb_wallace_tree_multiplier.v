`timescale 1ns / 1ps
// =============================================================================
// Testbench : tb_wallace_tree_multiplier
// DUT       : wallace_tree_multiplier (8x8 unsigned, registered 16-bit output)
// Checks    : 1) asynchronous reset clears mult_result
//             2) directed corner cases (0, 1, 255, powers of two, etc.)
//             3) EXHAUSTIVE test of all 65,536 input pairs against a
//                reference product, with 1-cycle register latency
//             4) reset asserted mid-operation
// Waveform  : tb_wallace_tree_multiplier.vcd  (ports only by default;
//             compile with -DFULL_VCD to dump every internal net for power)
// =============================================================================
module tb_wallace_tree_multiplier;

    reg         clk;
    reg         reset_n;
    reg  [7:0]  red_ac_iso;
    reg  [7:0]  ir_dc_iso;
    wire [15:0] mult_result;

    integer errors;
    integer checks;
    integer a, b;

    wallace_tree_multiplier dut (
        .clk        (clk),
        .reset_n    (reset_n),
        .red_ac_iso (red_ac_iso),
        .ir_dc_iso  (ir_dc_iso),
        .mult_result(mult_result)
    );

    // 100 MHz clock
    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Apply one operand pair, clock it in, and compare against the reference.
    task apply_and_check;
        input [7:0] x;
        input [7:0] y;
        reg   [15:0] expected;
        begin
            red_ac_iso = x;
            ir_dc_iso  = y;
            expected   = x * y;           // reference model (testbench only)
            @(posedge clk);
            #1;                           // let the register settle
            checks = checks + 1;
            if (mult_result !== expected) begin
                errors = errors + 1;
                if (errors <= 20)
                    $display("[FAIL] %0t ns: %0d x %0d = %0d, expected %0d",
                             $time, x, y, mult_result, expected);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_wallace_tree_multiplier.vcd");
`ifdef FULL_VCD
        $dumpvars(0, tb_wallace_tree_multiplier);
`else
        $dumpvars(1, tb_wallace_tree_multiplier);
`endif

        errors = 0;
        checks = 0;
        reset_n    = 1'b0;
        red_ac_iso = 8'd0;
        ir_dc_iso  = 8'd0;

        // ---------------- Test 1: reset ----------------
        // Drive non-zero operands during reset; output must stay 0.
        red_ac_iso = 8'd200;
        ir_dc_iso  = 8'd100;
        repeat (3) @(posedge clk);
        #1;
        checks = checks + 1;
        if (mult_result !== 16'd0) begin
            errors = errors + 1;
            $display("[FAIL] Reset: mult_result = %0d, expected 0", mult_result);
        end else
            $display("[PASS] Test 1: reset holds mult_result at 0");

        @(negedge clk);
        reset_n = 1'b1;

        // ---------------- Test 2: directed corner cases ----------------
        apply_and_check(8'd0,   8'd0);
        apply_and_check(8'd0,   8'd255);
        apply_and_check(8'd255, 8'd0);
        apply_and_check(8'd1,   8'd1);
        apply_and_check(8'd1,   8'd255);
        apply_and_check(8'd255, 8'd1);
        apply_and_check(8'd10,  8'd15);    // 150
        apply_and_check(8'd255, 8'd255);   // 65025
        apply_and_check(8'd128, 8'd128);   // 16384
        apply_and_check(8'd128, 8'd2);
        apply_and_check(8'd170, 8'd85);    // 10101010 x 01010101
        apply_and_check(8'd85,  8'd170);
        apply_and_check(8'd127, 8'd129);
        apply_and_check(8'd16,  8'd16);
        if (errors == 0)
            $display("[PASS] Test 2: %0d directed corner cases", checks - 1);

        // ---------------- Test 3: exhaustive ----------------
        for (a = 0; a < 256; a = a + 1)
            for (b = 0; b < 256; b = b + 1)
                apply_and_check(a[7:0], b[7:0]);
        if (errors == 0)
            $display("[PASS] Test 3: exhaustive 65536 input pairs");

        // ---------------- Test 4: reset mid-operation ----------------
        red_ac_iso = 8'd99;
        ir_dc_iso  = 8'd77;
        @(posedge clk); #1;
        #2 reset_n = 1'b0;               // asynchronous: no clock edge needed
        #1;
        checks = checks + 1;
        if (mult_result !== 16'd0) begin
            errors = errors + 1;
            $display("[FAIL] Async reset: mult_result = %0d, expected 0", mult_result);
        end else
            $display("[PASS] Test 4: asynchronous reset clears output immediately");
        #10 reset_n = 1'b1;

        // ---------------- Summary ----------------
        $display("------------------------------------------------------");
        if (errors == 0)
            $display("ALL TESTS PASSED  (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d errors out of %0d checks", errors, checks);
        $display("------------------------------------------------------");
        $finish;
    end

endmodule
