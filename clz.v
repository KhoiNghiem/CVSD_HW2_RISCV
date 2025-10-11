// ============================================================
//  Count Leading Zeros (CLZ) - compatible with old casez version
//  - IGNORE_MSB=1: bỏ qua MSB (giống pattern 48'bz... trong casez)
//  - IGNORE_MSB=0: đếm chuẩn từ MSB
//  - ALLZERO_RET: giá trị trả về khi toàn 0 (cũ dùng 255)
// ============================================================
module clz #(
    parameter DATA_W     = 48
)(
    input  [DATA_W-1:0] i_data_a,
    output reg [7:0]    o_count
);

    integer i;
    reg found;
    reg [7:0] count;

    always @(*) begin
        found  = 1'b0;
        count  = 8'd0;
        for (i = DATA_W-2; i >= 0; i = i - 1) begin
            if (!found && (i_data_a[i] === 1'b1)) begin
                count = DATA_W-2 - i;   
                found = 1'b1;
            end
        end
        o_count = found ? count : 8'hFF;
    end
endmodule
