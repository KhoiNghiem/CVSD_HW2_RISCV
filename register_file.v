module register_file #(
    parameter ADDR_WIDTH   = 5,
    parameter DATA_WIDTH   = 32,
    parameter REG_AMOUNT   = 32
) (   
    input                            i_clk,
    input                            i_rst_n,
    input                            w_enable, 
    input           [ADDR_WIDTH-1:0] w_addr,
    input  signed   [DATA_WIDTH-1:0] w_data,
    input           [ADDR_WIDTH-1:0] rs1_addr,
	input           [ADDR_WIDTH-1:0] rs2_addr,
    output signed   [DATA_WIDTH-1:0] rs1_data,
	output signed   [DATA_WIDTH-1:0] rs2_data
);

reg signed [DATA_WIDTH-1:0] register_file[0:REG_AMOUNT-1];


assign rs1_data =  register_file[rs1_addr];
assign rs2_data =  register_file[rs2_addr];
integer i;
always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n) begin
        for(i=0; i<REG_AMOUNT; i=i+1)
            register_file[i] <= {DATA_WIDTH{1'b0}};
    end
    else begin
        if(w_enable) begin
            register_file[w_addr] <= w_data;
        end
    end
end
endmodule