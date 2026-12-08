`timescale 1ns / 1ps
// =============================================================================
// Testbench : tb_carry_save_accumulator
// DUT       : carry_save_accumulator (24-bit accumulator, enable-gated)
// Checks    : 1) reset clears the accumulator
//             2) enable = 0 holds the value (no accumulation)
//             3) directed additions (0, 1, max product 65025)
//             4) 500 random products with random enable vs. reference model
//             5) 24-bit wrap-around (overflow) behaviour
//             6) asynchronous reset mid-accumulation
// Also unit-tests the csa_half_adder / csa_full_adder cells exhaustively.
// =============================================================================
module tb_carry_save_accumulator;

    reg         clk;
    reg         reset_n;
    reg         enable;
    reg  [15:0] mult_product;
    wire [23:0] accumulated_pulse;

    reg  [23:0] ref_acc;          // reference model
    integer errors;
    integer checks;
    integer i;

    carry_save_accumulator dut (
        .clk              (clk),
        .reset_n          (reset_n),
        .enable           (enable),
        .mult_product     (mult_product),
        .accumulated_pulse(accumulated_pulse)
    );

    // ---- Adder cell unit test (exhaustive truth tables) ----
    reg  ta, tb, tc;
    wire ha_s, ha_c, fa_s, fa_c;
    csa_half_adder u_ha (ta, tb, ha_s, ha_c);
    csa_full_adder u_fa (ta, tb, tc, fa_s, fa_c);

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Drive one cycle, update the reference model, compare after the edge.
    task step;
        input        en;
        input [15:0] prod;
        begin
            @(negedge clk);
            enable       = en;
            mult_product = prod;
            @(posedge clk);
            if (en) ref_acc = ref_acc + {8'h00, prod};
            #1;
            checks = checks + 1;
            if (accumulated_pulse !== ref_acc) begin
                errors = errors + 1;
                if (errors <= 20)
                    $display("[FAIL] %0t ns: en=%b prod=%0d acc=%0d, expected %0d",
                             $time, en, prod, accumulated_pulse, ref_acc);
            end
        end
    endtask

    initial begin
        $dumpfile("tb_carry_save_accumulator.vcd");
        $dumpvars(0, tb_carry_save_accumulator);

        errors = 0; checks = 0;

        // ---------------- Test 0: adder cells ----------------
        for (i = 0; i < 8; i = i + 1) begin
            {ta, tb, tc} = i[2:0];
            #1;
            checks = checks + 2;
            if ({ha_c, ha_s} !== ta + tb) begin
                errors = errors + 1;
                $display("[FAIL] half adder %b+%b -> c=%b s=%b", ta, tb, ha_c, ha_s);
            end
            if ({fa_c, fa_s} !== ta + tb + tc) begin
                errors = errors + 1;
                $display("[FAIL] full adder %b+%b+%b -> c=%b s=%b", ta, tb, tc, fa_c, fa_s);
            end
        end
        if (errors == 0) $display("[PASS] Test 0: csa_half_adder / csa_full_adder truth tables");

        // ---------------- Test 1: reset ----------------
        reset_n = 1'b0; enable = 1'b1; mult_product = 16'd1234;
        ref_acc = 24'd0;
        repeat (3) @(posedge clk);
        #1;
        checks = checks + 1;
        if (accumulated_pulse !== 24'd0) begin
            errors = errors + 1;
            $display("[FAIL] Reset: acc = %0d, expected 0", accumulated_pulse);
        end else
            $display("[PASS] Test 1: reset holds accumulator at 0");
        @(negedge clk); reset_n = 1'b1; enable = 1'b0;

        // ---------------- Test 2: hold when disabled ----------------
        step(1'b1, 16'd500);
        for (i = 0; i < 10; i = i + 1) step(1'b0, $random);
        if (errors == 0) $display("[PASS] Test 2: enable=0 holds value (acc = %0d)", accumulated_pulse);

        // ---------------- Test 3: directed additions ----------------
        step(1'b1, 16'd0);
        step(1'b1, 16'd1);
        step(1'b1, 16'd150);       // 10 x 15
        step(1'b1, 16'd65025);     // 255 x 255
        step(1'b1, 16'hFFFF);      // largest 16-bit value
        if (errors == 0) $display("[PASS] Test 3: directed additions (acc = %0d)", accumulated_pulse);

        // ---------------- Test 4: random accumulation ----------------
        for (i = 0; i < 500; i = i + 1) step($random, $random);
        if (errors == 0) $display("[PASS] Test 4: 500 random cycles match reference (acc = %0d)", accumulated_pulse);

        // ---------------- Test 5: 24-bit overflow / wrap-around ----------------
        // Drive the max product until the 24-bit register wraps at least once.
        for (i = 0; i < 300; i = i + 1) step(1'b1, 16'd65025);
        if (errors == 0) $display("[PASS] Test 5: wraps modulo 2^24 correctly (acc = %0d)", accumulated_pulse);

        // ---------------- Test 6: async reset mid-run ----------------
        @(posedge clk); #3;
        reset_n = 1'b0; #1;
        checks = checks + 1;
        if (accumulated_pulse !== 24'd0) begin
            errors = errors + 1;
            $display("[FAIL] Async reset: acc = %0d, expected 0", accumulated_pulse);
        end else
            $display("[PASS] Test 6: asynchronous reset clears accumulator immediately");
        ref_acc = 24'd0;
        #10 reset_n = 1'b1;

        $display("------------------------------------------------------");
        if (errors == 0)
            $display("ALL TESTS PASSED  (%0d checks)", checks);
        else
            $display("TESTS FAILED: %0d errors out of %0d checks", errors, checks);
        $display("------------------------------------------------------");
        $finish;
    end

endmodule
