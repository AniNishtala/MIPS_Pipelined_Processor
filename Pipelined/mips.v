module mips (
    input wire clk, rst,
    input wire [4:0] ra3,
    input wire [31:0] instr, rd_dm,
    output wire we_dm,
    output wire [31:0] pc_current, alu_out, wd_dm, rd3
);
    wire branch, jump, reg_dst, we_reg, alu_src, dm2reg;
    wire [2:0] alu_ctrl;
    // made change: Separate Decode controls from the Memory-stage write enable.
    wire we_dmD;
    wire [31:0] instrD;

    datapath dp (
        .clk(clk), .rst(rst), .branch(branch), .jump(jump),
        .reg_dst(reg_dst), .we_reg(we_reg), .alu_src(alu_src),
        .dm2reg(dm2reg), .alu_ctrl(alu_ctrl), .we_dmD(we_dmD),
        .ra3(ra3), .instr(instr), .rd_dm(rd_dm),
        .pc_current(pc_current), .alu_out(alu_out), .wd_dm(wd_dm), .rd3(rd3),
        .instr_decode(instrD), .we_dmM_out(we_dm)
    );

    // made change: Decode the instruction saved in IF/ID, not the fetched one.
    controlunit cu (
        .opcode(instrD[31:26]), .funct(instrD[5:0]),
        .branch(branch), .jump(jump), .reg_dst(reg_dst), .we_reg(we_reg),
        .alu_src(alu_src), .we_dm(we_dmD), .dm2reg(dm2reg), .alu_ctrl(alu_ctrl)
    );
endmodule
