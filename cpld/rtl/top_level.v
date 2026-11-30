module top_level (
    input  wire CLKEXT,    // 1.8432 MHz clock from board
    input  wire UART_RX,   // From STM32 TX pin
    input  wire RESET,     // Active-HIGH reset
    output wire [6:0] SEG_TENS,
    output wire [6:0] SEG_ONES
);

    //----------------------------------------------------------------------
    // 1) Internal clock @ 921.6 kHz (16x oversampling)
    //----------------------------------------------------------------------
    wire clk_int;

    clock_divider u_div (
        .CLKEXT (CLKEXT),
        .reset  (RESET),
        .clk_int(clk_int)
    );

    //----------------------------------------------------------------------
    // 2) UART receiver control FSM
    //----------------------------------------------------------------------
    wire shift_enable;
    wire data_ready;

    uart_control u_ctrl (
        .clk_int      (clk_int),
        .reset        (RESET),
        .serial_in    (UART_RX),
        .shift_enable (shift_enable),
        .data_ready   (data_ready)
    );

    //----------------------------------------------------------------------
    // 3) Shift register to capture 8 bits from UART
    //----------------------------------------------------------------------
    wire [7:0] rx_byte;

    shift_register u_shift (
        .clk_int     (clk_int),
        .reset       (RESET),
        .shift_enable(shift_enable),
        .serial_in   (UART_RX),
        .data_out    (rx_byte)
    );

    //----------------------------------------------------------------------
    // 4) LED decoder – splits byte into TENS and ONES BCD digits
    //----------------------------------------------------------------------
    led_decoder u_led (
        .clk_int   (clk_int),
        .reset     (RESET),
        .data_ready(data_ready),
        .data_in   (rx_byte),     // FULL BYTE FROM STM32
        .seg_tens  (SEG_TENS),
        .seg_ones  (SEG_ONES)
    );

endmodule
