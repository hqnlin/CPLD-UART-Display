# CPLD UART Display: Serial Receiver and 7-Segment Driver

**Intel MAX II CPLD · Verilog · Quartus Prime · RS-485 · Oct to Dec 2025**

A remote display board that receives a number over a serial cable and shows it on two 7-segment displays. All of the receiving and decoding is done in **digital logic on a CPLD**, not on a microcontroller.

It was built as part of my [pulse oximeter project](https://github.com/hqnlin/STM32-Pulse-Oximeter), where it shows the SpO₂ reading sent from the STM32. This was a team build. My main parts were the **clock divider** and the **7-segment decoder**.

<p align="center">
  <img src="images/display_working.jpg" alt="Finished display board showing a number" width="420">
</p>
<p align="center"><em>The finished display board.</em></p>

---

## At a glance

| | |
|---|---|
| **Hardware** | Intel MAX II EPM240 CPLD board, 1.8432 MHz crystal oscillator, SN65HVD1780 RS-485 transceiver, two 7-segment LED displays, stripboard |
| **Software** | Verilog in Quartus Prime, simulated with waveform (VWF) files |
| **Communication** | UART at 57,600 baud (8 data bits, no parity, 1 stop bit) over RS-485 |
| **Key skills** | Digital logic design, state machines, Boolean simplification, timing, stripboard layout and soldering |

A **CPLD** (Complex Programmable Logic Device) is a chip you can "wire up" with code, so it behaves like a custom logic circuit.

---

## How it works

```mermaid
flowchart LR
    A[STM32] -- UART --> B[RS-485<br/>transceiver]
    B -- twisted pair --> C[RS-485<br/>transceiver]
    C --> D[CPLD<br/>UART receiver]
    E[1.8432 MHz<br/>crystal] --> F[Clock divider]
    F --> D
    D --> G[7-segment<br/>decoder]
    G --> H[Two 7-segment<br/>displays]
```

1. **Send.** The STM32 packs a two-digit number into one byte as two 4-bit **BCD** (binary coded decimal) digits, for example 97 becomes `1001 0111`, and sends it over UART.
2. **Carry.** **RS-485** sends the signal as the difference between two wires, which makes it resistant to noise over long cables. A transceiver chip at each end converts to and from normal logic levels.
3. **Receive.** On the CPLD, a **state machine** (FSM) watches for the start bit, checks it is real, then samples each bit in its middle and shifts it into a **shift register**, turning the serial stream back into a parallel byte.
4. **Display.** The decoder turns each 4-bit digit into the 7 signals that light up the right segments.

---

## What I built

### 1. Clock divider
- The crystal runs at 1.8432 MHz. Dividing it by 2 gives **921.6 kHz**, which is exactly **16 times** the 57,600 baud rate.
- This is called **16× oversampling**. Taking 16 samples per bit lets the receiver find the middle of each bit, where the signal is most stable.

```verilog
always @(posedge CLKEXT or posedge reset) begin
    if (reset) clk_int <= 0;
    else       clk_int <= ~clk_int;   // toggle every edge = divide by 2
end
```

### 2. 7-segment decoder
- Wrote the truth table for digits 0 to 9 for a **common anode** display (a `0` turns a segment on).
- We first drew the logic gates by hand in Quartus, but it was slow and easy to get wrong. I switched the design to **Verilog**, which was quicker to write and much easier to debug. Invalid inputs (10 to 15) blank the display.
- The received byte is **latched** (held) until the next one arrives, so the display does not flicker while new bits come in.
- Wrote small **self-test designs** to check the hardware on its own: one lights each segment in turn to confirm the pin wiring, and one counts 00 to 99 once a second.

### 3. Display board hardware
- Built the board on stripboard with the CPLD, crystal oscillator, RS-485 receiver and displays, after first testing everything on a breadboard.
- Checked the serial signal with an oscilloscope to make sure the bit timing matched the receiver.

<p align="center">
  <img src="images/breadboard_prototype.jpg" alt="Display board prototype on breadboard" width="280">
  <img src="images/stripboard.jpg" alt="Finished stripboard display board" width="280">
  <img src="images/uart_scope.jpg" alt="Serial signal on an oscilloscope" width="280">
</p>
<p align="center"><em>Left: breadboard prototype. Middle: the finished stripboard. Right: checking the serial signal on the oscilloscope.</em></p>

---

## Results

| Part | Outcome |
|---|---|
| Clock divider | 921.6 kHz sampling clock from the 1.8432 MHz crystal |
| UART receiver | State machine and shift register designed and simulated |
| 7-segment decoder | Showed digits 0 to 9 correctly on both displays in the hardware self-test |
| Display board | Built and working on stripboard |

---

## Repository layout

```
src/
  clock_divider.v    1.8432 MHz to 921.6 kHz (16x the baud rate)
  uart_control.v     State machine: start bit check and bit timing
  shift_register.v   Serial in, parallel out (8 bits)
  led_decoder.v      Latches the byte and drives both 7-segment displays
tests/
  segment_test.v       Lights each segment in turn to check pin wiring
  top_level_selftest.v Counts 00 to 99 once a second
  top_level_design.v   Simple blink test for the display
```

---

## What I learned

- **Code beats drawing for logic.** Verilog cut errors and made changes fast compared with placing gates by hand.
- **Simulate first.** Waveform simulations caught logic mistakes before touching the hardware.
- **Timing is everything in serial links.** The receiver only works if both ends agree on the baud rate and sample at the right moment.
- **Next time** I would add support for showing 100, which needs a slightly more complex message format.
