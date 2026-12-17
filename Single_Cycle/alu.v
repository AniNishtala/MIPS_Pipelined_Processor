module alu (
    input wire [2:0] op,
    input wire [31:0] a, b,
    output wire zero,
    output reg [31:0] y
);
    assign zero = (y == 0);

    always @* begin
        case (op)
            3'b000: y = a & b;
            3'b001: y = a | b;
            3'b010: y = a + b;
            3'b110: y = a - b;
            3'b111: y = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            default: y = 32'b0;
        endcase
    end
endmodule
