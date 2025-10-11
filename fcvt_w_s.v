//==========================================================
//  FCVT.W.S — Floating-point (single, IEEE-754) → int32 (signed)
//  Round mode: Round to Nearest, ties to Even (RNE)
//==========================================================

module fcvt_w_s #(
    parameter DATA_W = 32
)(
    input  [DATA_W-1:0] i_data_a,   // IEEE-754 single-precision input
    input               fcvt_en,    // enable conversion
    output reg [DATA_W-1:0] o_data, // signed 32-bit output
    output reg          fcvt_error  // 1 if NaN, Inf, or overflow
);
    //======================================================
    // IEEE-754 field extraction
    //======================================================
    wire        sign = i_data_a[31];
    wire [7:0]  exp  = i_data_a[30:23];
    wire [22:0] frac = i_data_a[22:0];

    //======================================================
    // Constants (32-bit to avoid width-mismatch in arithmetic)
    //======================================================
    localparam signed [31:0] BIAS32       = 32'sd127;
    localparam signed [31:0] FRAC_BITS32  = 32'sd23;
    localparam signed [31:0] INT_MAX      = 32'sh7FFF_FFFF;
    localparam signed [31:0] INT_MIN      = -32'sd2147483648;

    //======================================================
    // Derived fields
    //======================================================
    wire [23:0]       mantissa    = (exp == 8'd0) ? {1'b0, frac} : {1'b1, frac};
    // zero-extend exp to 32 bits, then subtract bias in 32-bit signed domain
    wire signed [31:0] exp_unbias = $signed({24'd0, exp}) - BIAS32;

    //======================================================
    // Working registers
    //======================================================
    reg  [55:0] mag_full;        // extended mantissa for shifting
    reg  [31:0] mag_rounded;     // integer magnitude after rounding
    reg         guard, round_bit, sticky;
    reg         round_up;

    integer     shift;           // 32-bit signed, can be negative
    integer     k;               // DON'T use for indexing directly

    reg  [55:0] shifted_val;
    reg  [55:0] mask;
    reg  [5:0]  k_idx;           // 0..55, safe for indexing mag_full[]

    //======================================================
    // Main combinational
    //======================================================
    always @(*) begin
        // defaults (avoid latches / X)
        fcvt_error  = 1'b0;
        o_data      = 32'd0;

        round_up    = 1'b0;
        guard       = 1'b0;
        round_bit   = 1'b0;
        sticky      = 1'b0;

        mag_full    = 56'd0;
        mag_rounded = 32'd0;
        shifted_val = 56'd0;
        mask        = 56'd0;
        k_idx       = 6'd0;

        if (!fcvt_en) begin
            o_data = 32'd0;
        end else begin
            //==================================================
            // Special cases
            //==================================================
            if (exp == 8'hFF) begin
                // NaN or ±Inf
                fcvt_error = 1'b1;
                o_data     = sign ? INT_MIN : INT_MAX;
            end else if (exp < 8'd127) begin
                // |value| < 1 → result 0
                o_data     = 32'd0;
            end else if (exp > 8'd158) begin
                // Overflow (exponent too large)
                fcvt_error = 1'b1;
                o_data     = sign ? INT_MIN : INT_MAX;
            end else begin
                //==================================================
                // Normalized number conversion
                //==================================================
                // **Fix width**: compute in 32-bit domain
                shift = exp_unbias - FRAC_BITS32; // 32-bit signed result

                if (shift >= 0) begin
                    // Shift left → integer grows
                    mag_full    = {32'd0, mantissa} << shift;
                    mag_rounded = mag_full[31:0];
                    // guard/round_bit/sticky keep 0
                end else begin
                    // Shift right → fractional part exists → rounding needed
                    k        = -shift;           // > 0
                    mag_full = {32'd0, mantissa};

                    if (k >= 56) begin
                        // Right shift >= 56 → becomes 0, sticky = |mag_full|
                        mag_rounded = 32'd0;
                        sticky      = |mag_full;
                    end else begin
                        // Use 6-bit index for safe bit selects
                        k_idx       = k;
                        shifted_val = mag_full >> k_idx;
                        mag_rounded = shifted_val[31:0];

                        // --- G, R, S extraction (safe) ---
                        if (k_idx == 6'd0) begin
                            // (unreachable when shift<0, keep for completeness)
                        end else if (k_idx == 6'd1) begin
                            guard     = mag_full[0];
                        end else if (k_idx == 6'd2) begin
                            guard     = mag_full[1];
                            round_bit = mag_full[0];
                        end else begin
                            // k_idx >= 3
                            guard     = mag_full[k_idx-1];
                            round_bit = mag_full[k_idx-2];
                            // Sticky = OR of lower bits (k_idx-3 .. 0)
                            mask      = (56'd1 << (k_idx-2)) - 56'd1;
                            sticky    = |(mag_full & mask);
                        end

                        // Round to nearest, ties to even
                        round_up    = guard & (round_bit | sticky | mag_rounded[0]);
                        mag_rounded = mag_rounded + round_up;
                    end
                end

                //==================================================
                // Apply sign & saturation
                //==================================================
                if (~sign) begin
                    // positive
                    if (mag_rounded > INT_MAX) begin
                        fcvt_error = 1'b1;
                        o_data     = INT_MAX;
                    end else begin
                        o_data     = mag_rounded;
                    end
                end else begin
                    // negative
                    if (mag_rounded > 32'd2147483648) begin
                        fcvt_error = 1'b1;
                        o_data     = INT_MIN;
                    end else if (mag_rounded == 32'd2147483648) begin
                        o_data     = INT_MIN; // exact -2^31
                    end else begin
                        o_data     = -$signed(mag_rounded);
                    end
                end
            end
        end
    end
endmodule
