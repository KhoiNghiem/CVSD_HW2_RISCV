`timescale 1ns/100ps
`define CYCLE       10.0
`define HCYCLE      (`CYCLE/2)
`define MAX_CYCLE   120000

`ifdef p0
    `define Inst "../00_TB/PATTERN/p0/inst.dat"
`elsif p1
    `define Inst "../00_TB/PATTERN/p1/inst.dat"
`elsif p2
	`define Inst "../00_TB/PATTERN/p2/inst.dat"
`elsif p3
	`define Inst "../00_TB/PATTERN/p3/inst.dat"
`else
	`define Inst "../00_TB/PATTERN/p0/inst.dat"
`endif

module testbed;

	reg  rst_n;
	reg  clk = 0;
	wire            dmem_we;
	wire [ 31 : 0 ] dmem_addr;
	wire [ 31 : 0 ] dmem_wdata;
	wire [ 31 : 0 ] dmem_rdata;
	wire [  1 : 0 ] mips_status;
	wire            mips_status_valid;

	integer      IM_addr;
	integer      errorDM;
	integer  errorStatus;
	string          sTmp;
	integer counter;

	core u_core (
		.i_clk(clk),
		.i_rst_n(rst_n),
		.o_status(mips_status),
		.o_status_valid(mips_status_valid),
		.o_we(dmem_we),
		.o_addr(dmem_addr),
		.o_wdata(dmem_wdata),
		.i_rdata(dmem_rdata)
	);

	data_mem  u_data_mem (
		.i_clk(clk),
		.i_rst_n(rst_n),
		.i_we(dmem_we),
		.i_addr(dmem_addr),
		.i_wdata(dmem_wdata),
		.o_rdata(dmem_rdata)
	);

	always #(`HCYCLE) clk = ~clk;

	initial begin
		$fsdbDumpfile("core.fsdb");
		$fsdbDumpvars(0, testbed, "+mda");
		//$display("pattern %s", pattern_num);
	end

	always begin
		wait(rst_n == 1'b0);
		@(negedge clk);
		if((dmem_addr !== 0)||(dmem_we !== 0)||(dmem_wdata !== 0)||(mips_status !== 0)||(mips_status_valid !== 0)) begin
			$display("**************************************************************");
			$display("*   Output signal should be 0 after initial RESET at %4t     *",$time);
			$display("**************************************************************");
			$display("%d %d %d %d %d", dmem_addr , dmem_we, dmem_wdata, mips_status , mips_status_valid );
			//$finish;
		end
	end

	// load data memory
	initial begin 
		rst_n = 1;
		#(0.25 * `CYCLE) rst_n = 0;
		#(`CYCLE) rst_n = 1;
		$readmemb (`Inst, u_data_mem.mem_r);
	end

	initial begin 
		clk         = 0;
		IM_addr     = 0;
		errorDM     = 0;
		errorStatus = 0;
		counter = 0;
		for(int pat_idx=0;pat_idx<`times;pat_idx++)begin

				if(`times != 1)sTmp.itoa(pat_idx);

				IM_addr = 0;
				errorDM = 0;
				resetTask();
				//for(int test=0;test<20;test++)$display("u_data_mem[%d] = %h", test*4, `DM_word(test));

				while(1)begin//IM_addr < 1024 && mips_status !== 3'd4 && mips_status !== 3'd5
					@(negedge clk);
					if(mips_status_valid == 1)begin
						if(golden_Status[IM_addr] !== mips_status && golden_Status[IM_addr] !== 3'bxxx)begin
							$write("%c[1;34m",27);
							$display ("Status[%0d]: Error! Golden = %b ,Yours = %b", IM_addr, golden_Status[IM_addr], mips_status);
							$write("%c[0m",27);
							errorStatus = errorStatus + 1;
							//$finish;
						end
						/* else begin
							$write("%c[1;34m",27);
							$display ("Status[%0d]: Correct! Golden = %b ,Yours = %b", IM_addr, golden_Status[IM_addr], mips_status);
							$write("%c[0m",27);
						end */
						if (dmem_addr == 4308)
						$display("%d %d %d", dmem_wdata , dmem_addr, IM_addr );
						if(IM_addr >= 1024 || mips_status === 3'd4 || mips_status === 3'd5 || golden_Status[IM_addr+1] === 3'bxxx)break;
						IM_addr = IM_addr + 1;
						
					end
				end

				#(`CYCLE);
				force clk = 0;

				// if(errorStatus === 0)begin
				// 	$write("%c[1;34m",27);
				// 	$display("	Status ALL PASS !!!!");
				// 	$write("%c[0m",27);
				// end

				// Check Data Memory
				for(int i=0;i<2048;i++) begin
					if(`DM_word(i) !== `DM_golden(i)) begin
						$write("%c[1;31m",27);
						$display("Data[%0d]: Error! Golden = %0d ,Yours = %0d", i*4, `DM_golden(i), `DM_word(i)); 
						$write("%c[0m",27);
						errorDM = errorDM + 1;
						//$finish;
					end
				end
				`ifdef ALL
					if(errorStatus > 0 || errorDM > 0 )
						counter = counter + 1;
					resultTask_simple(errorStatus, errorDM);
					$display("total error: %d", counter); 
				`else
					resultTask(errorStatus, errorDM);
				`endif
				#100;
				release clk;
		end
		$finish;
	end

	//================================================================
	// task
	//================================================================
	// << resetTask  >>
	task resetTask; 
	begin
		rst_n = 1;
		#(0.25 * `CYCLE) rst_n = 0;
		#(`CYCLE) rst_n = 1;
		//$readmemb(`Inst, u_data_mem.mem_r);
		`ifdef ALL
			$readmemb({"../00_TB_1/PATTERN/p", sTmp, "/inst.dat"}, u_data_mem.mem_r);
			$readmemb({"../00_TB_1/PATTERN/p", sTmp, "/data.dat"}, golden_IM_DM);
			$readmemb({"../00_TB_1/PATTERN/p", sTmp, "/status.dat"}, golden_Status);
		`else
			$readmemb({"../00_TB_1/PATTERN/", pattern_num, "/inst.dat"}, u_data_mem.mem_r);
			$readmemb({"../00_TB_1/PATTERN/", pattern_num, "/data.dat"}, golden_IM_DM);
			$readmemb({"../00_TB_1/PATTERN/", pattern_num, "/status.dat"}, golden_Status);
		`endif
	end
	endtask

	// << resultTask  >>
	task resultTask;
	input integer errorSt;
	input integer errorDM;
	begin
		if(errorSt === 0 && errorDM === 0) begin
				$write("%c[1;32m",27);
				$display("");
				`ifdef ALL
					$display("	Pattern : %3s ", sTmp);
				`else
					$display("	Pattern : %3s ", pattern_num);
				`endif
				$display("	*******************************               ");
				$display("	**                          **       |\__||  ");
				$display("	**    Congratulations !!    **      / O.O  | ");
				$display("	**                          **    /_____   | ");
				$display("	**    Simulation PASS!!     **   /^ ^ ^ \\  |");
				$display("	**                          **  |^ ^ ^ ^ |w| ");
				$display("	******************************   \\m___m__|_|");
				$display("");
				$write("%c[0m",27);
		end
		else begin
				$write("%c[1;31m",27);
				$display("");
				`ifdef ALL
					$display("	Pattern : %3s ", sTmp);
				`else
					$display("	Pattern : %3s ", pattern_num);
				`endif
				$display("	******************************               ");
				$display("	**                          **       |\__||  ");
				$display("	**    OOPS!!                **      / X,X  | ");
				$display("	**                          **    /_____   | ");
				$display("	**    Simulation Failed!!   **   /^ ^ ^ \\  |");
				$display("	**                          **  |^ ^ ^ ^ |w| ");
				$display("	******************************   \\m___m__|_|");
				$display("");
				$display("	Totally has %d errors (Status)               ", errorSt); 
				$display("	Totally has %d errors (Data Memory)        \n", errorDM); 
				$write("%c[0m",27);
		end
	end
	endtask

	// << resultTask  >>
	task resultTask_simple;
	input integer errorSt;
	input integer errorDM;
	begin
		if(errorSt === 0 && errorDM === 0) begin
				$write("%c[1;32m",27);
				`ifdef ALL
					$display("	Pattern : %3s Simulation PASS!!", sTmp);
				`else
					$display("	Pattern : %3s Simulation PASS!!", pattern_num);
				`endif
				$write("%c[0m",27);
		end
		else begin
				$write("%c[1;31m",27);
				`ifdef ALL
					$display("	Pattern : %3s Simulation Failed..........", sTmp);
			
				`else
					$display("	Pattern : %3s Simulation Failed..........", pattern_num);
				`endif
				$display("	Totally has %d errors (Status)               ", errorSt); 
				$display("	Totally has %d errors (Data Memory)        \n", errorDM); 
				$write("%c[0m",27);
		end
	end
	endtask

endmodule