`timescale 1ns / 1ps
// =============================================================================
// Testbench : tb_icg_operand_isolation
// DUT       : icg_operand_isolation (Rev 0.02, separate clk_en input)
// Checks    : 1) reset: outputs 0, gated_clk held low
//             2) idle: outputs clamp to 8'h00, clock gated off
//             3) sample_valid = 1: inputs pass through on the next posedge
//             4) N enabled cycles -> exactly N gated_clk pulses
//             5) clk_en toggled during the clk-high phase -> no glitch
//             6) clk_en toggled during the clk-low phase  -> no glitch
//             7) clk_en and sample_valid act independently
//             Glitch monitor (always on): every gated_clk edge must coincide
//             with a clk edge, and gated_clk is never high while clk is low.
// =============================================================================
module tb_icg_operand_isolation;

    reg        clk;
    reg        reset_n;
    reg        sample_valid;
    reg        clk_en;
    reg  [7:0] red_ac_in;
    reg  [7:0] ir_dc_in;
    wire       gated_clk;
    wire [7:0] red_ac_out;
    wire [7:0] ir_dc_out;

    integer errors;
    integer checks;
    integer gated_edges;
    integer i;
    time    last_clk_rise;
    time    last_clk_fall;

    icg_operand_isolation dut (
        .clk         (clk),
        .reset_n     (reset_n),
        .sample_valid(sample_valid),
        .clk_en      (clk_en),
        .red_ac_in   (red_ac_in),
        .ir_dc_in    (ir_dc_in),
        .gated_clk   (gated_clk),
        .red_ac_out  (red_ac_out),
        .ir_dc_out   (ir_dc_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // -------------------- Glitch monitor --------------------
    always @(posedge clk) last_clk_rise = $time;
    always @(negedge clk) last_clk_fall = $time;

    always @(posedge gated_clk) begin
        gated_edges = gated_edges + 1;
        if ($time != last_clk_rise) begin
            errors = errors + 1;
            $display("[FAIL] %0t ns: gated_clk rose without a clk rising edge (glitch)", $time);
        end
    end

    always @(negedge gated_clk) begin
        if (reset_n && $time != last_clk_fall) begin
            errors = errors + 1;
            $display("[FAIL] %0t ns: gated_clk fell before clk fell (truncated pulse)", $time);
        end
    end

    always @(clk or gated_clk) begin
        #0;
        if (gated_clk === 1'b1 && clk === 1'b0) begin
            errors = errors + 1;
            $display("[FAIL] %0t ns: gated_clk high while clk low", $time);
        end
    end

    // -------------------- Check helper --------------------
    task check_outputs;
        input [7:0] exp_red;
        input [7:0] exp_ir;
        input [8*40-1:0] label;
        begin
            checks = checks + 1;
            if (red_ac_out !== exp_red || ir_dc_out !== exp_ir) begin
                errors = errors + 1;
                $display("[FAIL] %0t ns %0s: red=%0d ir=%0d, expected red=%0d ir=%0d",
                         $time, label, red_ac_out, ir_dc_out, exp_red, exp_ir);
            end
        end
    endtask

    // Inputs are driven 1 ns after the rising edge (realistic hold margin).
    task drive;
        input       v;
        input [7:0] r;
        input [7:0] ir;
        begin
            @(posedge clk); #1;
            sample_valid = v;
            clk_en       = v;
            red_ac_in    = r;
            ir_dc_in     = ir;
        end
    endtask

    initial begin
        $dumpfile("tb_icg_operand_isolation.vcd");
        $dumpvars(0, tb_icg_operand_isolation);

        errors = 0; checks = 0; gated_edges = 0;
        last_clk_rise = 0; last_clk_fall = 0;
        reset_n = 1'b0; sample_valid = 1'b0; clk_en = 1'b0;
        red_ac_in = 8'hAA; ir_dc_in = 8'h55;

        // ---------------- Test 1: reset ----------------
        sample_valid = 1'b1;                 // even with both high, reset dominates
        clk_en       = 1'b1;
        repeat (3) @(posedge clk);
        #1;
        check_outputs(8'h00, 8'h00, "reset");
        checks = checks + 1;
        if (gated_edges != 0) begin
            errors = errors + 1;
            $display("[FAIL] gated_clk toggled during reset (%0d edges)", gated_edges);
        end
        if (errors == 0) $display("[PASS] Test 1: reset clears outputs, gated_clk idle");

        sample_valid = 1'b0;
        clk_en       = 1'b0;
        @(negedge clk); reset_n = 1'b1;

        // ---------------- Test 2: isolation when idle ----------------
        drive(1'b0, 8'd123, 8'd45);
        @(posedge clk); #1;
        check_outputs(8'h00, 8'h00, "idle clamp");
        repeat (4) @(posedge clk);
        checks = checks + 1;
        if (gated_edges != 0) begin
            errors = errors + 1;
            $display("[FAIL] gated_clk toggled while idle (%0d edges)", gated_edges);
        end
        if (errors == 0) $display("[PASS] Test 2: idle -> outputs clamped to 0, clock gated off");

        // ---------------- Test 3: pass-through when valid ----------------
        for (i = 0; i < 20; i = i + 1) begin
            drive(1'b1, $random, $random);
            @(posedge clk); #0.5;            // just after the capturing edge
            check_outputs(red_ac_in, ir_dc_in, "pass-through");
        end
        if (errors == 0) $display("[PASS] Test 3: valid samples pass through after one clock");

        // ---------------- Test 4: gated clock count ----------------
        // Enable for exactly 8 cycles and count gated_clk pulses.
        drive(1'b0, 8'd0, 8'd0);
        repeat (3) @(posedge clk);
        gated_edges = 0;
        drive(1'b1, 8'd1, 8'd1);
        repeat (7) drive(1'b1, 8'd1, 8'd1);
        drive(1'b0, 8'd0, 8'd0);
        repeat (4) @(posedge clk);
        checks = checks + 1;
        if (gated_edges != 8) begin
            errors = errors + 1;
            $display("[FAIL] Expected 8 gated_clk pulses for 8 valid cycles, saw %0d", gated_edges);
        end else
            $display("[PASS] Test 4: 8 valid cycles -> exactly 8 gated_clk pulses");

        // ---------------- Test 5: valid toggling while clk is high ----------------
        // Change sample_valid at 2 ns into the high phase (non-ideal timing).
        // The negedge-captured enable must keep gated_clk clean.
        for (i = 0; i < 16; i = i + 1) begin
            @(posedge clk); #2;
            clk_en = $random;
        end
        clk_en = 1'b0;
        repeat (3) @(posedge clk);
        if (errors == 0) $display("[PASS] Test 5: no gated_clk glitches with enable changing mid-high-phase");

        // ---------------- Test 6: valid toggling while clk is low ----------------
        for (i = 0; i < 16; i = i + 1) begin
            @(negedge clk); #2;
            clk_en = $random;
        end
        clk_en = 1'b0;
        repeat (3) @(posedge clk);
        if (errors == 0) $display("[PASS] Test 6: no gated_clk glitches with enable changing in low phase");

        // ---------------- Test 7: clk_en and sample_valid are independent ----------------
        // (a) clock enabled, no valid data -> clock runs, operands stay clamped
        @(posedge clk); #1;
        clk_en = 1'b1; sample_valid = 1'b0; red_ac_in = 8'd77; ir_dc_in = 8'd66;
        gated_edges = 0;
        repeat (4) @(posedge clk);
        #1;
        check_outputs(8'h00, 8'h00, "clk_en=1 valid=0");
        checks = checks + 1;
        if (gated_edges < 3) begin
            errors = errors + 1;
            $display("[FAIL] clk_en=1 but only %0d gated_clk pulses", gated_edges);
        end
        // (b) valid data, clock disabled -> operands still captured, no gated pulses
        clk_en = 1'b0; sample_valid = 1'b1; red_ac_in = 8'd12; ir_dc_in = 8'd34;
        @(posedge clk);                       // let the enable latch clear
        gated_edges = 0;
        repeat (3) @(posedge clk);
        #1;
        check_outputs(8'd12, 8'd34, "clk_en=0 valid=1");
        checks = checks + 1;
        if (gated_edges != 0) begin
            errors = errors + 1;
            $display("[FAIL] clk_en=0 but saw %0d gated_clk pulses", gated_edges);
        end
        sample_valid = 1'b0;
        if (errors == 0) $display("[PASS] Test 7: clk_en and sample_valid act independently");

        $display("------------------------------------------------------");
        if (errors == 0)
            $display("ALL TESTS PASSED  (%0d checks, glitch monitor active throughout)", checks);
        else
            $display("TESTS FAILED: %0d errors out of %0d checks", errors, checks);
        $display("------------------------------------------------------");
        $finish;
    end

endmodule
