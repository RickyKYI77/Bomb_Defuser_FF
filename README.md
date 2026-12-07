# Bomb Defuser

**A two-player FPGA puzzle game built with Verilog HDL**

**CPE222 — Digital Electronics and Logic Design**  
**GP-15 · FIVE FARMERS**  
King Mongkut's University of Technology Thonburi (KMUTT)

Bomb Defuser is a cooperative digital-logic game running on the **Digilent Nexys A7-100T FPGA**. One player operates the hardware while a second player uses an instruction manual to guide them through four puzzles. The game generates its own logic, timing, and **640 × 480 VGA** interface in Verilog—without a separate computer executing the gameplay.

**Goal:** Complete all four modules before the **3-minute timer** expires. Three strikes or an expired timer trigger **BOOM**; clearing all four modules triggers **DEFUSED**.

> [!IMPORTANT]
> **Implementation status:** The current version includes four
> puzzle modules, 10 physical breadboard wires connected through
> Pmod JA/JB, external vibration sensing through Pmod JC1,
> VGA graphics, and sound effects.
>
> Initial hardware operation has been confirmed. Full gameplay,
> shake detection, sound, and display verification are subject
> to final hardware testing.

## Project at a glance

| Item | Specification |
| --- | --- |
| Development board | Digilent Nexys A7-100T |
| FPGA part | xc7a100tcsg324-1 |
| Language / tools | Verilog HDL, Vivado, Git / GitHub |
| Display | VGA, 640 × 480, approximately 60 Hz |
| Players | Two: board operator and instruction-giver |
| Gameplay | Resistor wires → Binary → Logic gates → Colour memory |
| Game limit | 3 minutes; 3 strikes maximum |
| External wire interface | 10 removable coloured wires through Pmod JA/JB |
| Motion input | External vibration sensor through Pmod JC1 |
| Shake detection | Enabled during Levels 2–4 |
| Sound | Countdown, strike, victory and failure effects |

## Contents

