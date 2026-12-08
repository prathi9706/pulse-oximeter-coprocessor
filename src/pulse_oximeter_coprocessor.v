`timescale 1ns / 1ps
// =============================================================================
// Module      : pulse_oximeter_coprocessor  (top level)
//
//   Pipeline (one sample entering at clock edge k):
//     edge k   : icg_operand_isolation registers the operands      (v1 set)
//     edge k+1 : wallace_tree_multiplier registers the product     (v2 set)
//     edge k+2 : carry_save_accumulator adds the product
//
//   Rev 0.02 fixes:
//     * sample_valid is delayed through v1 -> v2 so the accumulator adds the
//       product that belongs to each sample (enable = v2).
//     * the gated clock runs while v1 or v2 is set, so the last two samples
//       of a burst are no longer stranded in the pipeline.
// =============================================================================
module pulse_oximeter_coprocessor (
    input  wire        clk,               // Master system clock
    input  wire        reset_n,           // Asynchronous active-low reset
    input  wire        sample_valid,      // New sensor sample this cycle
    input  wire [7:0]  red_ac_in,         // 8-bit Red Light AC sensor input
    input  wire [7:0]  ir_dc_in,          // 8-bit Infrared DC sensor input

    output wire        gated_clk,         // Low-power gated clock output
    output wire [15:0] mult_result,       // 16-bit product output
    output wire [23:0] accumulated_pulse  // Accumulated pulse value
);

    wire [7:0] red_ac_iso;
    wire [7:0] ir_dc_iso;

    // ==========================================
    // Valid pipeline (runs on the free-running clock)
    // ==========================================
    reg  valid_iso;    // v1: isolated operands hold a real sample
    reg  valid_mult;   // v2: mult_result holds a real product
    wire pipe_busy;

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            valid_iso  <= 1'b0;
            valid_mult <= 1'b0;
        end else begin
            valid_iso  <= sample_valid;
            valid_mult <= valid_iso;
        end
    end

    or busy_or (pipe_busy, valid_iso, valid_mult);

    // ==========================================
    // Submodule 1: ICG & Operand Isolation
    // ==========================================
    icg_operand_isolation u_icg_iso (
        .clk         (clk),
        .reset_n     (reset_n),
        .sample_valid(sample_valid),
        .clk_en      (pipe_busy),
        .red_ac_in   (red_ac_in),
        .ir_dc_in    (ir_dc_in),
        .gated_clk   (gated_clk),
        .red_ac_out  (red_ac_iso),
        .ir_dc_out   (ir_dc_iso)
    );

    // ==========================================
    // Submodule 2: Wallace-Tree Multiplier (gated clock)
    // ==========================================
    wallace_tree_multiplier u_multiplier (
        .clk        (gated_clk),
        .reset_n    (reset_n),
        .red_ac_iso (red_ac_iso),
        .ir_dc_iso  (ir_dc_iso),
        .mult_result(mult_result)
    );

    // ==========================================
    // Submodule 3: Carry-Save Accumulator (gated clock)
    // ==========================================
    carry_save_accumulator u_accumulator (
        .clk              (gated_clk),
        .reset_n          (reset_n),
        .enable           (valid_mult),
        .mult_product     (mult_result),
        .accumulated_pulse(accumulated_pulse)
    );

endmodule
