# Pulse Oximeter: STM32 Signal Processing + CPLD Display over RS-485

A prototype heart-rate and blood-oxygen (SpO₂) monitor built as a 4-person, 2nd-year group design project (EEEE2070 Electronic Systems Group Design Project, University of Nottingham, 2025–26).

A finger probe shines red and infrared light through the fingertip. An analogue front end turns the photodiode current into a voltage, an **STM32 Nucleo-L476RG** samples it and works out SpO₂ and heart rate, and the result is sent over an **RS-485** differential link to a separate display board. On that board an **Intel MAX II EPM240 CPLD** decodes the serial data in hardware and drives a two-digit 7-segment display. An SSD1306 OLED on the sensor side shows both readings.

<!-- Add a photo of the finished system here, e.g. docs/images/system.jpg -->
<!-- ![Finished system](docs/images/system.jpg) -->

---

## System overview

```mermaid
flowchart LR
    P[Finger probe<br/>Red + IR LEDs<br/>photodiode] --> A[Analogue front end<br/>TIA + filter / gain]
    A --> M[STM32 Nucleo-L476RG<br/>ADC sampling<br/>SpO2 + FFT heart rate]
    M --> O[SSD1306 OLED<br/>SpO2 + BPM]
    M -- UART 57600 baud --> T1[RS-485 transceiver<br/>SN65HVD1780]
    T1 == differential pair ==> T2[RS-485 transceiver]
    T2 --> C[MAX II EPM240 CPLD<br/>Verilog UART receiver<br/>BCD to 7-seg]
    C --> D[2-digit 7-segment display]
```

| Subsystem | Technology |
|---|---|
| Sensor drive | Two STM32 timers (TIM2/TIM3) in master/slave PWM, driving the red and IR LEDs alternately |
| Acquisition | Two 12-bit ADCs triggered together by TIM4 at 1 kHz: one on the TIA output (DC level), one on the amplified signal (AC pulse) |
| Processing | SpO₂ from the ratio-of-ratios; heart rate from a 512-point FFT (ARM CMSIS-DSP) |
| Link | UART → RS-485 differential bus, 57 600 baud, 8N1 |
| Display logic | Verilog on an Intel MAX II CPLD (Quartus Prime): clock divider, UART receiver FSM, shift register, BCD-to-7-segment decoder |
| PCB | KiCad 9 layout for the analogue front end and Nucleo carrier |

---

## My contribution

This was a team project. My parts were:

- **CPLD logic design (main contribution).** Designed the top-level CPLD system and wrote the Verilog UART receiver ([`cpld/rtl/uart_control.v`](cpld/rtl/uart_control.v)), then integrated it with the shift register and display decoder.
- **PCB layout.** Turned the breadboarded analogue front end into the KiCad PCB layout ([`hardware/pcb/`](hardware/pcb/)).
- **SpO₂ calculation and integration.** Implemented the SpO₂ calculation and brought it into the top-level firmware, with a teammate handling debugging and validation.
- **Debugging and review.** Reviewed teammates' Verilog and helped track down timing problems across the system.

Teammates led the analogue signal conditioning and the STM32 ADC configuration, and contributed to the rest of the firmware and the display-board hardware.

---

## How it works

### 1. SpO₂: ratio-of-ratios (`firmware/Core/Src/spo2.c`)

Blood absorbs red and infrared light differently depending on how much oxygen it carries. For each wavelength, the firmware splits the signal into:

- **DC**: the steady absorption from tissue and bone (mean of the TIA samples)
- **AC**: the small pulsing part caused by each heartbeat (peak-to-peak of the amplified samples)

```
R = (AC_red / DC_red) / (AC_ir / DC_ir)
SpO2 ≈ 110 − 25·R      (empirical linear calibration, clamped to 70–100 %)
```

ADC interrupts sort each sample into a red or IR buffer depending on which LED is on at that moment. When both 512-sample buffers are full, the main loop computes the result.

### 2. Heart rate: FFT peak search (`firmware/Core/Src/heart_rate.c`)

1. Remove the DC offset (subtract the mean).
2. Apply a Hamming window to reduce spectral leakage.
3. Run a 512-point real FFT with CMSIS-DSP (`arm_rfft_fast_f32`).
4. Look for the strongest peak between 0.8 and 3 Hz (48–180 BPM) only, so drift and noise outside that band are ignored.
5. Convert the peak's frequency to BPM, then smooth it with a first-order IIR filter (`0.8·old + 0.2·new`) so the reading doesn't jump.

### 3. CPLD UART receiver and display (`cpld/rtl/`)

The CPLD gets the serial data with **no clock alongside it**, so it has to work out bit timing itself. Think of it as listening to someone reading digits at a fixed pace: once you hear them start, you count beats and take each note halfway through its beat, where it's clearest.

```mermaid
flowchart LR
    CLK[1.8432 MHz crystal] --> DIV[clock_divider<br/>÷2 = 921.6 kHz<br/>= 16 × 57 600]
    RX[UART_RX] --> FSM[uart_control<br/>FSM]
    DIV --> FSM
    FSM -- shift_enable --> SR[shift_register<br/>8-bit SIPO]
    RX --> SR
    SR -- byte --> DEC[led_decoder<br/>latch + 2 × BCD→7-seg]
    FSM -- data_ready --> DEC
    DEC --> SEG[Tens + ones<br/>7-segment]
```

