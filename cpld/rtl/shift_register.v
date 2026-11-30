/*
 * Module: shift_register
 * * Description:
 * This module performs Task 3 of the project.
 * It's an 8-bit Serial-In, Parallel-Out (SIPO) shift register.
 *
 * On the rising edge of clk_int, if shift_enable is high, it:
 * 1. Loads serial_in into the MSB (data_out[7]).
 * 2. Shifts all other bits down one position towards data_out[0].
 *
 * UART sends the LSB (D0) first, so after 8 shifts:
 * - data_out[0] holds D0 (the first bit received)
 * - data_out[7] holds D7 (the last bit received)
 *
 * The final 8-bit bus is data_out[7:0] = {D7, D6, D5, D4, D3, D2, D1, D0}
*/
module shift_register (
    input  wire clk_int,      // Internal 16x Clock
    input  wire reset,        // System Reset
    input  wire shift_enable, // From uart_control FSM
    input  wire serial_in,    // The serial data line
    
    output reg [7:0] data_out  // 8-bit parallel output
);

    always @(posedge clk_int or posedge reset) begin
        if (reset) begin
            data_out <= 8'h00; // Reset the bus to 0
        end
        else if (shift_enable) begin
			// Shifts "down", new bit enters at MSB
			data_out[0] <= data_out[1];
			data_out[1] <= data_out[2];
			data_out[2] <= data_out[3];
			data_out[3] <= data_out[4];
			data_out[4] <= data_out[5];
			data_out[5] <= data_out[6];
			data_out[6] <= data_out[7];
			data_out[7] <= serial_in; // New bit enters at MSB
		end
	end

endmodule
