// `include "/home/raid7_2/user13/r3k41030/CVSD/HW/hw2/1141_hw2/00_TB/define.v"

module alu #(
    parameter INST_W = 17 ,
    parameter INT_W  = 9,
    parameter FRAC_W = 23 ,
    parameter DATA_W = INT_W + FRAC_W
)(
    input                      i_clk,
    input                      i_rst_n,

    input                      i_in_valid,
    input      [INST_W-1:0]    i_inst,
    input  signed [DATA_W-1:0] i_data_a,
    input  signed [DATA_W-1:0] i_data_b,
    input  signed [DATA_W-1:0] i_imm,

    output signed [DATA_W-1:0] o_data,
    output                     o_ovf,
    output                     o_cond
);
    localparam RESET        = 3'd0;
    localparam INPUT        = 3'd1;
    localparam CALC         = 3'd2;
    localparam OUTPUT       = 3'd3;
    localparam WRITEBACK    = 3'd4;

    reg [2:0] current_state, next_state;

    always @(*) begin
        case (current_state)
            RESET   : next_state = INPUT;
            INPUT : next_state = (i_in_valid) ? OUTPUT : INPUT;
            OUTPUT: next_state = INPUT;
            default: next_state = RESET;
        endcase
    end

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) current_state <= RESET;
        else          current_state <= next_state;
    end

    // =========================================================================
    // Pipeline registers
    // =========================================================================
    reg signed [DATA_W-1:0] result_wait;   // combinational result (next)
    reg signed [DATA_W-1:0] result_final;  // registered output result

    reg ovf_data_wait;   // combinational ovf (data)
    reg ovf_addr_wait;   // dự phòng (địa chỉ) — hiện để 0
    reg ovf_ready;       // registered o_ovf

    reg cond_wait;       // combinational condition flag
    reg cond_ready;      // registered o_cond

    assign o_data = result_final;
    assign o_ovf  = ovf_ready;
    assign o_cond = cond_ready;

    // Đẩy pipeline (latch kết quả ở cạnh clock khi có i_in_valid)
    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            result_final <= {DATA_W{1'b0}};
        end else if (i_in_valid) begin
            result_final <= result_wait;
        end
    end

    // Latch cờ ovf / cond khi có i_in_valid
    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            ovf_ready  <= 1'b0;
            cond_ready <= 1'b0;
        end else if (i_in_valid) begin
            ovf_ready  <= (ovf_addr_wait | ovf_data_wait);
            cond_ready <= cond_wait;
        end
    end

    // =========================================================================
    // ALU combinational
    //  - Có default FULL để tránh latch
    //  - Overflow signed chuẩn:
    //      add: (a[31]==b[31]) && (res[31]!=a[31])
    //      sub: (a[31]!=b[31]) && (res[31]!=a[31])
    //  - o_cond: ở SUB dùng làm so sánh bằng (BEQ) -> (res==0), ADDI -> 0
    // =========================================================================

    wire [31:0] fsub_result;
	wire        fsub_valid;
	wire        fsub_invalid;
	reg         fsub_en;


	wire [31:0] fmul_result;
	wire        fmul_valid;
	reg         fmul_en;

	wire [31:0] fclass_result;
	reg 		fclass_en;

    wire [31:0] fcvt_w_s_result;
    wire        fcvt_error;
	reg 		fcvt_w_s_en;

	always @(*) begin
        fsub_en = 1'b0;
		fmul_en = 1'b0;
		fclass_en = 1'b0;
        fcvt_w_s_en = 1'b0;

        if (i_inst[6:0] == `OP_FSUB & i_inst[13:7] == `FUNCT7_FSUB & i_inst[16:14] == `FUNCT3_FSUB)
			fsub_en = 1'b1;
		if (i_inst[6:0] == `OP_FMUL & i_inst[13:7] == `FUNCT7_FMUL & i_inst[16:14] == `FUNCT3_FMUL)
			fmul_en = 1'b1;
		if(i_inst[6:0] == `OP_FCLASS & i_inst[13:7] == `FUNCT7_FCLASS & i_inst[16:14] == `FUNCT3_FCLASS)
			fclass_en = 1'b1;
        if(i_inst[6:0] == `OP_FCVTWS & i_inst[13:7] == `FUNCT7_FCVTWS & i_inst[16:14] == `FUNCT3_FCVTWS)
			fcvt_w_s_en = 1'b1;

	end

	fmul #(
		.DATA_W(DATA_W)
	) u_fmul(
		.i_en     (fmul_en),
		.i_data_a (i_data_a),
		.i_data_b (i_data_b),
		.valid    (fmul_valid),
		.o_data   (fmul_result)
	);

	fclass #(
		.DATA_W(DATA_W)
	) u_fclass (
		.fclass_en (fclass_en),
		.i_data_a  (i_data_a),
		.fp_fclass (fclass_result)
	);

    fcvt_w_s #(
        .DATA_W(DATA_W)
    ) u_fcvt_w_s (
        .fcvt_en (fcvt_w_s_en),
        .i_data_a(i_data_a),
        .fcvt_error(fcvt_error),
        .o_data  (fcvt_w_s_result)
    );

    // fsub #(
    //     .DATA_W(DATA_W),
    //     .FRAC_W(FRAC_W),
    //     .INT_W(INT_W)
    // ) u_fsub (
    //     .fsub_en   (fsub_en),
    //     .i_data_a  (i_data_a),
    //     .i_data_b  (i_data_b),
    //     .Exception (fsub_valid),
    //     .o_data    (fsub_result)
    // );


    always @(*) begin
        // defaults để tránh latch
        result_wait   = {DATA_W{1'b0}};
        ovf_data_wait = 1'b0;
        ovf_addr_wait = 1'b0;
        cond_wait     = 1'b0;

        // match i_inst = {funct3, funct7, opcode} (17-bit)
		
        casez (i_inst)
            {`FUNCT3_SUB, `FUNCT7_SUB, `OP_SUB}: begin
                result_wait   = i_data_a - i_data_b;

                ovf_data_wait = (i_data_a[31] != i_data_b[31]) &&
                                  (result_wait[31] != i_data_a[31]);

            end

            {`FUNCT3_ADDI, 7'bzzzzzzz, `OP_ADDI}: begin
                result_wait   = i_data_a + i_imm;

                ovf_data_wait = (i_data_a[31] == i_imm[31]) &&
                                  (result_wait[31] != i_data_a[31]);
            end

			{`FUNCT3_LW, 7'bzzzzzzz, `OP_LW}: begin
				result_wait = i_data_a + i_imm;
				
				ovf_addr_wait = (result_wait > 32'd8191) || (result_wait < 32'd4096);

				if((i_data_a[31] == i_imm[31]) && (result_wait[31] != i_data_a[31])) begin
					ovf_data_wait = 1;
				end else begin
					ovf_data_wait = 0;
				end
			end

			{`FUNCT3_SW, 7'bzzzzzzz,`OP_SW}: begin
				result_wait  = i_data_a + i_imm;   
				ovf_addr_wait = (result_wait > 'd8191 || result_wait < 'd4096);
				if ((result_wait[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait = 1;
				end else 
					ovf_data_wait = 0;
			end

			{3'bzzz, 7'bzzzzzzz,`OP_AUIPC}: begin
				result_wait = i_data_a + i_imm;
    			ovf_data_wait = (i_data_a[31] == i_imm[31]) &&
                      (result_wait[31] != i_data_a[31]);
			end

			{`FUNCT3_SLT, `FUNCT7_SLT,`OP_SLT}    :  begin
				result_wait = (i_data_a < i_data_b) ? 32'd1 : 32'd0;
				ovf_data_wait = 0;
			end  

			{`FUNCT3_SRL, `FUNCT7_SRL,`OP_SRL}    :  begin
				result_wait = i_data_a >> i_data_b;
				ovf_data_wait = 0;
			end       

			{`FUNCT3_JALR, 7'bzzzzzzz, `OP_JALR}: begin
				result_wait = i_data_a + i_imm;   // rs1 + imm
				ovf_data_wait = (i_data_a[31] == i_imm[31]) &&
								(result_wait[31] != i_data_a[31]);
			end

            {`FUNCT3_BEQ, 7'bzzzzzzz,`OP_BEQ }    :  begin
				cond_wait = i_data_a == i_data_b;
			end

            {`FUNCT3_BLT, 7'bzzzzzzz,`OP_BLT }    :  begin
				cond_wait = i_data_a < i_data_b;
			end  

			{`FUNCT3_FLW, 7'bzzzzzzz,`OP_FLW }   :  begin
				result_wait  = i_data_a + i_imm;   
				ovf_addr_wait = result_wait > 'd8191 || result_wait < 'd4096;
				if ( (result_wait[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait = 1;
				end
				else 
					ovf_data_wait = 0;
			end   
			{`FUNCT3_FSW, 7'bzzzzzzz,`OP_FSW }   :  begin
				result_wait  = i_data_a + i_imm;   
				ovf_addr_wait = result_wait > 'd8191 || result_wait < 'd4096;
				if ( (result_wait[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait = 1;
				end else 
					ovf_data_wait = 0;
			end

            {`FUNCT3_FSUB, `FUNCT7_FSUB, `OP_FSUB}: begin
                result_wait = fsub_result;
				ovf_data_wait = fsub_invalid;
            end

			{`FUNCT3_FMUL, `FUNCT7_FMUL, `OP_FMUL}: begin
				result_wait   = fmul_result;
				ovf_data_wait = ~fmul_valid;
			end

			{`FUNCT3_FCLASS, `FUNCT7_FCLASS, `OP_FCLASS}: begin
                result_wait = fclass_result;
                ovf_data_wait = 1'b0;
            end

            {`FUNCT3_FCVTWS, `FUNCT7_FCVTWS, `OP_FCVTWS}: begin
                result_wait   = fcvt_w_s_result; 
                ovf_data_wait = fcvt_error;
            end

            {3'bzzz, 7'bzzzzzzz, `OP_EOF}: begin
                result_wait   = {DATA_W{1'b0}};
                ovf_data_wait = 1'b0;
                ovf_addr_wait = 1'b0;
                cond_wait     = 1'b0;
            end

            default: begin
                result_wait   = {DATA_W{1'b0}};
                ovf_data_wait = 1'b0;
                ovf_addr_wait = 1'b0;
                cond_wait     = 1'b0;
            end
        endcase
    end


    // Dedicated floating-point subtraction module
    fsub #(
        .DATA_W(DATA_W),
        .FRAC_W(FRAC_W),
        .INT_W(INT_W)
    ) u_fsub (
        .fsub_en(fsub_en),
        .i_data_a(i_data_a),
        .i_data_b(i_data_b),
        .o_data(fsub_result),
        .fsub_invalid(fsub_invalid)
    );

endmodule



