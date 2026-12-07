# Bomb Defuser — FPGA Digital Logic Puzzle

**CPE222 Digital Electronics and Logic Design**

**Group:** GP-15 (FIVE FARMERS)

## Project Overview

Bomb Defuser is a two-player cooperative digital logic puzzle game developed using Verilog HDL on the Digilent Nexys A7-100T FPGA development board.

The game features four electronic logic puzzles displayed on a 640 × 480 VGA monitor. Player 1 operates the hardware while Player 2 provides guidance using an instruction manual.

Players must complete all four modules before the countdown expires. Three incorrect attempts or running out of time results in a game over.

## Game Modules

### 1. Resistor Color-Code Wires

The screen displays a two-digit target number. Players must disconnect the two wires corresponding to the resistor color codes.

- 10 fixed-color wires (digits 0–9)
- Inputs through Pmod JA and JB
- Two target digits selected using an LFSR
- Correct wires can be disconnected in any order

### 2. Binary Conversion

Convert a decimal number (1–15) into its four-bit binary representation using the FPGA switches.

### 3. Logic Gates

Select the correct A, B, and C input values to produce the target output through two connected logic gates.

### 4. Color Memory

Complete three stages by selecting colors that have not blinked, avoiding previously displayed colors.

## Hardware

- Digilent Nexys A7-100T FPGA
- VGA monitor (640 × 480)
- FPGA buttons, switches, LEDs, and seven-segment display
- 10 removable colored wires
- Pmod JA and JB connectors
- 10 kΩ pull-up resistors
- Onboard ADXL362 accelerometer (planned motion detection)

## Technologies

- Verilog HDL
- Xilinx Vivado
- FPGA digital logic design
- VGA graphics
- SPI communication
- Git and GitHub

## System Architecture

The FPGA design includes:

- Main game controller (Finite State Machine)
- Clock and timing generator
- Four puzzle logic modules
- Input synchronization and debouncing
- VGA synchronization and rendering
- Seven-segment display controller
- Sound effects
- Physical wire detection (in development)
- Accelerometer-based shake detection (in development)

## Development Status

The original four-module game is the project baseline.

Current development focuses on integrating ten physical wires, detecting incorrect wire removal, and implementing motion-sensitive strike detection using the onboard accelerometer.

Hardware verification and integration testing are ongoing.

## Project Team

**GP-15 — FIVE FARMERS**

Five-member Computer Engineering project team at King Mongkut's University of Technology Thonburi (KMUTT).

## Documentation

Technical implementation details, testing evidence, circuit diagrams, and the final project report will be maintained in the repository as development progresses.

## Acknowledgments

Developed as part of CPE222 Digital Electronics and Logic Design.

Reference materials include the Digilent Nexys A7 Reference Manual, Digilent Master XDC constraints, and course project requirements.
