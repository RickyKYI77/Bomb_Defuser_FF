# Bomb Defuser

**A two-player FPGA puzzle game built with Verilog HDL**

**CPE222 — Digital Electronics and Logic Design**  
**GP-15 · FIVE FARMERS**  
King Mongkut's University of Technology Thonburi (KMUTT)

Bomb Defuser is a cooperative digital-logic game running on the **Digilent Nexys A7-100T FPGA**. One player operates the hardware while a second player uses an instruction manual to guide them through four puzzles. The game generates its own logic, timing, and **640 × 480 VGA** interface in Verilog—without a separate computer executing the gameplay.

**Goal:** Complete all four modules before the **3-minute timer** expires. Three strikes or an expired timer trigger **BOOM**; clearing all four modules triggers **DEFUSED**.

> [!IMPORTANT]
> **Implementation status:** The original source archive contains four game modules, including a **five-wire switch-based** puzzle. The **10 physical wires (Pmod JA/JB)** and **ADXL362 shake detection** are enhancements under implementation/testing. The hardware diagrams below describe the intended physical-wire design; do not assume the upgrades have passed full board testing until results are recorded.

## Project at a glance

| Item | Specification |
| --- | --- |
| **Development board** | Digilent Nexys A7-100T (`xc7a100tcsg324-1`) |
| **Language / tools** | Verilog HDL · AMD/Xilinx Vivado · Git / GitHub |
| **Display** | VGA, **640 × 480**, approximately 60 Hz |
| **Players** | Two: board operator and instruction-giver |
| **Gameplay** | Resistor wires → Binary → Logic gates → Colour memory |
| **Game limit** | 3 minutes; 3 strikes maximum |
| **External wire interface** | 10 fixed-color wires across Pmod JA and JB *(upgrade)* |
| **Motion input** | Onboard ADXL362 accelerometer over SPI *(upgrade)* |

## Contents

