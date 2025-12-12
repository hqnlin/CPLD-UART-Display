module top_level (
    input  wire CLKEXT,
    input  wire RESET,    // unused
    input  wire UART_RX,  // unused

    output wire [6:0] SEG_TENS,
    output wire [6:0] SEG_ONES
);

    reg [23:0] cnt = 24'd0;

    always @(posedge CLKEXT) begin
        cnt <= cnt + 24'd1;
    end

    // bit 20 toggles ~0.9 times per second
    wire slow_blink = cnt[20];

    // Common-anode: 0 = ON, 1 = OFF
    assign SEG_ONES = slow_blink ? 7'b1111111 : 7'b0000001; // blink "0"
    assign SEG_TENS = 7'b0000001;                           // steady "0"

endmodule
