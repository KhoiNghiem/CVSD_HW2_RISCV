`include "/home/raid7_2/user13/r3k41030/CVSD/HW/hw2/1141_hw2/00_TB/define.v"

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

    localparam RST=3'd0, INPUT=3'd1, CALC=3'd2, OUTPUT=3'd3, WRITEBACK=3'd4;

    reg [2:0] curr_state, next_state;

    always @(*) begin
        case (curr_state)
            RST   : next_state = INPUT;
            INPUT : next_state = (i_in_valid) ? OUTPUT : INPUT;
            OUTPUT: next_state = INPUT;
            default: next_state = RST;
        endcase
    end

    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) curr_state <= RST;
        else          curr_state <= next_state;
    end

    wire [7:0]  exp_a;
	wire [7:0]  exp_b;
	wire [7:0]  exp_c;



    // =========================================================================
    // Pipeline registers
    // =========================================================================
    reg signed [DATA_W-1:0] result_wait_r;   // combinational result (next)
    reg signed [DATA_W-1:0] result_ready_r;  // registered output result

    reg ovf_data_wait_r;   // combinational ovf (data)
    reg ovf_addr_wait_r;   // dự phòng (địa chỉ) — hiện để 0
    reg ovf_ready_r;       // registered o_ovf

    reg cond_wait_r;       // combinational condition flag
    reg cond_ready_r;      // registered o_cond

    // =========================================================================
    // Gán output (đã register)
    // =========================================================================

        // Continuous Assignments
	assign exp_a = i_data_a[30:23];
	assign exp_b = i_data_b[30:23];
	assign exp_c = result_wait_r[30:23];

    assign o_data = result_ready_r;
    assign o_ovf  = ovf_ready_r;
    assign o_cond = cond_ready_r;

    // Đẩy pipeline (latch kết quả ở cạnh clock khi có i_in_valid)
    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            result_ready_r <= {DATA_W{1'b0}};
        end else if (i_in_valid) begin
            result_ready_r <= result_wait_r;
        end
    end

    // Latch cờ ovf / cond khi có i_in_valid
    always @(posedge i_clk or negedge i_rst_n) begin
        if (!i_rst_n) begin
            ovf_ready_r  <= 1'b0;
            cond_ready_r <= 1'b0;
        end else if (i_in_valid) begin
            ovf_ready_r  <= (ovf_addr_wait_r | ovf_data_wait_r);
            cond_ready_r <= cond_wait_r;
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
        result_wait_r   = {DATA_W{1'b0}};
        ovf_data_wait_r = 1'b0;
        ovf_addr_wait_r = 1'b0;
        cond_wait_r     = 1'b0;

        // match i_inst = {funct3, funct7, opcode} (17-bit)
		
        casez (i_inst)
            {`FUNCT3_SUB, `FUNCT7_SUB, `OP_SUB}: begin
                result_wait_r   = i_data_a - i_data_b;

                // signed overflow cho subtraction
                // sub_ovf = (a[31] != b[31]) && (res[31] != a[31])
                ovf_data_wait_r = (i_data_a[31] != i_data_b[31]) &&
                                  (result_wait_r[31] != i_data_a[31]);

                // gợi ý cond = (result == 0) (hữu ích cho BEQ/BNE)
                cond_wait_r     = (result_wait_r == {DATA_W{1'b0}});
            end

            {`FUNCT3_ADDI, 7'bzzzzzzz, `OP_ADDI}: begin
                result_wait_r   = i_data_a + i_imm;

                // signed overflow cho addition
                // add_ovf = (a[31] == imm[31]) && (res[31] != a[31])
                ovf_data_wait_r = (i_data_a[31] == i_imm[31]) &&
                                  (result_wait_r[31] != i_data_a[31]);
            end

			{`FUNCT3_LW, 7'bzzzzzzz, `OP_LW}: begin
				result_wait_r = i_data_a + i_imm;
				
				ovf_addr_wait_r = (result_wait_r > 32'd8191) || (result_wait_r < 32'd4096);

				if((i_data_a[31] == i_imm[31]) && (result_wait_r[31] != i_data_a[31])) begin
					ovf_data_wait_r = 1;
				end else begin
					ovf_data_wait_r = 0;
				end
			end

			{`FUNCT3_SW, 7'bzzzzzzz,`OP_SW}: begin
				result_wait_r  = i_data_a + i_imm;   
				ovf_addr_wait_r = (result_wait_r > 'd8191 || result_wait_r < 'd4096);
				if ((result_wait_r[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait_r = 1;
				end else 
					ovf_data_wait_r = 0;
			end

			{3'bzzz, 7'bzzzzzzz,`OP_AUIPC}: begin
				result_wait_r = i_data_a + i_imm;
    			ovf_data_wait_r = (i_data_a[31] == i_imm[31]) &&
                      (result_wait_r[31] != i_data_a[31]);
			end

			{`FUNCT3_SLT, `FUNCT7_SLT,`OP_SLT}    :  begin
				result_wait_r = (i_data_a < i_data_b) ? 32'd1 : 32'd0;
				ovf_data_wait_r = 0;
				ovf_addr_wait_r = 0;
			end  

			{`FUNCT3_SRL, `FUNCT7_SRL,`OP_SRL}    :  begin
				result_wait_r = i_data_a >> i_data_b;
				ovf_data_wait_r = 0;
				ovf_addr_wait_r = 0;
			end       

			{`FUNCT3_JALR, 7'bzzzzzzz, `OP_JALR}: begin
				result_wait_r = i_data_a + i_imm;   // rs1 + imm
				ovf_data_wait_r = (i_data_a[31] == i_imm[31]) &&
								(result_wait_r[31] != i_data_a[31]);
			end

            {`FUNCT3_BEQ, 7'bzzzzzzz,`OP_BEQ }    :  begin
				cond_wait_r = i_data_a == i_data_b;
			end

            {`FUNCT3_BLT, 7'bzzzzzzz,`OP_BLT }    :  begin
				cond_wait_r = i_data_a < i_data_b;
			end  

			{`FUNCT3_FLW, 7'bzzzzzzz,`OP_FLW }   :  begin
				result_wait_r  = i_data_a + i_imm;   
				ovf_addr_wait_r = result_wait_r > 'd8191 || result_wait_r < 'd4096;
				if ( (result_wait_r[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait_r = 1;
				end
				else 
					ovf_data_wait_r = 0;
			end   
			{`FUNCT3_FSW, 7'bzzzzzzz,`OP_FSW }   :  begin
				result_wait_r  = i_data_a + i_imm;   
				ovf_addr_wait_r = result_wait_r > 'd8191 || result_wait_r < 'd4096;
				if ( (result_wait_r[31] != i_data_a[31]) && (i_data_a[31] == i_imm[31])) begin
					ovf_data_wait_r = 1;
				end else 
					ovf_data_wait_r = 0;
			end

            {`FUNCT3_FSUB, `FUNCT7_FSUB, `OP_FSUB}: begin
                result_wait_r = fsub_result;
				ovf_data_wait_r = fsub_invalid;
				ovf_addr_wait_r = 0;
            end

			{`FUNCT3_FMUL, `FUNCT7_FMUL, `OP_FMUL}: begin
				result_wait_r   = fmul_result;
				ovf_data_wait_r = ~fmul_valid;
			end

			{`FUNCT3_FCLASS, `FUNCT7_FCLASS, `OP_FCLASS}: begin
                result_wait_r = fclass_result;
                ovf_data_wait_r = 1'b0;
                ovf_addr_wait_r = 1'b0;
                cond_wait_r     = 1'b0;
            end

            {`FUNCT3_FCVTWS, `FUNCT7_FCVTWS, `OP_FCVTWS}: begin
                result_wait_r   = fcvt_w_s_result;  // ✅ output từ module
                ovf_data_wait_r = fcvt_error;
                ovf_addr_wait_r = 1'b0;
                cond_wait_r     = 1'b0;
            end

            {3'bzzz, 7'bzzzzzzz, `OP_EOF}: begin
                result_wait_r   = {DATA_W{1'b0}};
                ovf_data_wait_r = 1'b0;
                ovf_addr_wait_r = 1'b0;
                cond_wait_r     = 1'b0;
            end

            default: begin
                // đã có default phía trên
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



