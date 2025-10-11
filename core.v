// `include "/home/raid7_2/user13/r3k41030/CVSD/HW/hw2/1141_hw2/00_TB/define.v"

module core #( // DO NOT MODIFY INTERFACE!!!
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32
) ( 
    input i_clk,
    input i_rst_n,

    // Testbench IOs
    output [2:0] o_status, 
    output       o_status_valid,

    // Memory IOs
    output [ADDR_WIDTH-1:0] o_addr,
    output [DATA_WIDTH-1:0] o_wdata,
    output                  o_we,
    input  [DATA_WIDTH-1:0] i_rdata
);

// ---------------------------------------------------------------------------
// Wires and Registers
// ---------------------------------------------------------------------------
// ---- Add your own wires and registers here if needed ---- //


// ---------------------------------------------------------------------------
// Continuous Assignment
// ---------------------------------------------------------------------------
// ---- Add your own wire data assignments here if needed ---- //

// ---------------------------------------------------------------------------
// Combinational Blocks
// ---------------------------------------------------------------------------
// ---- Write your conbinational block design here ---- //

// ---------------------------------------------------------------------------
// Sequential Block
// ---------------------------------------------------------------------------
// ---- Write your sequential block design here ---- //

    reg  [ADDR_WIDTH-1:0] current_pc, next_pc;
    reg  [DATA_WIDTH-1:0] inst_r;

    wire [ADDR_WIDTH-1:0] pc_plus_4_w;


    // =========================================================
    // Decoder
    // =========================================================
    reg  [2:0] o_status_wait_r;
    
    wire [4:0] rs1_addr, rs2_addr, rd_addr;
    wire signed [DATA_WIDTH-1:0] imm;
    wire [6:0] inst_type;

    wire alu_en, reg_write_int, reg_write_fl, mem_we, pc_write, pc_src_branch;
    wire is_fetch_state, is_mem_state, mux_pc_sel, pc_src_jalr, is_jalr;
    wire int_or_float_1_mux, int_or_float_2_mux;
    wire [2:0] status_w;
    wire status_valid_w;

    wire        [ADDR_WIDTH-1:0] ALU_PC_branch_i;

    wire signed [DATA_WIDTH-1:0] alu_in_a;
    wire signed [DATA_WIDTH-1:0] alu_in_b;
    wire        [DATA_WIDTH-1:0] r1_data_w;
    wire        [DATA_WIDTH-1:0] r2_data_w;
    wire        [DATA_WIDTH-1:0] f1_data_w;
    wire        [DATA_WIDTH-1:0] f2_data_w;
    wire        [DATA_WIDTH-1:0] r_f_wdata_w;
    wire signed [DATA_WIDTH-1:0] ALU_out_w;


    wire                           alu_cond;
    wire                           alu_ovf;

    wire invalid_mem = (inst_r == 0);
    wire pc_overflow = (next_pc >= 4096) || ($signed(next_pc) < 0);


    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            inst_r  <= 0;
        end else begin
            if (is_fetch_state)
                inst_r <= i_rdata;  // fetch instruction
            else 
                inst_r <= inst_r;
        end
    end

    wire [ADDR_WIDTH-1:0] imm_pc = imm; // sign-extend
    
    assign ALU_PC_branch_i = current_pc + (imm_pc);

    // assign ALU_PC_branch_i = current_pc[30:0] + (imm_r<<1);

    assign alu_in_a = mux_pc_sel ? current_pc : (int_or_float_1_mux ? r1_data_w : f1_data_w);

    assign pc_plus_4_w = current_pc + 4;

    assign mux_pc_sel = inst_type[1] ? 1 : 0;
    

    // assign alu_in_a = int_or_float_1_mux ? r1_data_w : f1_data_w;	// OK
    assign alu_in_b = int_or_float_2_mux ? r2_data_w : f2_data_w;	// OK

    assign o_addr = is_mem_state ? ALU_out_w : current_pc;	// OK
    assign o_we = mem_we;	// OK
    assign o_wdata = int_or_float_2_mux ? r2_data_w : f2_data_w	;	// OK
    assign o_status       = status_w;		// OK
    assign o_status_valid = status_valid_w;	// OK

    // assign r_f_wdata_w = inst_type[2] ?  i_rdata : ALU_out_w;	// OK
    assign r_f_wdata_w = is_jalr ? pc_plus_4_w : (inst_type[2] ? i_rdata : ALU_out_w);

    always @(*) begin
        if(pc_write) begin
            if(pc_src_branch)
                next_pc = ALU_PC_branch_i;                // branch target
            else if(pc_src_jalr)
                next_pc = (ALU_out_w & ~32'b1);         // JALR target = (rs1 + imm) & ~1
            else
                next_pc = current_pc + 4;                 // normal
        end else
            next_pc = current_pc;
    end
    
    always @ (posedge i_clk or negedge i_rst_n) begin
        if(!i_rst_n)
            current_pc <= 0;
        else begin
            current_pc <= pc_write ? next_pc : current_pc;
        end
    end

    decoder #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_decoder (
        .inst     (inst_r),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rd_addr  (rd_addr),
        .imm      (imm),
        .inst_type(inst_type)
    );

        // =========================================================
    // Controller
    // =========================================================


    controller #(
        .INST_W(17),
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) u_controller (
        .i_clk              (i_clk),
        .i_rst_n            (i_rst_n),
        .inst_type          (inst_type),
        .inst               ({inst_r[14:12], inst_r[31:25], inst_r[6:0]}),
        .alu_cond           (alu_cond),
        .alu_ovf            (alu_ovf),
        .invalid_mem        (invalid_mem),
        .pc_overflow        (pc_overflow),
        .alu_en             (alu_en),
        .reg_write_int      (reg_write_int),
        .reg_write_fl       (reg_write_fl),
        .mem_we             (mem_we),
        .pc_write           (pc_write),
        .pc_src_branch      (pc_src_branch),
        .is_fetch_state     (is_fetch_state),
        .is_mem_state       (is_mem_state),
        // .mux_pc_sel         (mux_pc_sel),
        .pc_src_jalr        (pc_src_jalr),
        .is_jalr            (is_jalr),

        .int_or_float_1_mux  (int_or_float_1_mux),
        .int_or_float_2_mux  (int_or_float_2_mux),
        .o_status           (status_w),
        .o_status_valid     (status_valid_w)
    );


    register_file#(
    .ADDR_WIDTH(5),
    .DATA_WIDTH(DATA_WIDTH),
    .REG_AMOUNT(32)
    ) u_int_reg_file (   
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .w_enable(reg_write_int),
        .w_addr(rd_addr),
        .w_data(r_f_wdata_w),
        .rs1_addr(rs1_addr),
		.rs2_addr(rs2_addr),
        .rs1_data(r1_data_w),
        .rs2_data(r2_data_w)
        );

    register_file#(
    .ADDR_WIDTH(5),
    .DATA_WIDTH(DATA_WIDTH),
    .REG_AMOUNT(32)
    ) u_float_reg_file (   
        .i_clk(i_clk),
        .i_rst_n(i_rst_n),
        .w_enable(reg_write_fl),
        .w_addr(rd_addr),
        .w_data(r_f_wdata_w),
        .rs1_addr(rs1_addr),
		.rs2_addr(rs2_addr),
        .rs1_data(f1_data_w),
        .rs2_data(f2_data_w)
        );
    
    alu #(
        .INST_W(17),
        .INT_W(9),
        .FRAC_W(23),
        .DATA_W(DATA_WIDTH)
    ) u_alu (
        .i_clk     (i_clk),
        .i_rst_n   (i_rst_n),
        .i_data_a  (alu_in_a),
        .i_data_b  (alu_in_b),
        .i_imm     (imm),
        .i_in_valid(alu_en),
        // .i_inst    (inst_r),
        .i_inst    ({inst_r[14:12], inst_r[31:25], inst_r[6:0]}),
        .o_data    (ALU_out_w),
        .o_cond    (alu_cond),
        .o_ovf     (alu_ovf)
    );

    reg [15:0] debug_counter;

    always @(posedge i_clk or negedge i_rst_n) begin
        if(!i_rst_n)
            debug_counter <= 0;
        else
            debug_counter <= debug_counter + 1;
    end

endmodule