- [Gameplay flow](#gameplay-flow)
- [The four puzzle modules](#the-four-puzzle-modules)
- [System architecture](#system-architecture)
- [Hardware and controls](#hardware-and-controls)
- [Physical wire detection and schematics](#physical-wire-detection-and-schematics)
- [Accelerometer upgrade](#accelerometer-upgrade)
- [Repository structure](#repository-structure)
- [Getting started with Vivado](#getting-started-with-vivado)
- [Simulation and hardware verification](#simulation-and-hardware-verification)
- [Team members and responsibilities](#team-members-and-responsibilities)
- [Contributing](#contributing)
- [References](#references)

## Gameplay flow

Each puzzle is shown **one level at a time**. The main game controller is a finite-state machine (FSM) that handles progress, strikes, the shared countdown, and end screens.

```mermaid
flowchart TD
    Idle[IDLE / START] --> W[01 - RESISTOR WIRES]
    W -->|Solved| B[02 - BINARY CONVERSION]
    B -->|Solved| L[03 - LOGIC GATES]
    L -->|Solved| C[04 - COLOUR MEMORY]
    C -->|Solved| Win[DEFUSED]
    W -->|3 strikes or time up| Lose[BOOM]
    B -->|3 strikes or time up| Lose
    L -->|3 strikes or time up| Lose
    C -->|3 strikes or time up| Lose
    Win -->|Restart| Idle
    Lose -->|Restart| Idle
```

- **Success:** All four modules are solved before `00:00`.
- **Failure:** Three strikes accumulate or the countdown reaches `00:00`.
- **Feedback:** VGA puzzle status, countdown, three strike boxes, onboard LEDs, and seven-segment display.
- **Replayability:** A 24-bit linear feedback shift register (LFSR) supplies puzzle parameters. Physical wire colors **never change their pin assignments**.

## The four puzzle modules

| Level | Puzzle | Objective | Player input |
| :---: | --- | --- | --- |
| **01** | **Resistor wires** | Decode a two-digit number and remove the two corresponding colored wires, in any order *(physical upgrade)*. | 10 Pmod JA/JB wire inputs; original uses `SW0–SW4` |
| **02** | **Binary conversion** | Convert a decimal value from 1 to 15 into four-bit binary. | `SW11–SW8`, submit with `BTNC` |
| **03** | **Logic gates** | Select A, B, C so two connected gates produce the target output. | `SW7–SW5`, submit with `BTNC` |
| **04** | **Colour memory** | In three stages, press colors that **have not blinked**; avoid previously blinked colors. | `BTNU`, `BTNL`, `BTNR`, `BTND` |

### 01 — Resistor wires

The physical-wire upgrade displays **two different digits** from `0`–`9`. Each digit corresponds to its standard resistor color code. For example, **27** means **red** (`2`) and **violet** (`7`). The player can remove them **in either order**.

- The two target digits are chosen using the LFSR when the game is armed.
- Removing a correct wire marks the corresponding digit **green** on the VGA screen.
- Removing an incorrect wire adds **one strike**, counted only once for that wire.
- The level is complete when **both correct wires** have been removed.
- All 10 wires must be reconnected before a new game can start.

The original switch-based version remains the baseline until the physical sensor and updated puzzle checker have been fully integrated.

### 02 — Binary conversion

The VGA shows a decimal number from **1 to 15**. The operator sets its four-bit binary representation using `SW11–SW8`, then presses `BTNC` to submit.

**Example:** Decimal `13` → Binary `1101`.

### 03 — Logic gates

The VGA displays **two connected logic gates** and a target result. The operator chooses three Boolean inputs (`A`, `B`, `C`) using `SW7–SW5` and presses `BTNC`. The FPGA evaluates the logic and checks the final output against the target.

### 04 — Colour memory

This is a **reverse memory** puzzle—not a standard repeat-the-sequence game. Across three stages, the player must select the colors that **have not blinked**, without pressing colors already shown. The directional buttons provide the color choices.

## System architecture

```mermaid
flowchart TD
    Switches[Buttons and switches] --> Input[Input synchronization / debounce]
    Wires[10 physical wire inputs - upgrade] --> Input
    Input --> Puzzles[Four puzzle modules]
    Clock[100 MHz oscillator] --> Timing[Clock enables / countdown]
    Random[24-bit LFSR] --> Control[Main game FSM]
    Timing --> Control
    Puzzles -->|solved / strike pulses| Control
    Control --> Puzzles
    Control --> Render[VGA renderer / sync]
    Puzzles --> Render
    Render --> Monitor[640 x 480 VGA monitor]
    Control --> Output[LEDs / seven-segment / sound]
    Motion[ADXL362 SPI and shake detector - upgrade] -.-> Control
```

| Verilog module | Role |
| --- | --- |
| `bomb_top.v` | Top-level connection of modules and FPGA I/O |
| `bomb_ctrl.v` | Main FSM, level progression, strikes, and end states |
| `tick_gen.v`, `countdown.v` | Timing enables and game timer |
| `lfsr24.v` | Pseudo-random puzzle parameters |
| `mod_wires.v`, `mod_binary.v`, `mod_logic.v`, `mod_colours.v` | Four puzzle implementations |
| `sync_switches.v`, `debounce.v` | Conditioning of physical controls |
| `vga_sync.v`, `renderer.v` | VGA timing and pixel rendering |
| `font_rom.v`, `gate_rom.v` | Text and gate graphic data |
| `sevenseg.v`, `beeper.v` | Onboard displays and sound effects |

**Upgrade modules in development:** `wire_sense` (10-wire synchronization, debounce, removal events), modified `mod_wires` (two-digit detection), `accel_spi` (ADXL362 SPI access), and `shake_detect` (threshold and cooldown).

## Hardware and controls

### Required hardware

| Component | Purpose |
| --- | --- |
| Nexys A7-100T | Artix-7 FPGA, clock, controls, LEDs, display, and sensors |
| VGA monitor and VGA cable | 640 × 480 gameplay interface |
| USB cable | Board power and JTAG programming |
| Ten removable colored wires and secure connections *(upgrade)* | Physical wire puzzle |
| Pmod JA and JB connections *(upgrade)* | Ten GPIO wire-detection inputs |
| Onboard ADXL362 *(upgrade)* | Motion-sensitive strike detection |

### Board controls

| Resource | Use |
| --- | --- |
| `CPU_RESETN` | Reset |
| `BTNC` | Start, submit, or restart (according to game state) |
| `SW0–SW4` | Original virtual wire inputs; replaced by Pmod inputs in the upgrade |
| `SW11–SW8` | Four-bit binary input |
| `SW7–SW5` | Logic inputs A, B, C |
| `BTNU / BTNL / BTNR / BTND` | Colour memory choices |
| `SW15` | Sound enable |
| VGA / LEDs / seven-segment | Game visuals, strikes, timer, and progress |

## Physical wire detection and schematics

The upgraded first level uses **10 removable wires with permanently assigned colors and pins**. Eight input signals come from **Pmod JA**, and two from **Pmod JB**. All ten removable wires connect their individual FPGA input to a **shared ground rail**.

The design uses the **internal weak pull-ups of the FPGA input pins**, configured in Vivado, **not external 10 kΩ pull-up resistors**.

| Physical wire state | Electrical behavior | FPGA reads |
| --- | --- | :---: |
| **Connected** | Input held at ground | `0` (LOW) |
| **Removed** | Internal pull-up holds input HIGH | `1` (HIGH) |

### Full wire-puzzle schematic

![Ten-wire circuit overview](hardware/schematics/wire_puzzle_overview.png)

*Figure 1. Ten fixed-color wires connected to Pmod JA/JB input signals and a common GND rail.*

### Connected wire — logic 0

![Connected wire reads logic 0](hardware/schematics/wire_input_connected.png)

*Figure 2. A connected wire holds its assigned FPGA input LOW.*

### Removed wire — logic 1

![Removed wire reads logic 1](hardware/schematics/wire_input_removed.png)

*Figure 3. When the wire is removed, the enabled FPGA internal pull-up brings the input HIGH.*

### Fixed color-to-pin mapping

| Digit | Color | Pmod signal | Proposed top-level input |
| :---: | --- | --- | --- |
| 0 | Black | JA1 | `wire_in[0]` |
| 1 | Brown | JA2 | `wire_in[1]` |
| 2 | Red | JA3 | `wire_in[2]` |
| 3 | Orange | JA4 | `wire_in[3]` |
| 4 | Yellow | JA7 | `wire_in[4]` |
| 5 | Green | JA8 | `wire_in[5]` |
| 6 | Blue | JA9 | `wire_in[6]` |
| 7 | Violet | JA10 | `wire_in[7]` |
| 8 | Grey | JB1 | `wire_in[8]` |
| 9 | White | JB2 | `wire_in[9]` |

> [!IMPORTANT]
> `wire_in` is the **proposed upgraded top-level port**, not a port in the original switch-only design. Configure every JA/JB input as **`LVCMOS33`**, enable the **`PULLUP`** property in the XDC, and confirm all package-pin assignments against Digilent's Nexys A7-100T Master XDC. Never drive the grounded wire inputs as FPGA outputs.

For example, the upgraded XDC will need an internal pull-up constraint on each bit:

```tcl
set_property PULLUP true [get_ports {wire_in[0]}]
set_property PULLUP true [get_ports {wire_in[1]}]
# Repeat for wire_in[2] through wire_in[9].
```

Each signal must be synchronized and debounced before edge detection, because a loose connector can otherwise create false removal events. The game must confirm **all wires connected** before arming.

For more wiring details, see [hardware/pin_mapping.md](hardware/pin_mapping.md).

## Accelerometer upgrade

The Nexys A7 includes an onboard **ADXL362** accelerometer, accessed using **SPI**. The planned enhancement counts a sufficiently strong shake as **one strike** in Levels **2–4**, with a tuned threshold and cooldown to avoid multiple penalties for one shake.

Shake detection is disabled during Level 1 because removing physical wires can naturally move the board. The sensor interface should first be tested independently (for example, by reading its device ID) before integrating strike events into the FSM.

## Repository structure

The source archive uses the following directories. Documentation and hardware folders are added as the project develops.

```text
Bomb_Defuser_FF/
├── sources/                   # Synthesizable Verilog modules
│   ├── bomb_top.v
│   ├── bomb_ctrl.v
│   ├── mod_wires.v
│   ├── mod_binary.v
│   ├── mod_logic.v
│   ├── mod_colours.v
│   └── ...
├── simulation/                # Verilog testbenches
├── constraints/               # Nexys A7 .xdc pin/timing constraints
├── utilities/                 # ROM generation helper scripts
├── hardware/
│   ├── schematics/
│   │   ├── wire_puzzle_overview.png
│   │   ├── wire_input_connected.png
│   │   └── wire_input_removed.png
│   └── pin_mapping.md
├── docs/                      # Project report and test evidence (as added)
├── .gitignore
└── README.md
```

Keep project source code, constraints, testbenches, and reproducible scripts in Git. Exclude generated Vivado caches, temporary logs, simulation databases, and run products using `.gitignore`.

## Getting started with Vivado

### Requirements

- AMD/Xilinx **Vivado** with Artix-7 device support
- Vivado Simulator (or a compatible Verilog simulator)
- Git
- Python 3 if regenerating ROM data using `utilities/gen_roms.py`
- Nexys A7-100T, USB cable, VGA cable, and compatible VGA monitor for hardware tests

### 1. Clone the repository

```bash
git clone https://github.com/RickyKYI77/Bomb_Defuser_FF.git
cd Bomb_Defuser_FF
```

### 2. Create the FPGA project

1. Open Vivado and create a new **RTL Project**.
2. Set the part to **`xc7a100tcsg324-1`** (Nexys A7-100T).
3. Add the Verilog files in `sources/` as **Design Sources**.
4. Set **`bomb_top`** as the top module.
5. Add `constraints/bomb_defuser.xdc` as **Constraints**.
6. Add testbenches from `simulation/` as **Simulation Sources**.
7. Run behavioral simulation, then synthesis and implementation; inspect errors, warnings, and timing reports.
8. Generate a bitstream, connect the FPGA via USB/JTAG, and program it using **Hardware Manager**.
9. Connect the VGA monitor and test the gameplay on the actual board.

> [!NOTE]
> The supplied baseline is a **source archive**, not a ready-made portable Vivado `.xpr` project or verified `.bit` file. Import and verify the design on your machine. When testing the physical-wire upgrade, update the top-level ports and XDC mappings **before** programming the FPGA.

## Simulation and hardware verification

| Test area | Minimum verification |
| --- | --- |
| Game FSM | Correct level order, start/restart behavior, 3-strike loss, and timer expiration |
| VGA | Correct 640 × 480 timing and readable graphics on the target monitor |
| Binary and logic | Correct and incorrect values accepted exactly as expected |
| Colour memory | Three-stage rule; previously blinked colors rejected |
| Wire sensing *(upgrade)* | All 10 inputs read LOW when connected and HIGH when removed; no repeated events from bounce |
| Wire puzzle *(upgrade)* | Distinct targets, either removal order, green feedback, and one strike per wrong wire |
| ADXL362 *(upgrade)* | SPI communication, actual acceleration samples, threshold tuning, cooldown, and Level 1 disable |
| System integration | LEDs, seven-segment, sound, all puzzle transitions, and timing closure |

Keep simulation waveforms, board photographs, observed test results, Vivado version, known issues, and final demonstration evidence in `docs/`. Do not mark a test as passed until it has been performed.

## Team members and responsibilities

**GP-15 — FIVE FARMERS**  
Computer Engineering · KMUTT · CPE222

| Member | Student ID | Assigned responsibilities |
| --- | --- | --- |
| **Htoo Myat Naing** | `68070503403` | VGA synchronization, graphics renderer, font ROM, display testing |
| **Myat Noe Paing** | `68070503406` | Main game FSM, countdown timer, seven-segment display, controller testing |
| **Thaw Lin Htut** | `68070503408` | Wire and binary puzzles, input debouncing, synchronization, puzzle testing |
| **Aye Theingi Myo** | `68070503463` | Logic and colour puzzles, random number generator, puzzle testing |
| **Kyi Phyu Thaw** | `68070503464` | Top-level integration, clock enables, pin constraints, GitHub, README, report, and demo video |

*Responsibilities are based on the team's submitted project proposal.*

## Contributing

Contributions are made through **feature branches and GitHub Pull Requests**. Keep `main` as the latest integrated, tested version. Avoid committing generated Vivado output or overwriting other members' work.

```bash
# Begin a feature from the latest main
git switch main
git pull --ff-only origin main
git switch -c feature/my-task

# After editing and verifying the feature
git add path/to/changed-file.v
git commit -m "feat: describe the change"
git push -u origin feature/my-task
```

Open a Pull Request targeting `main`, describe the changes and tests, request a teammate's review, and merge only after relevant checks pass. Use prefixes such as `feature/`, `fix/`, `docs/`, or `test/` for branches and `feat:`, `fix:`, `docs:`, `test:` for commits.

## References

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)
- [Digilent Nexys A7-100T Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc)
- [AMD Vivado Documentation](https://docs.amd.com/)
- VESA **640 × 480** VGA timing specification
- *Keep Talking and Nobody Explodes* — inspiration for the two-player cooperative concept
- CPE222 Project Proposal and GP-15 Future Implementation document — design requirements and work allocation

This project is developed for academic use. Any third-party code, designs, or assets incorporated into the project should be credited in the repository and final report.
