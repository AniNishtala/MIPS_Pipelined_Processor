module imem (
    input wire [5:0] a,
    output wire [31:0] y
);
    reg [31:0] rom [0:63];
    integer n;
    initial begin
        // made change: Pad unused instruction words with NOPs so the pipeline
        // can drain safely after the supplied program's last instruction.
        for (n = 0; n < 64; n = n + 1) rom[n] = 32'b0;
        $readmemh("memfile.mem", rom);
    end
    assign y = rom[a];
endmodule