- [Gameplay flow (FSM)](#gameplay-flow-fsm)
- [The four puzzle modules](#the-four-puzzle-modules)
- [System architecture](#system-architecture)
- [Hardware and controls](#hardware-and-controls)
- [Physical wire detection and schematics](#physical-wire-detection-and-schematics)
- [Shake detection](#shake-detection)
- [Repository structure](#repository-structure)
- [Getting started with Vivado](#getting-started-with-vivado)
- [Simulation and hardware verification](#simulation-and-hardware-verification)
- [Team members and responsibilities](#team-members-and-responsibilities)
- [Contributing](#contributing)
- [References](#references)

## Gameplay Flow (FSM)

The main game controller is implemented as a finite-state machine
(FSM) consisting of seven states. The four puzzles are unlocked
sequentially, with only one level active at a time.

The FSM manages puzzle progression, the shared three-minute
countdown, strike counting, shake detection, and the final
victory or failure screens.

The game starts when all 10 physical wires are connected,
SW0–SW14 are down, and the centre button (BTNC) is pressed.

```mermaid
flowchart TD
    Idle[IDLE / START]
    W[01 - RESISTOR WIRES]
    B[02 - BINARY CONVERSION]
    L[03 - LOGIC GATES]
    C[04 - COLOUR MEMORY]
    Win[DEFUSED]
    Lose[BOOM]

    Idle -->|BTNC + all wires connected + switches down| W

    W -->|Two correct wires removed| B
    B -->|Correct binary answer| L
    L -->|Correct logic inputs| C
    C -->|All memory stages completed| Win

    W -->|Strike below 3| W
    B -->|Strike below 3| B
    L -->|Strike below 3| L
    C -->|Strike below 3| C

    W -->|3 strikes or time up| Lose
    B -->|3 strikes or time up| Lose
    L -->|3 strikes or time up| Lose
    C -->|3 strikes or time up| Lose

    Win -->|BTNC - Restart| Idle
    Lose -->|BTNC - Restart| Idle
```

### State Transition Rules

- **IDLE:** Waits until all starting conditions are satisfied.
- **WIRES:** The player must physically remove two correct
  coloured wires based on the displayed resistor colour codes.
- **BINARY:** The player converts the displayed decimal number
  into a 4-bit binary value.
- **LOGIC:** The player selects the correct logic gate inputs
  to match the target output.
- **COLOURS:** The player completes all three stages of the
  colour memory puzzle.
- **DEFUSED:** All four puzzles have been successfully completed.
- **BOOM:** The player has received three strikes or the
  countdown has reached zero.

### Global Game Rules

- All four levels share a single three-minute countdown.
- An incorrect action adds one strike.
- A non-fatal strike keeps the game in the current state.
- Shake detection is enabled only during Levels 2–4.
- A detected shake adds one strike.
- Three strikes or an expired countdown results in BOOM.
- Pressing BTNC after DEFUSED or BOOM returns the game to IDLE.
- Pressing CPU_RESETN resets the game to IDLE from any state.
- If no transition condition is satisfied, the FSM remains
  in its current state.

## The four puzzle modules

| Level | Puzzle | Objective | Player input |
| :---: | --- | --- | --- |
| 01 | Resistor wires | Remove two coloured wires matching the displayed digits. | 10 physical wires through Pmod JA/JB |
| 02 | Binary conversion | Convert a decimal value from 1 to 15 into four-bit binary. | SW11–SW8, submit with BTNC |
| 03 | Logic gates | Select A, B, C so two connected gates produce the target output. | SW7–SW5, submit with BTNC |
| 04 | Colour memory | Complete three stages by selecting colours that have not blinked. | BTNU, BTNL, BTNR, BTND |

### 01 — Resistor wires

The first level uses 10 physical coloured jumper wires
connected to a breadboard through Pmod JA and JB.

The VGA screen displays two different digits from 0 to 9.
Each digit corresponds to its standard resistor colour code.

For example, 27 means red (2) and violet (7).

- The two target digits are generated using the LFSR.
- The player removes both correct wires in either order.
- Removing an incorrect wire adds a strike.
- A removed wire remains marked as removed.
- The level is completed when both correct wires are removed.
- All 10 wires must be reconnected before starting a new game.

### 02 — Binary conversion

The VGA shows a decimal number from **1 to 15**. The operator sets its four-bit binary representation using `SW11–SW8`, then presses `BTNC` to submit.

**Example:** Decimal `13` → Binary `1101`.

### 03 — Logic gates

The VGA displays **two connected logic gates** and a target result. The operator chooses three Boolean inputs (`A`, `B`, `C`) using `SW7–SW5` and presses `BTNC`. The FPGA evaluates the logic and checks the final output against the target.

### 04 — Colour memory

This is a **reverse memory** puzzle—not a standard repeat-the-sequence game. Across three stages, the player must select the colors that **have not blinked**, without pressing colors already shown. The directional buttons provide the color choices.

## System Architecture

```mermaid
flowchart TD
    Switches["Buttons and switches"] --> Input["Input synchronization and debounce"]
    Wires["10 physical breadboard wires - JA/JB"] --> WireSense["Wire sensing and debounce"]

    Input --> Puzzles["Four puzzle modules"]
    WireSense --> Puzzles
    WireSense -->|All wires connected| Control
    Input -->|Start / restart| Control

    Clock["100 MHz oscillator"] --> Timing["Clock enable generator"]
    Timing --> Control["Main game FSM - Timer and strikes"]
    Timing --> Puzzles

    Random["24-bit LFSR"] --> Control

    Puzzles -->|Solved / strike pulses| Control
    Control -->|Module selection| Puzzles

    Motion["External vibration sensor - JC1"] --> Shake["Shake detection"]
    Control -->|Enable during Levels 2-4| Shake
    Shake -->|Shake strike pulse| Control

    Control --> Render["VGA renderer and synchronization"]
    Puzzles -->|Puzzle display data| Render
    Timing --> Render

    Render --> Monitor["640 x 480 VGA monitor"]

    Control --> Output["LEDs and seven-segment display"]
    Control --> Beeper["Sound effect generator"]
    Beeper --> Audio["Audio output"]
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

**Additional implemented modules:**

- `wire_sense.v` — Synchronizes and debounces the 10 physical wire inputs and detects wire removal events.
- `mod_wires.v` — Handles two-digit target generation, correct wire removal and strike detection.
- `shake_sensor.v` — Processes external vibration sensor signals through Pmod JC1, with cooldown and false-trigger protection.
- `beeper.v` — Generates countdown, strike, victory and failure sound effects.

## Hardware and controls

### Required hardware

| Component | Purpose |
| --- | --- |
| Nexys A7-100T | FPGA development board |
| VGA monitor and compatible cable | 640 × 480 gameplay display |
| USB cable | Board power and JTAG programming |
| Breadboard | Physical wire puzzle |
| 10 coloured jumper wires | Removable puzzle wires |
| Ground jumper wire | Common ground connection |
| External vibration sensor | Motion-sensitive strike detection |
| Printed instruction manual | Instructions for Player 2 |
| Compatible audio device | Sound effects |

### Board controls

| Resource | Use |
| --- | --- |
| `CPU_RESETN` | Reset |
| `BTNC` | Start, submit or restart |
| `SW0–SW4` | No longer used for the wire puzzle |
| `SW11–SW8` | Four-bit binary input |
| `SW7–SW5` | Logic inputs A, B, C |
| `BTNU / BTNL / BTNR / BTND` | Colour memory choices |
| `SW15` | Sound enable |
| `Pmod JA/JB` | 10 physical wire inputs |
| `Pmod JC1` | External vibration sensor input |
| `VGA` | Gameplay display |
| `LEDs` | Progress, strikes and sensor status |
| `Seven-segment display` | Countdown and strike count |
| `AUD_PWM / AUD_SD` | Sound output |

## Physical wire detection and schematics

The first level uses **10 removable coloured jumper wires
with permanently assigned colours and FPGA input pins**.
Eight input signals are connected through **Pmod JA**,
and two through **Pmod JB**.

All ten wires connect their individual FPGA inputs to a
**shared ground rail on the breadboard**.

The design uses the **internal weak pull-up resistors
of the FPGA**, configured through the Vivado XDC constraints.
No external 10 kΩ pull-up resistors are required.

| Physical wire state | Electrical behaviour | FPGA reads |
| --- | --- | :---: |
| **Connected** | Input connected to the common ground rail | `0` (LOW) |
| **Removed** | Internal pull-up holds the input HIGH | `1` (HIGH) |

### Wire detection operation

- All 10 wires must be connected before starting the game.
- Each input signal is synchronized and debounced.
- Removing a wire changes its input from LOW to HIGH.
- Removing a correct wire contributes to puzzle completion.
- Removing an incorrect wire adds one strike.
- Removing both correct wires unlocks Level 2.
- All wires must be reconnected before starting a new game.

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

| Digit | Color | Pmod signal | Top-level input |
| :---: | --- | --- | --- |
| 0 | Black | JA1 | `WIRE[0]` |
| 1 | Brown | JA2 | `WIRE[1]` |
| 2 | Red | JA3 | `WIRE[2]` |
| 3 | Orange | JA4 | `WIRE[3]` |
| 4 | Yellow | JA7 | `WIRE[4]` |
| 5 | Green | JA8 | `WIRE[5]` |
| 6 | Blue | JA9 | `WIRE[6]` |
| 7 | Violet | JA10 | `WIRE[7]` |
| 8 | Grey | JB1 | `WIRE[8]` |
| 9 | White | JB2 | `WIRE[9]` |

> [!IMPORTANT]
> `WIRE[9:0]` is the top-level input for the 10 physical wires.
> All wire inputs use LVCMOS33 and internal pull-up resistors.
> Never connect the grounded wire inputs to a power pin or
> configure them as FPGA outputs.

The internal pull-ups are configured in `bomb_defuser.xdc`.

```tcl
set_property PULLTYPE PULLUP [get_ports {WIRE[0]}]
set_property PULLTYPE PULLUP [get_ports {WIRE[1]}]
# Repeat for WIRE[2] through WIRE[9].
```

Each input is synchronized and debounced by `wire_sense.v`
before being processed by the wire puzzle module.

All 10 wires must be connected before the game can start.

For more wiring details, see
[hardware/pin_mapping.md](hardware/pin_mapping.md).

## Shake Detection

The game uses an external digital vibration sensor connected
to Pmod JC1 on the Nexys A7.

The `shake_sensor.v` module processes the sensor signal and
generates a strike pulse when a vibration event is detected.

### Sensor connections

| Sensor pin | Nexys A7 connection |
| --- | --- |
| Digital output (DO) | JC1 |
| GND | JC5 |
| VCC | JC6 (3.3 V) |

### Activation by game state

| Game state | Shake detection |
| --- | --- |
| IDLE | Disabled |
| Level 1 - Wires | Disabled |
| Level 2 - Binary | Enabled |
| Level 3 - Logic | Enabled |
| Level 4 - Colours | Enabled |
| DEFUSED | Disabled |
| BOOM | Disabled |

Shake detection is disabled during Level 1 to prevent
accidental strikes while removing physical wires.

A cooldown prevents a single shake from generating
multiple strikes. A short protection period after normal
button and switch operations reduces false detections.

When a shake is detected:

- One strike is added.
- The VGA screen flashes red.
- A SHAKE STRIKE warning is displayed.
- The strike indicators are updated.
- Three total strikes result in BOOM.

LED3 displays the live sensor level during gameplay and
can be used when adjusting sensor sensitivity.

Sensor polarity and sensitivity can be configured using
the `ACTIVE_HIGH` and `EDGES_NEEDED` parameters in
`bomb_top.v`.

> [!NOTE]
> Use a sensor compatible with 3.3 V FPGA logic.
> Sensor sensitivity must be verified on the physical board.

## Repository structure

```text
Bomb_Defuser_FF/
├── sources/
│   ├── bomb_top.v
│   ├── bomb_ctrl.v
│   ├── mod_wires.v
│   ├── mod_binary.v
│   ├── mod_logic.v
│   ├── mod_colours.v
│   ├── wire_sense.v
│   ├── shake_sensor.v
│   ├── tick_gen.v
│   ├── countdown.v
│   ├── lfsr24.v
│   ├── debounce.v
│   ├── sync_switches.v
│   ├── vga_sync.v
│   ├── renderer.v
│   ├── font_rom.v
│   ├── gate_rom.v
│   ├── sevenseg.v
│   └── beeper.v
├── simulation/
│   ├── tb_bomb_top.v
│   ├── tb_bomb_ctrl.v
│   ├── tb_mod_wires.v
│   ├── tb_mod_binary.v
│   ├── tb_mod_logic.v
│   ├── tb_mod_colours.v
│   ├── tb_wire_sense.v
│   ├── tb_shake_sensor.v
│   └── tb_vga_sync.v
├── constraints/
│   └── bomb_defuser.xdc
├── utilities/
│   └── gen_roms.py
├── hardware/
│   ├── schematics/
│   └── pin_mapping.md
├── docs/
├── .gitignore
└── README.md
```

Keep source code, constraints, testbenches and documentation
in Git. Exclude generated Vivado caches, temporary logs
and simulation databases using `.gitignore`.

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
> This repository contains the Verilog source files,
> constraints and simulation testbenches rather than
> a complete portable Vivado project.
>
> Import the source files and constraints into Vivado,
> verify timing closure, generate the bitstream and
> test the game on the Nexys A7.

> [!WARNING]
> The existing `gen_roms.py` utility can regenerate the
> old switch-based `mod_wires.v`. Do not allow it to
> overwrite the current physical-wire implementation.

## Simulation and hardware verification

| Test area | Verification |
| --- | --- |
| Game FSM | Level progression, start, restart and reset |
| Countdown | Three-minute timer and timeout failure |
| Strike system | BOOM after three strikes |
| VGA | 640 × 480 timing and readable graphics |
| Wire sensing | All 10 physical wire inputs detected correctly |
| Wire puzzle | Two correct wires required; incorrect wire generates a strike |
| Binary puzzle | Correct and incorrect binary submissions |
| Logic puzzle | Gate evaluation and target output checking |
| Colour memory | Three-stage reverse memory rules |
| Shake sensor | Detection during Levels 2–4 only |
| Shake cooldown | Prevention of repeated accidental strikes |
| Sound effects | Countdown, strike, victory and failure sounds |
| System integration | Complete gameplay and hardware operation |
| Timing closure | Non-negative WNS and no failing timing endpoints |

Simulation testbenches are provided in the `simulation/`
directory.

Initial hardware operation with the physical wire setup
has been confirmed. Final verification includes complete
gameplay, shake sensor sensitivity, sound effects and
VGA display alignment.

Test results and hardware demonstration evidence should
be recorded in the `docs/` directory.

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
