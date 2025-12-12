/*
 * Module: top_level_selftest
 * Description:
 * 1-second BCD counter from 00 to 99 using the 1.8432 MHz crystal.
 */
module top_level_selftest (
    input  wire CLKEXT,    // 1.8432 MHz Clock from board
    input  wire RESET,     // Active-LOW reset from the board

    output wire [6:0] SEG_TENS,
    output wire [6:0] SEG_ONES
);

    // Internal active-HIGH reset
    wire reset_int = ~RESET;

    // --- 1. Slow Clock Generator (1 Hz tick) ---
    reg [20:0] slow_clk_counter;
    wire tick;

    always @(posedge CLKEXT or posedge reset_int) begin
        if (reset_int) begin
            slow_clk_counter <= 21'd0;
        end else begin
            if (slow_clk_counter == 21'd1843199)
                slow_clk_counter <= 21'd0;
            else
                slow_clk_counter <= slow_clk_counter + 21'd1;
        end
    end

    assign tick = (slow_clk_counter == 21'd1843199); // 1-cycle pulse each second

    // --- 2. BCD Counter (00–99) ---
    reg [3:0] tens_digit;
    reg [3:0] ones_digit;

    always @(posedge CLKEXT or posedge reset_int) begin
        if (reset_int) begin
            tens_digit <= 4'd0;
            ones_digit <= 4'd0;
        end else if (tick) begin
            if (ones_digit == 4'd9) begin
                ones_digit <= 4'd0;
                if (tens_digit == 4'd9)
                    tens_digit <= 4'd0;   // 99 → 00
                else
                    tens_digit <= tens_digit + 4'd1;
            end else begin
                ones_digit <= ones_digit + 4'd1;
            end
        end
    end

    // --- 3. 7-segment decoders ---
    bcd_to_7seg decoder_tens (
        .bcd_in(tens_digit),
        .seg(SEG_TENS)
    );

    bcd_to_7seg decoder_ones (
        .bcd_in(ones_digit),
        .seg(SEG_ONES)
    );

endmodule
