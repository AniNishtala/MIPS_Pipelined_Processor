module regfile (
    input wire clk, we,
    input wire [4:0] ra1, ra2, ra3, wa,
    input wire [31:0] wd,
    output wire [31:0] rd1, rd2, rd3,
    input wire rst
);
    reg [31:0] rf [0:31];
    integer n;
    initial begin
        for (n = 0; n < 32; n = n + 1) rf[n] = 0;
        rf[29] = 32'h100; // Retain the starter stack-pointer initialization.
    end

    // made change: Protect register zero and use nonblocking clocked assignments.
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (n = 0; n < 32; n = n + 1) rf[n] <= 0;
            rf[29] <= 32'h100;
        end else if (we && (wa != 0)) begin
            rf[wa] <= wd;
        end
    end

    // made change: WB-to-ID bypass makes a same-cycle write visible to Decode
    // before the edge that captures the operands into ID/EX.
    assign rd1 = (ra1 == 0) ? 32'b0 :
                 ((we && (wa == ra1) && (wa != 0)) ? wd : rf[ra1]);
    assign rd2 = (ra2 == 0) ? 32'b0 :
                 ((we && (wa == ra2) && (wa != 0)) ? wd : rf[ra2]);
    assign rd3 = (ra3 == 0) ? 32'b0 :
                 ((we && (wa == ra3) && (wa != 0)) ? wd : rf[ra3]);
endmodule
