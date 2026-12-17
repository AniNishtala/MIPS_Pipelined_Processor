// made change: Replaced the single-cycle datapath with IF/ID/EX/MEM/WB stages.
// Stage suffixes: F=Fetch, D=Decode, E=Execute, M=Memory, W=Writeback.
module datapath (
    input wire clk, rst,
    input wire branch, jump, reg_dst, we_reg, alu_src, dm2reg,
    input wire [2:0] alu_ctrl,
    // made change: Decode-stage memory control enters here and leaves in MEM.
    input wire we_dmD,
    input wire [4:0] ra3,
    input wire [31:0] instr, rd_dm,
    output wire [31:0] pc_current, alu_out, wd_dm, rd3,
    output wire [31:0] instr_decode,
    output wire we_dmM_out
);
    // made change: IF/ID pipeline state.
    reg [31:0] pcF;
    wire [31:0] pc_plus4F = pcF + 32'd4;
    reg validD;
    reg [31:0] instrD, pc_plus4D;
    wire [4:0] rsD = instrD[25:21];
    wire [4:0] rtD = instrD[20:16];
    wire [4:0] rdD = instrD[15:11];
    wire [31:0] sign_immD = {{16{instrD[15]}}, instrD[15:0]};
    wire [31:0] jump_targetD = {pc_plus4D[31:28], instrD[25:0], 2'b00};
    wire [31:0] rd1D, rd2D;
    reg uses_rsD, uses_rtD;

    // made change: ID/EX keeps operands, instruction fields and controls together.
    reg validE;
    reg [31:0] rd1E, rd2E, sign_immE, pc_plus4E, jump_targetE;
    reg [4:0] rsE, rtE, rdE;
    reg branchE, jumpE, reg_dstE, we_regE, alu_srcE, we_dmE, dm2regE;
    reg [2:0] alu_ctrlE;
    wire [4:0] destE = reg_dstE ? rdE : rtE;
    wire [1:0] forwardAE, forwardBE;
    reg [31:0] srcAE, forwardedBE;
    wire [31:0] srcBE = alu_srcE ? sign_immE : forwardedBE;
    wire [31:0] alu_resultE;
    wire zeroE;
    wire branch_takenE = validE && branchE && (srcAE == forwardedBE);
    wire redirectE = validE && (jumpE || branch_takenE);
    wire [31:0] branch_targetE = pc_plus4E + (sign_immE << 2);
    wire [31:0] redirect_targetE = jumpE ? jump_targetE : branch_targetE;
    wire stallF, stallD;

    // made change: EX/MEM stores the ALU result, forwarded store data and controls.
    reg validM;
    reg [31:0] alu_outM, store_dataM;
    reg [4:0] destM;
    reg we_regM, we_dmM, dm2regM;

    // made change: MEM/WB stores both possible register-write results.
    reg validW;
    reg [31:0] alu_outW, read_dataW;
    reg [4:0] destW;
    reg we_regW, dm2regW;
    wire [31:0] resultW = dm2regW ? read_dataW : alu_outW;
    wire rf_writeW = validW && we_regW && (destW != 0);

    assign pc_current = pcF;
    assign instr_decode = instrD;
    assign alu_out = alu_outM;
    assign wd_dm = store_dataM;
    assign we_dmM_out = validM && we_dmM;

    // made change: Writeback writes the register file, while Decode reads it.
    // regfile includes WB-to-ID bypass for same-edge write/read dependencies.
    regfile rf (
        .clk(clk), .rst(rst), .we(rf_writeW),
        .ra1(rsD), .ra2(rtD), .ra3(ra3), .wa(destW), .wd(resultW),
        .rd1(rd1D), .rd2(rd2D), .rd3(rd3)
    );

    // made change: Source-use decoding avoids false load stalls on destinations.
    always @* begin
        uses_rsD = 1'b0;
        uses_rtD = 1'b0;
        case (instrD[31:26])
            6'b000000: begin
                case (instrD[5:0])
                    6'h20, 6'h22, 6'h24, 6'h25, 6'h2a: begin
                        uses_rsD = 1'b1;
                        uses_rtD = 1'b1;
                    end
                    default: begin end
                endcase
            end
            6'b001000, 6'b100011: uses_rsD = 1'b1; // ADDI, LW
            6'b101011, 6'b000100: begin           // SW, BEQ
                uses_rsD = 1'b1;
                uses_rtD = 1'b1;
            end
            default: begin end                   // J, bubble
        endcase
    end

    hazard_unit hu (
        .validD(validD), .uses_rsD(uses_rsD), .uses_rtD(uses_rtD),
        .rsD(rsD), .rtD(rtD), .validE(validE), .dm2regE(dm2regE),
        .rsE(rsE), .rtE(rtE), .destE(destE),
        .validM(validM), .we_regM(we_regM), .dm2regM(dm2regM), .destM(destM),
        .validW(validW), .we_regW(we_regW), .destW(destW),
        .stallF(stallF), .stallD(stallD),
        .forwardAE(forwardAE), .forwardBE(forwardBE)
    );

    // made change: Forward both ALU operands; keep forwarded B separately for SW.
    always @* begin
        case (forwardAE)
            2'b10: srcAE = alu_outM;
            2'b01: srcAE = resultW;
            default: srcAE = rd1E;
        endcase
        case (forwardBE)
            2'b10: forwardedBE = alu_outM;
            2'b01: forwardedBE = resultW;
            default: forwardedBE = rd2E;
        endcase
    end
    alu alu (.op(alu_ctrlE), .a(srcAE), .b(srcBE), .zero(zeroE), .y(alu_resultE));

    // made change: PC and IF/ID support hold and flush; redirect beats a stall.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            pcF <= 0;
            validD <= 0;
            instrD <= 0;
            pc_plus4D <= 0;
        end else if (redirectE) begin
            pcF <= redirect_targetE;
            validD <= 0;
            instrD <= 0;
            pc_plus4D <= 0;
        end else if (!stallF) begin
            pcF <= pc_plus4F;
            // made change: All-zero instruction is a harmless NOP/bubble.
            validD <= (instr != 32'b0);
            instrD <= instr;
            pc_plus4D <= pc_plus4F;
        end
    end

    // made change: Bubble EX on a load-use stall; flush younger work on redirect.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            validE <= 0;
            rd1E <= 0; rd2E <= 0; sign_immE <= 0;
            pc_plus4E <= 0; jump_targetE <= 0;
            rsE <= 0; rtE <= 0; rdE <= 0;
            branchE <= 0; jumpE <= 0; reg_dstE <= 0;
            we_regE <= 0; alu_srcE <= 0; we_dmE <= 0; dm2regE <= 0;
            alu_ctrlE <= 3'b010;
        end else if (redirectE || stallD) begin
            validE <= 0;
            branchE <= 0; jumpE <= 0;
            we_regE <= 0; we_dmE <= 0; dm2regE <= 0;
        end else begin
            validE <= validD;
            rd1E <= rd1D; rd2E <= rd2D; sign_immE <= sign_immD;
            pc_plus4E <= pc_plus4D; jump_targetE <= jump_targetD;
            rsE <= rsD; rtE <= rtD; rdE <= rdD;
            branchE <= branch; jumpE <= jump; reg_dstE <= reg_dst;
            we_regE <= we_reg; alu_srcE <= alu_src;
            we_dmE <= we_dmD; dm2regE <= dm2reg;
            alu_ctrlE <= alu_ctrl;
        end
    end

    // made change: Older stages keep advancing during stalls and redirects.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            validM <= 0; alu_outM <= 0; store_dataM <= 0; destM <= 0;
            we_regM <= 0; we_dmM <= 0; dm2regM <= 0;
            validW <= 0; alu_outW <= 0; read_dataW <= 0; destW <= 0;
            we_regW <= 0; dm2regW <= 0;
        end else begin
            validM <= validE;
            alu_outM <= alu_resultE; store_dataM <= forwardedBE; destM <= destE;
            we_regM <= we_regE; we_dmM <= we_dmE; dm2regM <= dm2regE;
            validW <= validM;
            alu_outW <= alu_outM; read_dataW <= rd_dm; destW <= destM;
            we_regW <= we_regM; dm2regW <= dm2regM;
        end
    end
endmodule
