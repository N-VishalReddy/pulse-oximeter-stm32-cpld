/*
 * Module: top_level_tb1
 * * Description:
 * This is a clean test bench for the complete top_level UART receiver.
 * It uses precise, integer-only delays and sends the BCD value for "59".
 *
 * TEST DATA:
 * BCD value for "59", which is 8'b0101_1001.
 *
 * EXPECTED OUTPUT:
 * - SEG_TENS = 7'h24 (pattern for '5')
 * - SEG_ONES = 7'h04 (pattern for '9')
*/

// Use a precise timescale to avoid non-integer delay errors
`timescale 1ps / 1ps

module top_level_tb;

    // --- Period Definitions (in picoseconds) ---
    
    // CLKEXT = 1.8432 MHz
    // Period = 1 / 1,843,200 Hz = 542,534.78 ps
    // We'll round to the nearest integer: 542,535 ps
    // Half Period = 271,268 ps (rounded)
    localparam CLK_HALF_PERIOD_PS = 271268;

    // Baud Rate = 57,600
    // Bit Period = 1 / 57,600 Hz = 17,361,111.1 ps
    // We'll round to the nearest integer: 17,361,111 ps
    localparam BIT_PERIOD_PS = 17361111; 

    // --- Test Bench Signals ---
    reg  CLKEXT;
    reg  RESET;
    reg  UART_RX;
    
    wire [6:0] SEG_TENS;
    wire [6:0] SEG_ONES;
    
    // --- Instantiate the Design Under Test (DUT) ---
    // This connects to your main "top_level.v" file
    top_level dut (
        .CLKEXT(CLKEXT),
        .RESET(RESET),
        .UART_RX(UART_RX),
        .SEG_TENS(SEG_TENS),
        .SEG_ONES(SEG_ONES)
    );

    // --- 1. Clock Generation ---
    initial begin
        CLKEXT = 0;
        forever #CLK_HALF_PERIOD_PS CLKEXT = ~CLKEXT;
    end
    
    // --- 2. Test Sequence (Sends BCD "59") ---
    initial begin
        // --- Initialize and Reset ---
        RESET   = 1;
        UART_RX = 1; // Start with the line IDLE
        #(CLK_HALF_PERIOD_PS * 2 * 20); // Hold reset for 20 full clocks
        RESET   = 0;
        #(CLK_HALF_PERIOD_PS * 2 * 40); // Wait for 40 full clocks
        
        // --- Send the byte 8'b0101_1001 ("59" in BCD) ---
        // BCD "9" (LSB nibble) = 1001
        // BCD "5" (MSB nibble) = 0101
        // UART sends LSB first, so the order is 1-0-0-1 (for '9') then 1-0-1-0 (for '5')
        
        // --- START BIT (LOW) ---
        UART_RX = 0;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 0 (LSB of '9') = 1 ---
        UART_RX = 1;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 1 = 0 ---
        UART_RX = 0;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 2 = 0 ---
        UART_RX = 0;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 3 (MSB of '9') = 1 ---
        UART_RX = 1;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 4 (LSB of '5') = 1 ---
        UART_RX = 1;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 5 = 0 ---
        UART_RX = 0;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 6 = 1 ---
        UART_RX = 1;
        #(BIT_PERIOD_PS);
        
        // --- DATA BIT 7 (MSB of '5') = 0 ---
        UART_RX = 0;
        #(BIT_PERIOD_PS);
        
        // --- STOP BIT (HIGH) ---
        UART_RX = 1;
        #(BIT_PERIOD_PS);
        
        // --- IDLE ---
        UART_RX = 1;
        #(BIT_PERIOD_PS * 2); // Wait for 2 more bit periods
        
        // --- End Simulation ---
        $stop;
    end

endmodule