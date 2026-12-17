// made change: New hazard unit for the five-stage pipeline.
// Forward select: 00 = ID/EX operand; 10 = MEM ALU result; 01 = WB result.
module hazard_unit (
    input wire validD, uses_rsD, uses_rtD,
    input wire [4:0] rsD, rtD,
    input wire validE, dm2regE,
    input wire [4:0] rsE, rtE, destE,
    input wire validM, we_regM, dm2regM,
    input wire [4:0] destM,
    input wire validW, we_regW,
    input wire [4:0] destW,
    output wire stallF, stallD,
    output reg [1:0] forwardAE, forwardBE
);
    // made change: An immediate consumer of an EX-stage load waits one cycle.
    wire load_use;
    assign load_use = validD && validE && dm2regE && (destE != 0) &&
                      ((uses_rsD && (rsD == destE)) ||
                       (uses_rtD && (rtD == destE)));
    assign stallF = load_use;
    assign stallD = load_use;

    // made change: Prefer the newest producer. A MEM load holds an address,
    // not load data, so that result must not be selected for forwarding.
    always @* begin
        forwardAE = 2'b00;
        forwardBE = 2'b00;
        if (validE) begin
            if (validM && we_regM && !dm2regM && (destM != 0) && (destM == rsE))
                forwardAE = 2'b10;
            else if (validW && we_regW && (destW != 0) && (destW == rsE))
                forwardAE = 2'b01;
            if (validM && we_regM && !dm2regM && (destM != 0) && (destM == rtE))
                forwardBE = 2'b10;
            else if (validW && we_regW && (destW != 0) && (destW == rtE))
                forwardBE = 2'b01;
        end
    end
endmodule