- **`clock_divider`** halves the 1.8432 MHz crystal to 921.6 kHz, which is exactly 16× the 57 600 baud rate, so each bit lasts 16 clock ticks.
- **`uart_control`** is a 4-state FSM: `IDLE → START_VERIFY → RECEIVE_DATA → STOP_BIT`.
  - When the line falls, it waits 8 ticks (half a bit). If the line is still low, it's a real start bit; if it has gone high again, it was a glitch and the FSM returns to idle.
  - From there it counts 16 ticks per bit, so every sample lands in the middle of a data bit. On each sample it pulses `shift_enable`.
  - After 8 data bits it waits out the stop bit, then raises `data_ready`.
- **`shift_register`** shifts each sampled bit in at the MSB. UART sends the LSB first, so after 8 shifts the byte is in the right order.
- **`led_decoder`** latches the byte only when `data_ready` pulses, so the display never flickers mid-byte. It then decodes the two BCD nibbles (tens and ones) for common-anode 7-segment displays.

**Worked example:** the STM32 sends SpO₂ = 59 as one BCD byte, `0101 1001` (`0x59`). On the wire, LSB first, that is `start 1 0 0 1 1 0 1 0 stop`. The shift register rebuilds `0x59`, the high nibble `5` goes to the tens display, and `9` goes to the ones display.

**Debugging story.** The first version gave unreliable bytes because it sometimes missed the start bit. I checked the 57 600 baud signal on the oscilloscope first, which ruled out the hardware. Then I routed the FSM state onto the board's LEDs and 7-segment display so I could watch the logic run in real time. That showed the counters were resetting too early, and fixing it gave a reliable link. A second issue was a race on `data_ready`, fixed by generating it combinationally from the FSM state (see the comments in `uart_control.v`).

### Simulation

Testbenches are in `cpld/tb/`. They run in ModelSim/Questa, or with the free Icarus Verilog:

```bash
cd cpld
iverilog -o tb_ctrl tb/uart_control_tb.v rtl/uart_control.v && vvp -n tb_ctrl
iverilog -o tb_top  tb/top_level_tb.v rtl/*.v && vvp -n tb_top
```

- `uart_control_tb` sends `0xCA` and checks that `shift_enable` pulses 8 times, each in the middle of a data bit, followed by one `data_ready`.
- `top_level_tb` sends BCD `59` through the whole design. Expected result: `SEG_TENS = 7'h24` ('5') and `SEG_ONES = 7'h04` ('9').

`cpld/test/segment_test.v` is a bring-up design that lights each segment in turn, once per second, to check the pin assignments against the physical display.

---

## Repository layout

```
├── firmware/Core/Src/     STM32 application code (CubeIDE / HAL, C)
│   ├── main.c             peripheral setup, main processing loop, OLED output
│   ├── spo2.c             LED switching, ADC sample buffering, SpO2 maths
│   ├── heart_rate.c       FFT-based heart-rate estimation
│   └── seg7_test.c        packs SpO2 as two BCD digits for the display link
├── cpld/                  Verilog for the Intel MAX II CPLD (Quartus Prime)
│   ├── rtl/               top_level, clock_divider, uart_control,
│   │                      shift_register, led_decoder
│   ├── tb/                testbenches
│   └── test/              segment_test (display pin bring-up)
├── hardware/pcb/          KiCad 9 PCB layout and layout planning sheet
└── docs/images/           photos, scope captures, screenshots
```

> The firmware folder holds the application source files only. Headers (`spo2.h`, `heart_rate.h`, `seg7_test.h`), the SSD1306 driver and the CubeMX `.ioc` configuration are needed to build it. The PCB uses a footprint library supplied by the module, which isn't included here.

---

## Tools and skills

**Languages:** C (embedded), Verilog  
**Software:** STM32CubeIDE / HAL, ARM CMSIS-DSP, Intel Quartus Prime, KiCad 9  
**Hardware:** STM32 Nucleo-L476RG, Intel MAX II CPLD, SN65HVD1780 RS-485 transceivers, SSD1306 OLED, op-amp signal conditioning (MCP6292)  
**Verification:** ModelSim / Icarus Verilog testbenches  
**Concepts:** asynchronous serial and oversampling, FSM design, clock-domain synchronisation, FFT and windowing, PPG signal processing, differential signalling, PCB layout  
**Lab:** oscilloscope and multimeter debugging, soldering, hardware bring-up

---

## What I'd improve

- Make the testbenches **self-checking** (automatic pass/fail instead of reading waveforms), and test back-to-back bytes and baud-rate error.
- Build small STM32 test programs for the ADC and DMA early, and keep user code clearly separate from CubeMX-generated code so regenerating the project doesn't break it.
- Replace the linear SpO₂ calibration with one checked against a commercial oximeter.
- Keep wiring diagrams up to date during the build. Tracing CPLD-to-display connections cost time.

---

*Course materials, lab sheets and assessed reports are not included in this repository.*
