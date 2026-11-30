/*
 * Module: bcd_to_7seg
 * * Description:
 * This is a sub-module for the LED Decoder.
 * It converts a 4-bit BCD (Binary Coded Decimal) input into
 * 7 signals for a 7-segment display.
 *
 * This design assumes a COMMON ANODE display, where:
 * '0' = Segment ON
 * '1' = Segment OFF
 *
 * Segments are:
 * --a--
 * f     b
 * --g--
 * e     c
 * --d--
*/
module bcd_to_7seg (
    input  wire [3:0] bcd_in, // 4-bit BCD input (0-9)
    output reg  [6:0] seg     // 7-segment output (a,b,c,d,e,f,g)
);
		
    // 7-bit patterns for digits 0-9 (Common Anode)
    // {a, b, c, d, e, f, g}
    localparam D_0 = 7'b0000001;
    localparam D_1 = 7'b1001111;
    localparam D_2 = 7'b0010010;
    localparam D_3 = 7'b0000110;
    localparam D_4 = 7'b1001100;
    localparam D_5 = 7'b0100100; // This is 7'h24
    localparam D_6 = 7'b0100000;
    localparam D_7 = 7'b0001111;
    localparam D_8 = 7'b0000000;
    localparam D_9 = 7'b0000100; // This is 7'h04
    localparam D_BLANK = 7'b1111111; // All segments OFF

    // Combinational logic to set the segments
    always @(*) begin
        case (bcd_in)
            4'h0:    seg = D_0;
            4'h1:    seg = D_1;
            4'h2:    seg = D_2;
            4'h3:    seg = D_3;
            4'h4:    seg = D_4;
            4'h5:    seg = D_5;
            4'h6:    seg = D_6;
            4'h7:    seg = D_7;
            4'h8:    seg = D_8;
            4'h9:    seg = D_9;
            default: seg = D_BLANK; // Display blank for invalid BCD (10-15)
        endcase
    end
endmodule


/*
 * Module: led_decoder
 * * Description:
 * This module performs Task 4 of the project.
 * It takes the 8-bit parallel byte (containing two 4-bit BCD digits)
 * and decodes them for two 7-segment displays.
 *
 * Byte format (sent by the STM32): data_in[7:4] = TENS digit,
 * data_in[3:0] = ONES digit.
*/
module led_decoder (
    input wire clk_int,
    input wire reset,
    input wire data_ready,   // Pulse from control FSM
    input wire [7:0] data_in, // Parallel data from shift_register
    
    output wire [6:0] seg_tens, // 7-segment output for TENS digit
    output wire [6:0] seg_ones  // 7-segment output for ONES digit
);

    // Internal register to hold the stable data for the displays
    reg [7:0] latched_data;

    // Latch the data
    // When data_ready pulses, we sample the data_in bus
    // and hold that value in 'latched_data'.
    always @(posedge clk_int or posedge reset) begin
        if (reset) begin
            latched_data <= 8'h00; // Reset to a blank state (all segments off)
        end 
        else if (data_ready) begin
            latched_data <= data_in; // Latch the new byte
        end
        else begin
            latched_data <= latched_data; // Explicitly hold the value
        end
    end

    // Decoder Instantiations
    // These are now driven by the STABLE latched_data,
    // not the "live" data_in. This prevents flickering.

    bcd_to_7seg decoder_tens (
        .bcd_in(latched_data[7:4]), // TENS digit is the high 4 bits
        .seg(seg_tens)
    );
    
    bcd_to_7seg decoder_ones (
        .bcd_in(latched_data[3:0]), // ONES digit is the low 4 bits
        .seg(seg_ones)
    );

endmodule