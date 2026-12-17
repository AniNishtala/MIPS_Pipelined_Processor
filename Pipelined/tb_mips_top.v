// made change: Self-checking pipeline testbench for the supplied memfile.mem.
`timescale 1ns/1ps
module tb_mips_top;
    reg clk, rst;
    wire we_dm;
    wire [31:0] pc_current, instr, alu_out, wd_dm, rd_dm, rd3;
    integer cycles, failures, j;
    reg finished;

    mips_top DUT (
        .clk(clk), .rst(rst), .ra3(5'd16), .we_dm(we_dm),
        .pc_current(pc_current), .instr(instr), .alu_out(alu_out),
        .wd_dm(wd_dm), .rd_dm(rd_dm), .rd3(rd3)
    );

    // made change: Convenient stage aliases for waveform screenshots.
    wire [31:0] instrD = DUT.mips.dp.instrD;
    wire validD = DUT.mips.dp.validD;
    wire validE = DUT.mips.dp.validE;
    wire validM = DUT.mips.dp.validM;
    wire validW = DUT.mips.dp.validW;
    wire [31:0] alu_resultE = DUT.mips.dp.alu_resultE;
    wire [31:0] resultW = DUT.mips.dp.resultW;
    wire [4:0] destW = DUT.mips.dp.destW;
    wire rf_writeW = DUT.mips.dp.rf_writeW;
    wire stallF = DUT.mips.dp.stallF;
    wire redirectE = DUT.mips.dp.redirectE;
    wire [1:0] forwardAE = DUT.mips.dp.forwardAE;
    wire [1:0] forwardBE = DUT.mips.dp.forwardBE;

    task tick;
        begin
            clk = 0; #5;
            clk = 1; #5;
        end
    endtask

    task check_reg;
        input [4:0] number;
        input [31:0] expected;
        begin
            if (DUT.mips.dp.rf.rf[number] !== expected) begin
                $display("FAIL: r%0d expected %08h got %08h", number, expected,
                         DUT.mips.dp.rf.rf[number]);
                failures = failures + 1;
            end
        end
    endtask

    initial begin
        clk = 0; rst = 1; failures = 0; cycles = 0; finished = 0;
        #10; rst = 0;
        // made change: Stop AFTER the last instruction's WB edge, not at a
        // Fetch PC value. The timeout catches hangs without wrapping instruction ROM.
        while (!finished && cycles < 60) begin
            clk = 0; #5;
            // Before the rising edge: identify the last ADD (r16 = 133) in WB.
            finished = rf_writeW && (destW == 16) && (resultW == 32'd133);
            clk = 1; #5;
            cycles = cycles + 1;
        end
        if (!finished) begin
            $display("FAIL: final writeback did not occur within 60 cycles");
            failures = failures + 1;
        end

        // made change: Check every register and the store/load result against
        // architectural results calculated from the ORIGINAL supplied program.
        check_reg(0,0);
        for (j = 1; j < 8; j = j + 1) check_reg(j,0);
        check_reg(8,13); check_reg(9,15); check_reg(10,1); check_reg(11,10);
        check_reg(12,13); check_reg(13,100); check_reg(14,20); check_reg(15,120);
        check_reg(16,133); check_reg(17,5); check_reg(18,50);
        check_reg(19,1); check_reg(20,2); check_reg(21,2);
        for (j = 22; j < 29; j = j + 1) check_reg(j,0);
        check_reg(29,32'h100); check_reg(30,0); check_reg(31,0);
        // Retain the starter's address wiring: byte address 0x100 maps to ram[0]
        // because mips_top connects only alu_out[7:2] to the 64-word data memory.
        if (DUT.dmem.ram[0] !== 32'd13) begin
            $display("FAIL: data memory word 0 expected 13 got %08h", DUT.dmem.ram[0]);
            failures = failures + 1;
        end
        for (j = 1; j < 64; j = j + 1)
            if (DUT.dmem.ram[j] !== 32'hffffffff) begin
                $display("FAIL: unexpected write to data memory word %0d", j);
                failures = failures + 1;
            end
        if (failures == 0)
            $display("PASS: supplied program, all 32 registers and 64 memory words; %0d cycles", cycles);
        else
            $fatal(1,"FAIL: %0d checks failed", failures);
        $finish;
    end
endmodule
