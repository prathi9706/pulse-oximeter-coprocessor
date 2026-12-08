`timescale 1ns / 1ps
// =============================================================================
// Module      : carry_save_accumulator  (true structural carry-save design)
// Description : 24-bit accumulator kept in REDUNDANT carry-save form.
//
//   Two state registers hold the running total as   total = S + C
//     S[23:0] : sum vector
//     C[23:0] : carry vector (already weight-shifted: C[0] is always 0)
//
//   Every enabled cycle one row of 3:2 compressors adds the new product:
//     (S, C, P)  ->  sum_i = S[i]^C[i]^P[i] ,  carry into bit i+1
//   The feedback loop is therefore ONE full-adder delay, independent of
//   width - no ripple carry inside the accumulation loop.
//
//   A structural 24-bit ripple adder (final carry-propagate adder, CPA)
//   outside the loop converts S + C into the binary accumulated_pulse.
//   Arithmetic is modulo 2^24 (carry out of bit 23 is discarded).
//
//   Bits 0-15 receive product bits -> full adders.
//   Bits 16-23 receive constant 0  -> half adders (no tied-off inputs).
//   Every cell is instantiated explicitly; no '+' operator, no generate loops.
// =============================================================================


// ==========================================
// 1. Auxiliary Half Adder for CSA
// ==========================================
module csa_half_adder(a, b, sum, cout);
    input a, b;
    output sum, cout;

    xor xor_1(sum, a, b);
    and and_1(cout, a, b);
endmodule


// ==========================================
// 2. Auxiliary Full Adder for CSA
// ==========================================
module csa_full_adder(a, b, cin, sum, cout);
    input a, b, cin;
    output sum, cout;

    wire x, y, z;

    csa_half_adder h1(a, b, x, y);
    csa_half_adder h2(x, cin, sum, z);
    or or_1(cout, z, y);
endmodule


// ==========================================
// 3. Carry-Save Accumulator Datapath
// ==========================================
module carry_save_accumulator (
    input  wire        clk,               // System clock (gated_clk)
    input  wire        reset_n,           // Asynchronous active-low reset
    input  wire        enable,            // Accumulate this cycle
    input  wire [15:0] mult_product,      // 16-bit product from multiplier

    output wire [23:0] accumulated_pulse  // Binary total = S + C
);

    // Redundant-form state registers
    reg  [23:0] sum_reg;     // S
    reg  [23:0] carry_reg;   // C (bit 0 always 0)

    // Outputs of the 3:2 compressor row
    wire [23:0] csa_s;       // new sum vector
    wire [23:0] csa_c;       // carry out of each bit (goes to bit i+1)

    // Outputs of the final carry-propagate adder
    wire [23:0] cpa_c;       // ripple carry chain

    // -------------------------------------------------------------------------
    // Step 1: 3:2 compressor row  (S + C + P -> new S, new C)
    // -------------------------------------------------------------------------
    csa_full_adder csa_fa0 (sum_reg[0], carry_reg[0], mult_product[0], csa_s[0], csa_c[0]);
    csa_full_adder csa_fa1 (sum_reg[1], carry_reg[1], mult_product[1], csa_s[1], csa_c[1]);
    csa_full_adder csa_fa2 (sum_reg[2], carry_reg[2], mult_product[2], csa_s[2], csa_c[2]);
    csa_full_adder csa_fa3 (sum_reg[3], carry_reg[3], mult_product[3], csa_s[3], csa_c[3]);
    csa_full_adder csa_fa4 (sum_reg[4], carry_reg[4], mult_product[4], csa_s[4], csa_c[4]);
    csa_full_adder csa_fa5 (sum_reg[5], carry_reg[5], mult_product[5], csa_s[5], csa_c[5]);
    csa_full_adder csa_fa6 (sum_reg[6], carry_reg[6], mult_product[6], csa_s[6], csa_c[6]);
    csa_full_adder csa_fa7 (sum_reg[7], carry_reg[7], mult_product[7], csa_s[7], csa_c[7]);
    csa_full_adder csa_fa8 (sum_reg[8], carry_reg[8], mult_product[8], csa_s[8], csa_c[8]);
    csa_full_adder csa_fa9 (sum_reg[9], carry_reg[9], mult_product[9], csa_s[9], csa_c[9]);
    csa_full_adder csa_fa10 (sum_reg[10], carry_reg[10], mult_product[10], csa_s[10], csa_c[10]);
    csa_full_adder csa_fa11 (sum_reg[11], carry_reg[11], mult_product[11], csa_s[11], csa_c[11]);
    csa_full_adder csa_fa12 (sum_reg[12], carry_reg[12], mult_product[12], csa_s[12], csa_c[12]);
    csa_full_adder csa_fa13 (sum_reg[13], carry_reg[13], mult_product[13], csa_s[13], csa_c[13]);
    csa_full_adder csa_fa14 (sum_reg[14], carry_reg[14], mult_product[14], csa_s[14], csa_c[14]);
    csa_full_adder csa_fa15 (sum_reg[15], carry_reg[15], mult_product[15], csa_s[15], csa_c[15]);
    csa_half_adder csa_ha16 (sum_reg[16], carry_reg[16], csa_s[16], csa_c[16]);
    csa_half_adder csa_ha17 (sum_reg[17], carry_reg[17], csa_s[17], csa_c[17]);
    csa_half_adder csa_ha18 (sum_reg[18], carry_reg[18], csa_s[18], csa_c[18]);
    csa_half_adder csa_ha19 (sum_reg[19], carry_reg[19], csa_s[19], csa_c[19]);
    csa_half_adder csa_ha20 (sum_reg[20], carry_reg[20], csa_s[20], csa_c[20]);
    csa_half_adder csa_ha21 (sum_reg[21], carry_reg[21], csa_s[21], csa_c[21]);
    csa_half_adder csa_ha22 (sum_reg[22], carry_reg[22], csa_s[22], csa_c[22]);
    csa_half_adder csa_ha23 (sum_reg[23], carry_reg[23], csa_s[23], csa_c[23]);
    // csa_c[23] is the carry out of bit 23: discarded (modulo 2^24)

    // -------------------------------------------------------------------------
    // Step 2: State registers (hold when enable = 0)
    // -------------------------------------------------------------------------
    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            sum_reg   <= 24'd0;
            carry_reg <= 24'd0;
        end else if (enable) begin
            sum_reg   <= csa_s;
            carry_reg <= {csa_c[22:0], 1'b0};   // weight shift: carry of bit i -> bit i+1
        end
    end

    // -------------------------------------------------------------------------
    // Step 3: Final carry-propagate adder  accumulated_pulse = S + C
    //         (carry_reg[0] is 0, so bit 0 needs only a half adder)
    // -------------------------------------------------------------------------
    csa_half_adder cpa_ha0 (sum_reg[0], carry_reg[0], accumulated_pulse[0], cpa_c[0]);
    csa_full_adder cpa_fa1 (sum_reg[1], carry_reg[1], cpa_c[0], accumulated_pulse[1], cpa_c[1]);
    csa_full_adder cpa_fa2 (sum_reg[2], carry_reg[2], cpa_c[1], accumulated_pulse[2], cpa_c[2]);
    csa_full_adder cpa_fa3 (sum_reg[3], carry_reg[3], cpa_c[2], accumulated_pulse[3], cpa_c[3]);
    csa_full_adder cpa_fa4 (sum_reg[4], carry_reg[4], cpa_c[3], accumulated_pulse[4], cpa_c[4]);
    csa_full_adder cpa_fa5 (sum_reg[5], carry_reg[5], cpa_c[4], accumulated_pulse[5], cpa_c[5]);
    csa_full_adder cpa_fa6 (sum_reg[6], carry_reg[6], cpa_c[5], accumulated_pulse[6], cpa_c[6]);
    csa_full_adder cpa_fa7 (sum_reg[7], carry_reg[7], cpa_c[6], accumulated_pulse[7], cpa_c[7]);
    csa_full_adder cpa_fa8 (sum_reg[8], carry_reg[8], cpa_c[7], accumulated_pulse[8], cpa_c[8]);
    csa_full_adder cpa_fa9 (sum_reg[9], carry_reg[9], cpa_c[8], accumulated_pulse[9], cpa_c[9]);
    csa_full_adder cpa_fa10 (sum_reg[10], carry_reg[10], cpa_c[9], accumulated_pulse[10], cpa_c[10]);
    csa_full_adder cpa_fa11 (sum_reg[11], carry_reg[11], cpa_c[10], accumulated_pulse[11], cpa_c[11]);
    csa_full_adder cpa_fa12 (sum_reg[12], carry_reg[12], cpa_c[11], accumulated_pulse[12], cpa_c[12]);
    csa_full_adder cpa_fa13 (sum_reg[13], carry_reg[13], cpa_c[12], accumulated_pulse[13], cpa_c[13]);
    csa_full_adder cpa_fa14 (sum_reg[14], carry_reg[14], cpa_c[13], accumulated_pulse[14], cpa_c[14]);
    csa_full_adder cpa_fa15 (sum_reg[15], carry_reg[15], cpa_c[14], accumulated_pulse[15], cpa_c[15]);
    csa_full_adder cpa_fa16 (sum_reg[16], carry_reg[16], cpa_c[15], accumulated_pulse[16], cpa_c[16]);
    csa_full_adder cpa_fa17 (sum_reg[17], carry_reg[17], cpa_c[16], accumulated_pulse[17], cpa_c[17]);
    csa_full_adder cpa_fa18 (sum_reg[18], carry_reg[18], cpa_c[17], accumulated_pulse[18], cpa_c[18]);
    csa_full_adder cpa_fa19 (sum_reg[19], carry_reg[19], cpa_c[18], accumulated_pulse[19], cpa_c[19]);
    csa_full_adder cpa_fa20 (sum_reg[20], carry_reg[20], cpa_c[19], accumulated_pulse[20], cpa_c[20]);
    csa_full_adder cpa_fa21 (sum_reg[21], carry_reg[21], cpa_c[20], accumulated_pulse[21], cpa_c[21]);
    csa_full_adder cpa_fa22 (sum_reg[22], carry_reg[22], cpa_c[21], accumulated_pulse[22], cpa_c[22]);
    csa_full_adder cpa_fa23 (sum_reg[23], carry_reg[23], cpa_c[22], accumulated_pulse[23], cpa_c[23]);
    // cpa_c[23] is discarded (modulo 2^24)

endmodule
