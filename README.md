# 8051 Pulse Width & Frequency Meter

A real-time **frequency, duty-cycle and multi-signal comparison system** built on an **8051 microcontroller** and programmed in **8051 Assembly**. Test signals come from Arduino PWM outputs, and the results are shown on a 16×2 LCD.

The project has two tasks, which are combined into one final program with a mode-selection switch:

- **Task 1:** measures the **frequency and duty cycle** of one signal and shows whether it is above or below a threshold.
- **Task 2:** measures **three signals**, finds the **two highest frequencies**, calculates their **difference** and drives a square-wave output.

🎥 **Video demonstration:** [Watch on Google Drive](https://drive.google.com/file/d/1mZSqIWr-LLhTMWXEBcUKlqnQwl7hf8vT/view?usp=sharing)
📄 **Full report:** [B1_G4.docx](B1_G4.docx) (Word document; click **Download** / **View raw** to open)

---

## Circuit diagrams (Proteus)

| Combined system with switches, LEDs and oscilloscope | 8051 driven by Arduino Uno PWM signals |
|:---:|:---:|
| ![Proteus schematic: combined system](img%201.png) | ![Proteus schematic: Arduino input](img%202.png) |

These schematics are from the simulation stage. The pin assignments used in the final hardware code are listed under [Pin connections](#pin-connections-final-version-task-3).

---

## Features

### Task 1: Frequency and duty-cycle meter
- Detects the rising edge of the input signal, then times one full period with **Timer 1**. Timer overflows are counted, so long periods are measured correctly.
- Saves the **high time (T_ON)** at the falling edge and the **total period (T_TOTAL)** at the next rising edge.
- Calculates the **frequency** and the **duty cycle** (formulas below).
- **Range check:** shows **HIGHER** if the frequency is above **250 Hz** (period below 4000 µs), otherwise **LOWER**. A digital output pin follows the same result.

### Task 2: Difference of the two highest frequencies
- Measures the frequency of **three input signals** one after another.
- Sorts the three values from highest to lowest.
- Calculates the **difference between the two highest** frequencies with 16-bit subtraction.
- A **Timer 0 interrupt** toggles the output pin in the background, giving a **square-wave output**. The output stops when the two highest frequencies are equal.
- The LCD shows all three frequencies on line 1 and the two highest on line 2.

### Task 3: Combined system (final version)
- A **toggle switch** selects Task 1 or Task 2 at any time, with no reset needed.
- **LED 1** lights while Task 1 runs and **LED 2** lights while Task 2 runs.
- The LCD's RW pin is wired to ground, which frees a pin for the LEDs.
- Measured frequencies are kept in internal RAM (`30H–35H`) for sorting and display.

---

## How it works

```
Frequency   F  = 1,000,000 / T_TOTAL          [Hz]
Duty cycle  DC = (T_ON × 100) / T_TOTAL       [%]
```

With a **12 MHz crystal**, each Timer 1 count is **1 µs**, so the timer value is the period in microseconds. Division is done by **repeated subtraction** of the multi-byte period from the constant 1,000,000 (`0F4240H`).

```
Input signal ──► rising-edge sync ──► Timer 1 runs ──► falling edge: save T_ON
                                                   └──► next rising edge: T_TOTAL
     ├─► Task 1: F, DC ──► LCD "FREQ HZ,DUTY %" + HIGHER/LOWER ──► repeat
     └─► Task 2: F1, F2, F3 ──► sort ──► Δf = F(1st) − F(2nd)
                                       ├─► Δf ≠ 0: Timer 0 ISR toggles P1.0
                                       └─► LCD shows the frequencies ──► repeat
```

---

## Hardware

| Component | Qty | Purpose |
|---|:---:|---|
| 8051 microcontroller development board (with 16×2 LCD) | 1 | Measurement, processing and display |
| Arduino Uno | 2 | Generates the PWM test signals |
| Toggle switch | 1 | Task 1 / Task 2 selection |
| LEDs | 2 | Task status indicators |
| Jumper wires | 10+ | Connections |

Estimated cost: **≈ 7,600 BDT**.

### Pin connections (final version, Task 3)

| 8051 pin | Connected to |
|---|---|
| P3.0 – P3.7 | LCD data lines D0–D7 |
| P2.0 | LCD RS |
| P2.2 | LCD EN |
| GND | LCD RW (write only) |
| P2.3 | Signal input 1 (Arduino pin 9) |
| P2.4 | Signal input 2 (Arduino pin 10) |
| P2.5 | Signal input 3 (Arduino pin 11) |
| P2.6 | Mode switch: HIGH = Task 1, LOW = Task 2 |
| P2.1 | LED 1 (Task 1 active) |
| P2.7 | LED 2 (Task 2 active) |
| P1.0 | Task 2 square-wave output (oscilloscope) |

In the stand-alone Task 1 program, RW is on **P2.1** and the HIGHER/LOWER output is on **P1.5**. The Arduino and the 8051 board must share a **common ground**.

### LCD output

| Mode | Line 1 | Line 2 |
|---|---|---|
| Task 1 | `1000HZ,45%` | `HIGHER` / `LOWER` |
| Task 2 | `F1,F2,F3` (highest first) | `F1,F2` (two highest) |

---

## Code files

| File | Description |
|---|---|
| `TASK-1.txt` | Task 1 on its own: frequency, duty cycle, HIGHER/LOWER, range output on P1.5 |
| `TASK-2.txt` | Task 2 on its own: three-signal comparison, difference and square-wave output |
| `TASK-3.txt` | **Final version:** Task 1 and Task 2 selected by the switch, with status LEDs |
| `B1_G4.docx` | Full report: objectives, circuit diagrams, Proteus simulations, working principle, flowcharts and code |
| `img 1.png`, `img 2.png` | Proteus circuit schematics |

## How to run

1. **Assemble** the code. Save the `TASK-x.txt` file as `.asm`, then build it with **Keil µVision** (A51) or another 8051 assembler to produce a `.hex` file.
2. **Flash** the `.hex` file to the 8051 board, or load it into the AT89C51 in **Proteus** for simulation.
3. **Connect the signals:** Arduino PWM pins 9, 10 and 11 to P2.3, P2.4 and P2.5, with a common GND.
4. **Power on.** For the combined version, use the switch on P2.6 to change between Task 1 and Task 2.

---

## Limitations and future work

- In Task 2, Timer 0 currently uses a **fixed reload value** (`FF00H`), so the output is a fixed-rate square wave (about 1.95 kHz at 12 MHz). It is switched on whenever the difference is non-zero. The next step is to calculate the reload from the difference: `reload = 65536 − 500000 / Δf`.
- Task 2, and Task 1 inside the combined program, show **three digits** per frequency, so values above 999 Hz do not display correctly. The stand-alone Task 1 shows up to 9999 Hz.
- In the combined program, the duty cycle uses a **fast approximation** that divides only the high bytes of T_ON and T_TOTAL.
- Possible upgrades: show Δf on the LCD, use an input-capture or interrupt-based measurement for higher accuracy, and store measurements in EEPROM.

## Problems faced

- **Blank LCD on hardware:** the LCD powered on but showed no characters. Checking the control signals, timing delays and wiring fixed it.
- **Simulation vs hardware:** some connections that worked in Proteus had to be re-mapped on the physical board.
- **Duty cycle above 100 %:** this came from errors in multi-byte arithmetic, and was fixed by debugging the register usage.

---

*EEE 4706 – Microcontroller Based Design, Department of Electrical and Electronic Engineering, Islamic University of Technology (IUT)*
