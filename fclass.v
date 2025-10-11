module fclass #(
    parameter DATA_W = 32
)(
    input  wire                  fclass_en,
    input  wire [DATA_W-1:0]     i_data_a,
    output reg  [DATA_W-1:0]     fp_fclass
);

    wire sign;
    wire [7:0]  exp;
    wire [22:0] mantissa;

    assign sign     = i_data_a[31];
    assign exp      = i_data_a[30:23];
    assign mantissa = i_data_a[22:0];

    always @(*) begin
        if (fclass_en) begin
            fp_fclass = 32'b0;

            if (exp == 8'hff) begin
                if (mantissa == 0) begin
                    // Infinity
                    fp_fclass = sign ? 32'b0000000001 : 32'b0000000010000000; // bit 0 or 7
                end else begin
                    // NaN
                    if (mantissa[22] == 1'b0)
                        fp_fclass = 32'b0000000100000000; // bit 8: signaling NaN
                    else
                        fp_fclass = 32'b0000001000000000; // bit 9: quiet NaN
                end
            end else if (exp == 0) begin
                if (mantissa == 0)
                    fp_fclass = sign ? 32'b0000000000001000 : 32'b0000000000010000; // bits 3–4: zero
                else
                    fp_fclass = sign ? 32'b0000000000000100 : 32'b0000000000100000; // bits 2–5: subnormal
            end else begin
                // Normal numbers
                fp_fclass = sign ? 32'b0000000000000010 : 32'b0000000001000000; // bits 1–6
            end
        end else begin
            fp_fclass = {DATA_W{1'b0}};
        end
    end
endmodule
