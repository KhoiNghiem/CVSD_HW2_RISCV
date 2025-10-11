module fmul #(
    parameter DATA_W = 32
)(
    input               i_en,
    input  [DATA_W-1:0] i_data_a,
    input  [DATA_W-1:0] i_data_b,
    output              valid,
    output [DATA_W-1:0] o_data
);

    wire        res_sign;
    wire        round_sticky;
    wire        msb_47_set;
    wire        is_zero;

    wire [8:0]  exp_unclamped;
    wire [8:0]  exp_sum9;

    wire [22:0] mantissa_out;
    wire [23:0] mant_a_24, mant_b_24;

    wire [47:0] prod_48, prod_norm_48;

    // Explicit declarations for previously implicit nets
    wire        is_exception;
    wire        is_overflow;
    wire        is_underflow;

    // Result sign
    assign res_sign = i_data_a[31] ^ i_data_b[31];

    // Exception if either exponent == 255
    assign is_exception = (&i_data_a[30:23]) | (&i_data_b[30:23]);

    // Hidden bit insertion
    assign mant_a_24 = (|i_data_a[30:23]) ? {1'b1, i_data_a[22:0]} : {1'b0, i_data_a[22:0]};
    assign mant_b_24 = (|i_data_b[30:23]) ? {1'b1, i_data_b[22:0]} : {1'b0, i_data_b[22:0]};

    // 24x24 product
    assign prod_48 = mant_a_24 * mant_b_24;

    // Normalization select (if MSB at bit 47 is 1, already normalized)
    assign msb_47_set = prod_48[47] ? 1'b1 : 1'b0;

    // Normalized product (shift left by 1 if MSB not set)
    assign prod_norm_48 = msb_47_set ? prod_48 : (prod_48 << 1);

    // Sticky (OR of low 23 bits for rounding)
    assign round_sticky = |prod_norm_48[22:0];

    // Final mantissa with round-to-nearest (ties-to-even style from original)
    assign mantissa_out = prod_norm_48[46:24] + (prod_norm_48[23] & round_sticky);

    // Exponent math
    assign exp_sum9      = i_data_a[30:23] + i_data_b[30:23];

    // Zero flag (kept exactly as original expression)
    assign is_zero = is_exception ? 1'b0
                     : (mantissa_out == 48'h0) & (exp_sum9 == 127) ? 1'b1
                     : 1'b0;

    assign exp_unclamped = exp_sum9 - 8'd127 + msb_47_set;

    // Overflow / underflow (kept as original)
    assign is_overflow  = ((exp_unclamped[8] & !exp_unclamped[7]) & !is_zero);
    assign is_underflow = ((exp_unclamped[8] &  exp_unclamped[7]) & !is_zero) ? 1'b1 : 1'b0;

    // Output pack (kept identical logic)
    assign o_data = i_en ? (is_exception ? {res_sign, 8'hFF, 23'h400000} :
                            is_zero      ? {res_sign, 31'd0} :
                            is_overflow  ? {res_sign, 8'hFF, 23'd0} :
                            is_underflow ? {res_sign, 31'd0} :
                                           {res_sign, exp_unclamped[7:0], mantissa_out})
                        : 32'd0;

    assign valid = i_en & ~(is_exception | is_overflow | is_underflow);

endmodule
