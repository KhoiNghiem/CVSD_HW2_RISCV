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
    wire sign        = i_data_a[31];
    wire [7:0] exp   = i_data_a[30:23];
    wire [22:0] frac = i_data_a[22:0];

    //======================================================
    // Constants
    //======================================================
    localparam signed [8:0]  BIAS     = 9'sd127;
    localparam signed [31:0] INT_MAX  = 32'sh7FFFFFFF;
    localparam signed [31:0] INT_MIN  = -32'sd2147483648;

    //======================================================
    // Derived fields
    //======================================================
    wire [23:0] mantissa = (exp == 8'd0) ? {1'b0, frac} : {1'b1, frac};
    wire signed [8:0] exp_unbias = $signed({1'b0, exp}) - BIAS;

    //======================================================
    // Working registers
    //======================================================
    reg [55:0] mag_full;        // extended mantissa for shifting
    reg [31:0] mag_rounded;     // integer magnitude after rounding
    reg guard, round_bit, sticky;
    reg round_up;
    integer shift;

    integer k;
    reg [55:0] shifted_val;
    reg [55:0] mask;

    reg [5:0] shift_amt;

    always @(*) begin
        fcvt_error  = 1'b0;
        o_data      = 32'd0;

        if (!fcvt_en) begin
            o_data = 32'd0;
        end 
        else begin
            //==================================================
            // Handle special cases
            //==================================================
            if (exp == 8'hFF) begin
                // NaN or ±Inf
                fcvt_error = 1'b1;
                o_data = sign ? INT_MIN : INT_MAX;
            end 
            else if (exp < 8'd127) begin
                // |value| < 1 → result 0
                o_data = 32'd0;
            end 
            else if (exp > 8'd158) begin
                // Overflow (exponent too large)
                fcvt_error = 1'b1;
                o_data = sign ? INT_MIN : INT_MAX;
            end 
            else begin
                //==================================================
                // Normalized number conversion
                //==================================================
                shift = exp_unbias - 9'sd23; // mantissa has 23 fractional bits

                if (shift >= 0) begin
                    // Shift left → integer grows
                    // shift_amt = shift[5:0];
                    mag_full = {32'd0, mantissa} << shift;
                    mag_rounded = mag_full[31:0];
                    guard = 1'b0;
                    round_bit = 1'b0;
                    sticky = 1'b0;
                end 
                else begin
                    // Shift right → fractional part exists → rounding needed
                    
                    k = -shift;

                    mag_full = {32'd0, mantissa};

                    if (k >= 56) begin
                        mag_rounded = 32'd0;
                        guard = 1'b0;
                        round_bit = 1'b0;
                        sticky = |mag_full;
                    end 
                    else begin
                        shifted_val = mag_full >> k;
                        mag_rounded = shifted_val[31:0];

                        // --- FIXED SAFE GRS EXTRACTION ---
                        if (k == 0) begin
                            guard  = 1'b0;
                            round_bit = 1'b0;
                            sticky = 1'b0;
                        end 
                        else if (k == 1) begin
                            guard  = mag_full[0];
                            round_bit = 1'b0;
                            sticky = 1'b0;
                        end 
                        else if (k == 2) begin
                            guard  = mag_full[1];
                            round_bit = mag_full[0];
                            sticky = 1'b0;
                        end 
                        else begin
                            guard  = mag_full[k-1];
                            round_bit = mag_full[k-2];
                            if (k >= 56)
                                sticky = |mag_full;
                            else begin
                                mask = (56'd1 << (k-2)) - 56'd1; // 56-bit safe mask
                                sticky = |(mag_full & mask);                    // Round to nearest even (ties to even)
                                round_up = guard & (round_bit | sticky | mag_rounded[0]);
                                mag_rounded = mag_rounded + round_up;
                            end
                        end
                    end


                end

                //==================================================
                // Apply sign & saturation
                //==================================================
                if (~sign) begin
                    // positive
                    if (mag_rounded > INT_MAX) begin
                        fcvt_error = 1'b1;
                        o_data = INT_MAX;
                    end 
                    else begin
                        o_data = mag_rounded;
                    end
                end 
                else begin
                    // negative
                    if (mag_rounded > 32'd2147483648) begin
                        fcvt_error = 1'b1;
                        o_data = INT_MIN;
                    end 
                    else if (mag_rounded == 32'd2147483648) begin
                        o_data = INT_MIN; // exact -2^31
                    end 
                    else begin
                        o_data = -$signed(mag_rounded);
                    end
                end
            end
        end
    end
endmodule
