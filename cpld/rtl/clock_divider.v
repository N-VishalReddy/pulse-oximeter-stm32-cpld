module clock_divider (
    input  wire CLKEXT, // External 1.8432 MHz Clock
    input  wire reset,  // System Reset
    output reg  clk_int // Internal 921.6 kHz Clock
);

    always @(posedge CLKEXT or posedge reset) begin
        if (reset) begin
            clk_int <= 0;
        end else begin
            clk_int <= ~clk_int; // Toggle on every clock edge
        end
    end

endmodule