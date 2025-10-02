`include "/home/raid7_2/user13/r3k41030/CVSD/HW/hw2/1141_hw2/00_TB/define.v"

module decoder #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
) (
    input [DATA_WIDTH-1:0] inst, 

	output reg [4:0] rs1_addr,  // integer regfile r1 index or floating point regfile f1 index
	output reg [4:0] rs2_addr,  // integer regfile r2 index or floating point regfile f2 index
	output reg [4:0] rd_addr,  // integer regfile rd index or floating point regfile fd index
    output reg  signed [DATA_WIDTH-1:0] imm,

    output [5:0] inst_type
);

wire [6:0] opcode_w;
wire [6:0] funct7_w;
wire [2:0] funct3_w;

wire R_type, I_type, B_type, S_type, L_type, EOF_type;

assign opcode_w = inst[6:0];
assign funct3_w = inst[14:12];
assign funct7_w = inst[31:25];

// inst_type[5] = R, [4] = I, [3] = B, [2] = S, [1] = L, [0] = EOF
assign inst_type = {R_type, I_type, B_type, S_type, L_type, EOF_type};

assign R_type =     (opcode_w == `OP_SUB    & funct7_w == `FUNCT7_SUB    & funct3_w == `FUNCT3_SUB);

assign I_type =     (opcode_w == `OP_ADDI & funct3_w == `FUNCT3_ADDI) ||  
                    (opcode_w == `OP_LW   & funct3_w == `FUNCT3_LW  );

assign B_type =     (opcode_w == `OP_BEQ & funct3_w == `FUNCT3_BEQ );

assign S_type =     (opcode_w == `OP_SW   & funct3_w == `FUNCT3_SW );

assign L_type =     (opcode_w == `OP_LW   & funct3_w == `FUNCT3_LW  ) ||
                    (opcode_w == `OP_FLW  & funct3_w == `FUNCT3_FLW );

assign EOF_type =   (opcode_w == `OP_EOF);

always @ (*) begin
	case({R_type, I_type, B_type, S_type})
		4'b1000: begin // R type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = inst[11:7];
			imm      = 0;
		end
		4'b0100: begin // I & L type
			rs1_addr = inst[19:15];
			rs2_addr = 0;
			rd_addr  = inst[11:7];
			imm      = {{20{inst[31]}}, inst[31:20]};
		end
		4'b0010: begin // B type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = 0;
			imm      = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
		end
		4'b0001: begin // S type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = 0;
			imm      = {{20{inst[31]}}, inst[31:25], inst[11:7]};
		end
		default:  begin	// EOF hoặc invalid
			rs1_addr = 0;
			rs2_addr = 0;
			rd_addr  = 0;
			imm      = 0;
		end
	endcase
end


endmodule