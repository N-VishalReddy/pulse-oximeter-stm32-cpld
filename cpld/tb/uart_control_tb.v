/*
 * Module: uart_control_tb
 * * Description:
 * This is a test bench for the 16x oversampling uart_control module.
 *
 * It will:
 * 1. Generate a 921.6 kHz clock (1085 ns period) for clk_int.
 * 2. Send one complete UART byte: 8'b11001010
 * (Start bit -> 0,1,0,1,0,0,1,1 -> Stop bit)
 * 3. Monitor the outputs.
 *
 * How to check if it's working:
 * - Run this simulation in ModelSim (or Questa).
 * - Look at the waveform.
 * - You should see 'shift_enable' pulse HIGH for one clock cycle
 * exactly 8 times, once in the middle of each data bit.
 * - You should see 'data_ready' pulse HIGH for one clock cycle
 * at the end of the stop bit.
*/
`timescale 1ns / 1ps

module uart_control_tb;

    // --- Clock Period Definition ---
    // clk_int = 1.8432 MHz / 2 = 921.6 kHz
    // Period = 1 / 921600 Hz = 1085.06 ns. We'll round to 1085.
    localparam CLK_PERIOD_NS = 1085;
    
    // One bit period = 16 oversampling clocks
    localparam BIT_PERIOD = CLK_PERIOD_NS * 16;

    // --- Test Bench Signals ---
    reg  clk_int;
    reg  reset;
    reg  serial_in;
    
    wire shift_enable;
    wire data_ready;
    
    // --- Instantiate the Design Under Test (DUT) ---
    uart_control dut (
        .clk_int(clk_int),
        .reset(reset),
        .serial_in(serial_in),
        .shift_enable(shift_enable),
        .data_ready(data_ready)
    );

    // --- 1. Clock Generation ---
    initial begin
        clk_int = 0;
        forever #(CLK_PERIOD_NS / 2) clk_int = ~clk_int;
    end
    
    // --- 2. Test Sequence ---
    initial begin
        // --- Initialize and Reset ---
        reset     = 1;
        serial_in = 1; // Start with the line IDLE
        #(CLK_PERIOD_NS * 10); // Hold reset for 10 clocks
        reset     = 0;
        #(CLK_PERIOD_NS * 20); // Wait for a bit
        
        // --- Send the byte 8'b11001010 ---
        // UART sends LSB first, so the order is 0-1-0-1-0-0-1-1
        
        // --- START BIT (LOW) ---
        serial_in = 0;
        #(BIT_PERIOD);
        
        // --- DATA BIT 0 (LSB) = 0 ---
        serial_in = 0;
        #(BIT_PERIOD);
        
        // --- DATA BIT 1 = 1 ---
        serial_in = 1;
        #(BIT_PERIOD);
        
        // --- DATA BIT 2 = 0 ---
        serial_in = 0;
        #(BIT_PERIOD);
        
        // --- DATA BIT 3 = 1 ---
        serial_in = 1;
        #(BIT_PERIOD);
        
        // --- DATA BIT 4 = 0 ---
        serial_in = 0;
        #(BIT_PERIOD);
        
        // --- DATA BIT 5 = 0 ---
        serial_in = 0;
        #(BIT_PERIOD);
        
        // --- DATA BIT 6 = 1 ---
        serial_in = 1;
        #(BIT_PERIOD);
        
        // --- DATA BIT 7 (MSB) = 1 ---
        serial_in = 1;
        #(BIT_PERIOD);
        
        // --- STOP BIT (HIGH) ---
        serial_in = 1;
        #(BIT_PERIOD);
        
        // --- IDLE ---
        serial_in = 1;
        #(BIT_PERIOD * 2); // Wait for 2 more bit periods
        
        // --- End Simulation ---
        $stop;
    end
    
    // --- 3. Monitor (Optional, but useful for console) ---
    initial begin
        // This will print to the console in ModelSim/Questa
        $monitor("Time=%0t  serial_in=%b  shift_enable=%b  data_ready=%b  oversample_count=%d  bit_count=%d  state=%b",
                 $time, serial_in, shift_enable, data_ready, 
                 dut.oversample_counter, dut.bit_counter, dut.state);
    end

endmodule