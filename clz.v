// ============================================================
//  Count Leading Zeros (CLZ) - ignore MSB like old casez
//  - Trả 0xFF nếu toàn 0 trong dải được xét
// ============================================================
module clz #(
    parameter DATA_W = 48
)(
    input  [DATA_W-1:0] i_data_a,
    output reg [7:0]    o_count
);

    integer i;
    reg found;
    reg [7:0] count;

    always @(*) begin
        found = 1'b0;
        count = 8'd0;

        if (i_data_a[DATA_W-1] == 1'b1) begin
            o_count = 8'd0;
        end else begin

            for (i = DATA_W-2; i >= 0; i = i - 1) begin
                if (!found && (i_data_a[i] == 1'b1)) begin
                    count = (DATA_W-2) - i;  // không tính MSB vào số zero dẫn
                    found = 1'b1;
                end
            end
            o_count = found ? count : 8'hFF;
        end
    end
endmodule
