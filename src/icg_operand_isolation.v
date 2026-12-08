`timescale 1ns / 1ps
// =============================================================================
// Module      : icg_operand_isolation
// Description : Glitch-free integrated clock gating + operand isolation.
//
//   Rev 0.02 : the clock-gating enable is now a separate input (clk_en) so the
//              gated clock keeps running until the multiplier/accumulator
//              pipeline has drained. Operand isolation still follows
//              sample_valid.
// =============================================================================
module icg_operand_isolation (
    input  wire       clk,          // Master system clock
    input  wire       reset_n,      // Asynchronous active-low reset
    input  wire       sample_valid, // Active sensor data this cycle (isolation)
    input  wire       clk_en,       // Pipeline busy -> enable gated clock
    input  wire [7:0] red_ac_in,    // Raw 8-bit Red Light AC input
    input  wire [7:0] ir_dc_in,     // Raw 8-bit Infrared DC input

    output wire       gated_clk,    // Low-power gated clock output
    output reg  [7:0] red_ac_out,   // Isolated 8-bit Red Light AC output
    output reg  [7:0] ir_dc_out     // Isolated 8-bit Infrared DC output
);

    // ==========================================
    // 1. Glitch-Free Integrated Clock Gating (ICG)
    // ==========================================
    reg latch_out;

    // Enable is captured on the falling edge and held stable for the whole
    // high phase of clk, so gated_clk can never glitch or be truncated.
    always @(negedge clk or negedge reset_n) begin
        if (!reset_n)
            latch_out <= 1'b0;
        else
            latch_out <= clk_en;
    end

    and icg_and (gated_clk, clk, latch_out);

    // ==========================================
    // 2. Operand Isolation Logic
    // ==========================================
    // When sample_valid is low, clamp operands to 8'h00 so the downstream
    // Wallace-tree multiplier sees no switching activity.
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            red_ac_out <= 8'h00;
            ir_dc_out  <= 8'h00;
        end else if (sample_valid) begin
            red_ac_out <= red_ac_in;
            ir_dc_out  <= ir_dc_in;
        end else begin
            red_ac_out <= 8'h00;
            ir_dc_out  <= 8'h00;
        end
    end

endmodule
