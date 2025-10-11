// `include "/home/raid7_2/user13/r3k41030/CVSD/HW/hw2/1141_hw2/00_TB/define.v"

module decoder #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
) (
    input [DATA_WIDTH-1:0] inst, 

	output reg [4:0] rs1_addr,  // integer regfile r1 index or floating point regfile f1 index
	output reg [4:0] rs2_addr,  // integer regfile r2 index or floating point regfile f2 index
	output reg [4:0] rd_addr,  // integer regfile rd index or floating point regfile fd index
    output reg  signed [DATA_WIDTH-1:0] imm,

    output [6:0] inst_type
);

wire [6:0] opcode_w;
wire [6:0] funct7_w;
wire [2:0] funct3_w;

wire R_type, I_type, B_type, S_type, L_type, U_type, EOF_type;

assign opcode_w = inst[6:0];
assign funct3_w = inst[14:12];
assign funct7_w = inst[31:25];

// inst_type[6] = R, [5] = I, [4] = B, [3] = S, [2] = L, [1] = U, [0] = EOF
assign inst_type = 	{R_type, I_type, B_type, S_type, L_type, U_type, EOF_type};

assign R_type =     (opcode_w == `OP_SUB    & funct7_w == `FUNCT7_SUB    & funct3_w == `FUNCT3_SUB) ||
				    (opcode_w == `OP_SLT    & funct7_w == `FUNCT7_SLT    & funct3_w == `FUNCT3_SLT) ||
				    (opcode_w == `OP_SRL    & funct7_w == `FUNCT7_SRL    & funct3_w == `FUNCT3_SRL) ||
				    (opcode_w == `OP_FSUB   & funct7_w == `FUNCT7_FSUB   & funct3_w == `FUNCT3_FSUB) ||
				    (opcode_w == `OP_FMUL   & funct7_w == `FUNCT7_FMUL   & funct3_w == `FUNCT3_FMUL) ||
				    (opcode_w == `OP_FCVTWS & funct7_w == `FUNCT7_FCVTWS & funct3_w == `FUNCT3_FCVTWS) ||
				    (opcode_w == `OP_FCLASS & funct7_w == `FUNCT7_FCLASS & funct3_w == `FUNCT3_FCLASS);

assign I_type =     (opcode_w == `OP_ADDI & funct3_w == `FUNCT3_ADDI) ||  
                    (opcode_w == `OP_LW   & funct3_w == `FUNCT3_LW  ) ||
					(opcode_w == `OP_JALR && funct3_w == `FUNCT3_JALR) ||
                    (opcode_w == `OP_FLW   & funct3_w == `FUNCT3_FLW  );

assign B_type =     (opcode_w == `OP_BEQ & funct3_w == `FUNCT3_BEQ ) ||
					(opcode_w == `OP_BLT & funct3_w == `FUNCT3_BLT ) ;

assign S_type =     (opcode_w == `OP_SW   & funct3_w == `FUNCT3_SW ) ||
					(opcode_w == `OP_FSW  & funct3_w == `FUNCT3_FSW);

assign L_type =     (opcode_w == `OP_LW   & funct3_w == `FUNCT3_LW  ) ||
                    (opcode_w == `OP_FLW  & funct3_w == `FUNCT3_FLW );

assign U_type = 	(opcode_w == `OP_AUIPC);

assign EOF_type =   (opcode_w == `OP_EOF);

always @ (*) begin
	case({R_type, I_type, B_type, S_type, U_type})
		5'b10000: begin // R type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = inst[11:7];
			imm      = 0;
		end
		5'b01000: begin // I & L type & JALR type
			rs1_addr = inst[19:15];
			rs2_addr = 0;
			rd_addr  = inst[11:7];
			imm      = {{20{inst[31]}}, inst[31:20]};
		end
		5'b00100: begin // B type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = 0;
			imm      = {{19{inst[31]}}, inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};
		end
		5'b00010: begin // S type
			rs1_addr = inst[19:15];
			rs2_addr = inst[24:20];
			rd_addr  = 0;
			imm      = {{20{inst[31]}}, inst[31:25], inst[11:7]};
		end
		5'b00001: begin // U type (AUIPC or LUI)
			rs1_addr = 0;
			rs2_addr = 0;
			rd_addr  = inst[11:7];
			imm      = {inst[31:12], 12'b0}; // imm20 << 12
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