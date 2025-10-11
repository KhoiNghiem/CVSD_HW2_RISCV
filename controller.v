module controller #(
    parameter INST_W     = 17,
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
)(
    input  wire                i_clk,
    input  wire                i_rst_n,

    // Tín hiệu từ decoder
    input  wire [6:0]          inst_type,   // {R,I,B,S,L,EOF}
    input  wire [INST_W - 1:0]         inst,
    // Tín hiệu từ datapath
    input  wire                alu_cond,
    input  wire                alu_ovf,
    input  wire                invalid_mem,
    input  wire                pc_overflow,

    // Control outputs tới datapath
    output reg                 alu_en,
    output reg                 reg_write_int,
    output reg                 reg_write_fl,
    output reg                 mem_we,
    output reg                 pc_write,
    output reg                 pc_src_branch, // chọn PC+4 hay branch target
    output reg                 is_fetch_state,
    output reg                 is_mem_state,
    // output reg                 mux_pc_sel,
    output reg                 pc_src_jalr,
    output                     is_jalr,

    output                     int_or_float_1_mux,
    output                     int_or_float_2_mux,
    // Status cho testbench
    output [2:0]               o_status,
    output                     o_status_valid
);

reg [2:0] o_status_wait_r;
reg [2:0] o_status_r;
reg o_status_valid_r;
reg [3:0] curr_state, next_state;

wire [6:0] opcode_w;
wire [6:0] funct7_w;
wire [2:0] funct3_w;

wire R_type_w, I_type_w, B_type_w, S_type_w, L_type_w, U_type_w, EOF_type_w;

wire error_w;
wire [2:0] o_status_w;
wire o_status_valid_w;
wire  int_or_float_3_mux;

// ------------------------------------------------------
// FSM state encoding
// ------------------------------------------------------
localparam RESET        = 4'd0;
localparam IDLE         = 4'd1;
localparam IF           = 4'd2;
localparam ID           = 4'd3;
localparam EX           = 4'd4;
localparam MEMORY       = 4'd5;
localparam WB           = 4'd6;
localparam PC_GENERATION  = 4'd7;
localparam END_PROC            = 4'd8;

assign opcode_w = inst[6:0];
assign funct3_w = inst[16:14];
assign funct7_w = inst[13:7];

assign R_type_w = inst_type[6];
assign I_type_w = inst_type[5];
assign B_type_w = inst_type[4];
assign S_type_w = inst_type[3];
assign L_type_w = inst_type[2];
assign U_type_w = inst_type[1];
assign EOF_type_w = inst_type[0];

assign o_status_w   = o_status_wait_r;
assign o_status     = o_status_r;

assign o_status_valid = o_status_valid_r;
assign o_status_valid_w = next_state == END_PROC;


// Error flag
assign error_w = alu_ovf | invalid_mem | pc_overflow;

assign int_or_float_1_mux = !(opcode_w == `OP_FSUB  || opcode_w == `OP_FCLASS || opcode_w == `OP_FMUL || opcode_w == `OP_FCVTWS);

assign int_or_float_2_mux = !(opcode_w == `OP_FSUB  || opcode_w == `OP_FCLASS || opcode_w == `OP_FMUL || opcode_w == `OP_FLW   ||  opcode_w == `OP_FSW || opcode_w == `OP_FCVTWS);

assign int_or_float_3_mux = int_or_float_2_mux || (funct7_w == `FUNCT7_FCLASS && opcode_w == `OP_FCLASS)
                                            || (funct7_w == `FUNCT7_FCVTWS && opcode_w == `OP_FCVTWS);

assign is_jalr = (opcode_w == `OP_JALR && funct3_w == `FUNCT3_JALR);

// ------------------------------------------------------
// FSM chuyển trạng thái
// ------------------------------------------------------
always @(*) begin
    next_state = curr_state;
    case (curr_state)
        RESET        : next_state = IF;
        IDLE         : next_state = IDLE;
        IF        : next_state = ID;
        ID       : next_state = EX;
        EX    : begin
            if (B_type_w) // B_type
                next_state = PC_GENERATION;
            else if (R_type_w || opcode_w == `OP_ADDI || opcode_w == `OP_JALR || U_type_w) // R_type or I_type
                next_state = WB;
            else if (EOF_type_w) // EOF_type
                next_state = END_PROC;
            else
                next_state = MEMORY;
        end
        MEMORY: begin
            if (L_type_w) // L_type
                next_state = error_w ? END_PROC : WB;
            else
                next_state = PC_GENERATION;
        end
        WB    : next_state = PC_GENERATION;
        PC_GENERATION: next_state = END_PROC;
        END_PROC          : next_state = (error_w || EOF_type_w) ? IDLE : IF;
        default      : next_state = IDLE;
    endcase
end


// ------------------------------------------------------
// Sinh control signal
// ------------------------------------------------------

always @(*) begin
    // Default disable
    alu_en          = 0;
    reg_write_int   = 0;
    reg_write_fl    = 0;
    mem_we          = 0;
    pc_write        = 0;
    pc_src_branch   = 0;
    is_fetch_state  = 0;
    is_mem_state    = 0;
    // mux_pc_sel      = 0;
    pc_src_jalr     = 0;
    case (curr_state)
        IF: begin
            is_fetch_state = 1;
        end
        
        EX: begin
            alu_en = 1;
            // if (U_type_w) // AUIPC, LUI
            //     mux_pc_sel = 1;
            // else 
            //     mux_pc_sel = 0;
        end

        MEMORY: begin
            mem_we = S_type_w && ~error_w; // S_type
            is_mem_state = 1;
        end

        WB: begin
            if (~error_w) begin
                reg_write_int = int_or_float_3_mux;    // y hệt gốc
                reg_write_fl  = ~int_or_float_3_mux;   // y hệt gốc
            end
        end

        PC_GENERATION: begin
            pc_write      = 1;
            if (B_type_w && alu_cond)
                pc_src_branch = 1;
            else if (opcode_w == `OP_JALR)
                pc_src_jalr = 1;
            else begin
                pc_src_branch = 0;
                pc_src_jalr = 0;
            end
        end
        
    endcase
end


// ------------------------------------------------------
// Status cho testbench
// ------------------------------------------------------

always @ (*) begin
    case({R_type_w, I_type_w, B_type_w, S_type_w, U_type_w, EOF_type_w})
        6'b100000: o_status_wait_r = error_w ? `INVALID_TYPE : `R_TYPE;
        6'b010000: o_status_wait_r = error_w ? `INVALID_TYPE : `I_TYPE;
        6'b001000: o_status_wait_r = error_w ? `INVALID_TYPE : `B_TYPE;
        6'b000100: o_status_wait_r = error_w ? `INVALID_TYPE : `S_TYPE;
        6'b000010: o_status_wait_r = error_w ? `INVALID_TYPE : `U_TYPE;
        6'b000001: o_status_wait_r = error_w ? `INVALID_TYPE : `EOF_TYPE;
        default:  o_status_wait_r = `INVALID_TYPE;
    endcase
end

// ------------------------------------------------------
// Trạng thái tuần tự
// ------------------------------------------------------
always @(posedge i_clk or negedge i_rst_n) begin
    if (!i_rst_n)
        curr_state <= RESET;
    else
        curr_state <= next_state;
end

always @ (posedge i_clk or negedge i_rst_n) begin
	if(!i_rst_n) begin
		o_status_r <=0;
		o_status_valid_r <=0;
	end
	else begin
		o_status_r <=  curr_state >= ID ?  o_status_w : 0;
		o_status_valid_r <= o_status_valid_w;
	end
end


endmodule