/*
 * Module: segment_test
 * * Description:
 * This module cycles through the 7 segments one by one.
 * It helps verify if the physical pin assignments match the logical segments.
 *
 * Sequence:
 * 1. Segment A (Top)
 * 2. Segment B (Top Right)
 * 3. Segment C (Bottom Right)
 * ... etc ...
 *
 * This assumes a Common Anode display (0 = ON).
*/
module segment_test (
    input  wire CLKEXT,   // 1.8432 MHz Clock
    input  wire RESET,    // System Reset
    
    output wire [6:0] SEG_TENS,
    output wire [6:0] SEG_ONES
);

    // --- 1. Slow Clock (1 Hz) ---
    reg [20:0] counter;
    wire tick;

    always @(posedge CLKEXT or posedge RESET) begin
        if (RESET) begin
            counter <= 0;
        end else begin
            counter <= counter + 1;
            if (counter == 1843199) counter <= 0;
        end
    end
    
    assign tick = (counter == 1843199);

    // --- 2. Segment Rotator ---
    // Start with only MSB (Segment A) LOW (Active)
    // 7'b0111111 -> Bit 6 is 0.
    reg [6:0] pattern;

    always @(posedge CLKEXT or posedge RESET) begin
        if (RESET) begin
            pattern <= 7'b0111111; // Start with Segment A ON
        end 
        else if (tick) begin
            // Rotate the "0" to the right to light up the next segment
            // {pattern[0], pattern[6:1]} moves the bit from right to left,
            // essentially walking the '0' through the positions.
            pattern <= {pattern[0], pattern[6:1]};
        end
    end

    // Connect the pattern to both displays
    assign SEG_TENS = pattern;
    assign SEG_ONES = pattern;

endmodule
