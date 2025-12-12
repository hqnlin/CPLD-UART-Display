/*
 * Module: uart_control
 * * Description:
 * This is the control logic (Finite State Machine) for the CPLD UART receiver.
 * It operates on a 16x oversampling clock (clk_int) to reliably detect
 * the start bit and sample the incoming serial data in the middle of each bit period.
 *
 * It generates two main output pulses:
 * 1. shift_enable: Pulses high for one clk_int cycle when a data bit
 * should be sampled by the shift register.
 * 2. data_ready:   Goes high for ONE FULL CLOCK CYCLE when the data is ready.
 * This is a COMBINATIONAL output to prevent simulation race conditions.
 *
 * Based on the FSM diagram:
 * - S_IDLE: Waits for a falling edge (start bit).
 * - S_START_VERIFY: Waits 8 oversample clocks to check the middle of the start bit.
 * - S_RECEIVE_DATA: Samples all 8 data bits, one every 16 oversample clocks.
 * - S_STOP_BIT: Waits for the stop bit period to pass.
*/
module uart_control (
    // Inputs
    input wire clk_int,       // 16x Oversampling Clock (e.g., 921.6 kHz)
    input wire reset,         // System Reset
    input wire serial_in,     // The serial data line
    
    // Outputs
    output reg  shift_enable, // Pulse to the Shift Register
    output wire data_ready    // Pulse to the LED Decoder (FIXED: changed to 'wire')
);

    // --- FSM State Definitions ---
    // We have 4 states, so we need 2 bits.
    parameter S_IDLE         = 2'b00;
    parameter S_START_VERIFY = 2'b01;
    parameter S_RECEIVE_DATA = 2'b10;
    parameter S_STOP_BIT     = 2'b11;

    // --- Internal Registers ---
    reg [1:0] state; // Current state of the FSM
    
    // --- MODIFIED for 16x ---
    // 4-bit counter for 16x oversampling (counts 0 to 15)
    reg [3:0] oversample_counter; 
    
    // 3-bit counter for the 8 data bits (counts 0 to 7)
    // This does not need to change.
    reg [2:0] bit_counter; 

    // --- FSM and Counter Logic ---
    always @(posedge clk_int or posedge reset) begin
        if (reset) begin
            // Reset all state and outputs
            state                <= S_IDLE;
            oversample_counter   <= 0;
            bit_counter          <= 0;
            shift_enable         <= 0;
            // (FIXED: data_ready removed from reset)
        end else begin
            // Default: keep outputs low (they are single-cycle pulses)
            shift_enable <= 0;
            // (FIXED: data_ready removed from default)

            // FSM logic
            case (state)
                
                S_IDLE: begin
                    if (serial_in == 0) begin
                        // Falling edge detected! This is a potential start bit.
                        // Reset counters and move to verify the start bit.
                        oversample_counter <= 0;
                        bit_counter        <= 0;
                        state              <= S_START_VERIFY;
                    end else begin
                        // Still idle, keep waiting
                        state <= S_IDLE;
                    end
                end
                
                S_START_VERIFY: begin
                    // --- MODIFIED for 16x ---
                    // Wait 8 clocks (half of 16) to get to the middle of the start bit
                    if (oversample_counter == 7) begin 
                        if (serial_in == 0) begin
                            // It's still low. This is a valid start bit.
                            // Reset oversample counter and move to receive data.
                            state                <= S_RECEIVE_DATA;
                            oversample_counter   <= 0;
                        end else begin
                            // It went high. It was a noise glitch. Go back to idle.
                            state <= S_IDLE;
                        end
                    end else begin
                        // Not at the middle yet, keep counting.
                        oversample_counter <= oversample_counter + 1;
                    end
                end
                
                S_RECEIVE_DATA: begin
                    // --- MODIFIED for 16x ---
                    // Wait for a full bit period (16 oversample clocks)
                    if (oversample_counter == 15) begin
                        // We are at the middle of a data bit. Time to sample.
                        shift_enable       <= 1; // Pulse shift_enable for one clock
                        oversample_counter <= 0;
                        
                        if (bit_counter == 7) begin
                            // We just sampled the 8th and final data bit (D7)
                            // Move to the stop bit state
                            state <= S_STOP_BIT;
                        end else begin
                            // Not done yet, increment bit_counter and stay in this state
                            bit_counter <= bit_counter + 1;
                            state       <= S_RECEIVE_DATA;
                        end
                    end else begin
                        // Not at the sampling point yet, keep counting.
                        oversample_counter <= oversample_counter + 1;
                    end
                end
                
                S_STOP_BIT: begin
                    // --- MODIFIED for 16x ---
                    // Wait for the stop bit period to pass (16 oversample clocks)
                    if (oversample_counter == 15) begin
                        // Stop bit period is over. The byte is fully received.
                        state    <= S_IDLE; // Go back to idle, wait for next byte
                        oversample_counter <= 0; // Reset counter
                        // (FIXED: data_ready pulse removed from here)
                    end else begin
                        // Wait for the stop bit period to end.
                        oversample_counter <= oversample_counter + 1;
                    end
                end
                
                default: begin
                    // Failsafe: if state is unknown, reset to idle.
                    state <= S_IDLE;
                end
                
            endcase
        end
    end
    
    // --- FIX: Combinational logic for data_ready ---
    // This makes the pulse active for the entire final clock cycle,
    // solving the race condition.
    assign data_ready = (state == S_STOP_BIT) && (oversample_counter == 15);

endmodule