// Floating-point subtraction module
module fsub #(
    parameter DATA_W = 32,
    parameter FRAC_W = 23,
    parameter INT_W  = 9
)(
    input                         fsub_en,
    input  signed [DATA_W-1:0]    i_data_a,
    input  signed [DATA_W-1:0]    i_data_b,
    output reg signed [DATA_W-1:0] o_data,
    output reg                    fsub_invalid
);
    // ========= Internal signals (renamed for clarity) =========
    reg  signed [DATA_W-1:0] op_hi;              // operand with greater magnitude
    reg  signed [DATA_W-1:0] op_lo;              // operand with smaller magnitude
    reg  signed [DATA_W-1:0] packed_result;      

    reg  [FRAC_W*2+1:0] mant_hi_ext;             
    reg  [FRAC_W*2+1:0] mant_lo_ext;             
    reg  [FRAC_W*2+1:0] mant_lo_align;           
    reg  [FRAC_W*2+1:0] mant_diff;               
    reg  [FRAC_W*2+1:0] mant_norm;               
    reg  [FRAC_W*2+1:0] mant_rounded;            

    reg  [INT_W-2:0] exp_hi;                     // exponent of op_hi
    reg  [INT_W-2:0] exp_lo;                     // exponent of op_lo
    reg  [INT_W-2:0] exp_norm;                   // exponent after normalization
    reg  [INT_W-2:0] exp_final;                  // exponent after rounding carry correction

    wire [7:0]        lzc;                       // leading zero count of mant_diff
    reg  [7:0]        lzc_used;                  // the actual amount used to shift (capped by exp_hi)

    reg               res_sign;                  // sign of the result
    reg               a_has_greater_mag;         

    // ========= Count leading zeros =========
    clz #(
        .DATA_W(48)
    ) u_clz_diff (
        .i_data_a(mant_diff),
        .o_count(lzc)
    );

    // =================== Main comb logic ======================
    always @(*) begin
        mant_diff = 0;
        if (fsub_en) begin
            a_has_greater_mag = (i_data_a[30:0] > i_data_b[30:0]);

            if (a_has_greater_mag) begin
                op_hi    = i_data_a;
                op_lo    = i_data_b;
                res_sign = i_data_a[DATA_W-1];       // result sign follows op_hi (a)
            end else begin
                op_hi    = i_data_b;
                op_lo    = i_data_a;
                res_sign = ~i_data_b[DATA_W-1];      // opposite of b (since result is -(b-a))
            end

            exp_hi = op_hi[DATA_W-2 -: (INT_W-1)];
            exp_lo = op_lo[DATA_W-2 -: (INT_W-1)];

            mant_hi_ext = (|exp_hi) ? {2'b01, op_hi[FRAC_W-1:0],  23'b0}
                                    : {2'b00, op_hi[FRAC_W-1:0],  23'b0};
            mant_lo_ext = (|exp_lo) ? {2'b01, op_lo[FRAC_W-1:0],  23'b0}
                                    : {2'b00, op_lo[FRAC_W-1:0],  23'b0};

            mant_lo_align =
                (|exp_lo) ? (mant_lo_ext >> (exp_hi - exp_lo)) :
                (|exp_hi) ? (mant_lo_ext >> (exp_hi - 1)) :
                            mant_lo_ext;

            mant_diff = mant_hi_ext - mant_lo_align;

            mant_norm        = (exp_hi > lzc) ? (mant_diff << lzc)
                              : (exp_hi > 0)  ? (mant_diff << (exp_hi - 1))
                                              :  mant_diff;
            lzc_used         = (exp_hi > lzc) ? lzc : exp_hi;
            exp_norm         = (|exp_hi) ? (exp_hi - lzc_used)
                                         : {1'b0, exp_hi};

            mant_rounded = mant_norm
                         + ( ((mant_norm[FRAC_W-1] && (|mant_norm[FRAC_W-2:0]))
                             | (mant_norm[FRAC_W -: 2] == 2'b11)) << 22 );

            exp_final = (|exp_norm) ? (exp_norm - mant_rounded[FRAC_W*2 + 1])
                                    :  exp_norm;

            // Pack result
            packed_result[22:0]   = mant_rounded[FRAC_W*2-1 -: FRAC_W];
            packed_result[30:23]  = exp_final;
            packed_result[31]     = res_sign;

            if (packed_result[30:0] == 0)
                o_data = 0;
            else
                o_data = packed_result;

            fsub_invalid = (i_data_a[30:23] == 8'hff) || (i_data_b[30:23] == 8'hff) || (o_data[30:23] == 8'hff) || (exp_final == 0) && (exp_final == 8'hFF);
        end else begin
            o_data        = 0;
            fsub_invalid  = 0;
        end
    end
endmodule
