# Bomb Defuser

**A two-player digital logic puzzle game built on the Nexys A7 FPGA**

> **CPE222 — Digital Electronics and Logic Design**  
> **GP-15 · FIVE FARMERS · King Mongkut's University of Technology Thonburi (KMUTT)**

Bomb Defuser is a cooperative, hardware-driven puzzle game written in **Verilog HDL** for the **Digilent Nexys A7-100T**. One player controls the FPGA board while a second player uses an instruction manual to help solve four puzzles. The FPGA manages the game logic, input handling, countdown, and a custom **640 × 480 VGA** interface.

**The objective:** Defuse all four modules within **3 minutes**. Three strikes or an expired timer result in **BOOM**; completing every module results in **DEFUSED**.

> [!NOTE]
> **Development status:** The supplied Verilog source contains the original four-module game with a **five-wire, switch-controlled** first level. The **ten physical wires** and **ADXL362 shake detection** are enhancements being implemented and tested. Their descriptions below are the target specification, not a claim that the integrated hardware has passed verification.

---

## At a glance

|                      |                                                       |
| -------------------- | ----------------------------------------------------- |
| **FPGA**             | Digilent Nexys A7-100T · `xc7a100tcsg324-1`           |
| **Language / tools** | Verilog HDL · AMD/Xilinx Vivado · Git / GitHub        |
| **Display**          | VGA · 640 × 480 · approximately 60 Hz                 |
| **Players**          | 2 — operator and instruction-giver                    |
| **Challenges**       | Resistor wires → Binary → Logic gates → Colour memory |
| **Game limit**       | 03:00 countdown · maximum 3 strikes                   |

### Contents

- [Gameplay and rules](#gameplay-and-rules)
- [The four modules](#the-four-modules)
- [Hardware and controls](#hardware-and-controls)
- [System architecture](#system-architecture)
- [Repository structure](#repository-structure)
- [Build and run](#build-and-run)
- [Verification and roadmap](#verification-and-roadmap)
- [Team and responsibilities](#team-and-responsibilities)
- [Contributing](#contributing)
- [References and acknowledgments](#references-and-acknowledgments)

## Gameplay and rules

Players complete **one module at a time**, in a fixed order. Correct answers unlock the next level; mistakes add strikes. The central finite-state machine (FSM) coordinates the transitions.

```mermaid
flowchart TD
    START[IDLE / ARM BOMB] --> W[01 · RESISTOR WIRES]
    W -->|Solved| B[02 · BINARY CONVERSION]
    B -->|Solved| L[03 · LOGIC GATES]
    L -->|Solved| C[04 · COLOUR MEMORY]
    C -->|Solved| WIN[DEFUSED]
    W -->|3 strikes or time up| LOSE[BOOM]
    B -->|3 strikes or time up| LOSE
    L -->|3 strikes or time up| LOSE
    C -->|3 strikes or time up| LOSE
    WIN -->|Restart| START
    LOSE -->|Restart| START
```

- **Success:** Solve all four modules before `00:00`.
- **Failure:** Reach three strikes or run out of time.
- **Feedback:** VGA timer, strikes, puzzle status; onboard LEDs and seven-segment display provide additional status.
- **Randomization:** A 24-bit LFSR supplies puzzle parameters when the bomb is armed. Physical wire **colors and pin assignments remain fixed**.

## The four modules

| Level  | Puzzle                | Player objective                                                                                  | Input                                   |
| :----: | --------------------- | ------------------------------------------------------------------------------------------------- | --------------------------------------- |
| **01** | **Resistor wires**    | Remove the wires matching the two displayed resistor-code digits, in either order _(upgrade)_.    | Pmod **JA/JB**; baseline uses `SW0–SW4` |
| **02** | **Binary conversion** | Convert a decimal number (1–15) to a four-bit binary value.                                       | `SW11–SW8` + `BTNC`                     |
| **03** | **Logic gates**       | Set A, B, C so the two-gate circuit produces the target output.                                   | `SW7–SW5` + `BTNC`                      |
| **04** | **Colour memory**     | During three stages, press the colors that **have not flashed**; avoid previously flashed colors. | `BTNU`, `BTNL`, `BTNR`, `BTND`          |

### Level 01 · Physical resistor wires _(in development)_

The upgraded level uses ten removable wires, one for each standard resistor digit. The display selects **two different digits** (for example, `27`), and the player removes the matching wires (**red** and **violet**) in **any order**.

| Digit | Color  | Pmod pin | Digit | Color  | Pmod pin |
| :---: | ------ | -------- | :---: | ------ | -------- |
|   0   | Black  | JA1      |   5   | Green  | JA8      |
|   1   | Brown  | JA2      |   6   | Blue   | JA9      |
|   2   | Red    | JA3      |   7   | Violet | JA10     |
|   3   | Orange | JA4      |   8   | Grey   | JB1      |
|   4   | Yellow | JA7      |   9   | White  | JB2      |

**Planned response rules:** Each correct removal turns the corresponding target digit green on screen. A wrong wire adds **one strike per wire**. Both correct wires must be removed to clear the module. The game can only be armed when **all ten wires are connected**.

Each input uses a **10 kΩ pull-up resistor** and a removable connection to ground:

```text
3.3 V ── 10 kΩ ──┬── FPGA input (JA / JB)
                  │
            removable wire
                  │
                 GND

Connected: 0           Removed: 1
```

Signals are synchronized and debounced before a wire-removal event is accepted. A secure connector or soldered interface is preferable to loose breadboard contacts for the final demonstration. **All external GPIO is 3.3 V logic.**

### Levels 02–04 · Motion sensitivity _(in development)_

The onboard **ADXL362 accelerometer** communicates over SPI. A hard shake during levels 2–4 is intended to trigger **one strike**, with an adjustable threshold and cooldown to prevent multiple strikes from one movement. Shake penalties are **disabled in Level 1** because players physically disconnect wires there.

## Hardware and controls

### Required hardware

| Item                                                    | Purpose                                            |
| ------------------------------------------------------- | -------------------------------------------------- |
| Nexys A7-100T FPGA                                      | Game logic, clocking and built-in I/O              |
| VGA monitor and cable                                   | 640 × 480 display                                  |
| USB cable                                               | Board power and JTAG programming                   |
| Onboard switches, buttons, LEDs and 7-segment display   | Puzzle controls and feedback                       |
| Ten colored removable wires _(upgrade)_                 | Physical Level 1 puzzle                            |
| Ten 10 kΩ resistors and reliable connectors _(upgrade)_ | Wire continuity detection                          |
| Onboard ADXL362 _(upgrade)_                             | Motion detection; no external accelerometer needed |

### Baseline board controls

| Input                       | Purpose                                                          |
| --------------------------- | ---------------------------------------------------------------- |
| `CPU_RESETN`                | Active-low reset                                                 |
| `BTNC`                      | Start, submit or restart                                         |
| `SW0–SW4`                   | Original five virtual wires; removed from Level 1 in the upgrade |
| `SW11–SW8`                  | Four-bit binary answer                                           |
| `SW7–SW5`                   | Logic inputs A, B, C                                             |
| `BTNU / BTNL / BTNR / BTND` | Colour-memory choices                                            |
| `SW15`                      | Sound enable                                                     |

**Baseline start condition:** Set `SW0–SW14` low and press `BTNC`. The future physical-wire build also requires every real wire to be connected before arming.

## System architecture

```mermaid
flowchart TD
    INPUT[Buttons / switches / Pmod wires] --> SYNC[Input synchronizers + debouncers]
    SYNC --> MOD[Four puzzle modules]
    CLK[100 MHz oscillator] --> TICK[Timing enables + countdown]
    RNG[24-bit LFSR] --> FSM[Main game FSM]
    TICK --> FSM
    MOD -->|Solved / strike pulses| FSM
    FSM --> MOD
    FSM --> RENDER[VGA renderer + VGA sync]
    MOD --> RENDER
    RENDER --> VGA[640 × 480 VGA monitor]
    FSM --> STATUS[LEDs / 7-segment / sound]
    ACC[ADXL362 SPI + shake detection · planned] -.-> FSM
```

| Core source                                                   | Responsibility                                  |
| ------------------------------------------------------------- | ----------------------------------------------- |
| `bomb_top.v`                                                  | Integrates FPGA board I/O and all modules       |
| `bomb_ctrl.v`                                                 | State transitions, strikes and game progression |
| `tick_gen.v`, `countdown.v`                                   | Clock enables and 3-minute timer                |
| `lfsr24.v`                                                    | Pseudo-random puzzle seed                       |
| `mod_wires.v`, `mod_binary.v`, `mod_logic.v`, `mod_colours.v` | Individual game logic                           |
| `sync_switches.v`, `debounce.v`                               | Stable digital input handling                   |
| `vga_sync.v`, `renderer.v`, `font_rom.v`, `gate_rom.v`        | Video timing, display and graphics              |
| `sevenseg.v`, `beeper.v`                                      | Board status and audio                          |

**Planned additions:** `wire_sense.v` for physical-wire inputs, an updated wire puzzle checker, `accel_spi.v` for sensor data, and `shake_detect.v` for motion-based strikes.

## Repository structure

The original source package uses `sources/`, `simulation/`, `constraints/` and `utilities/`. The structure below retains those paths and shows recommended folders for project documentation:

```text
Bomb_Defuser_FF/
├── sources/                 # Synthesizable Verilog HDL
│   ├── bomb_top.v
│   ├── bomb_ctrl.v
│   ├── mod_wires.v
│   ├── mod_binary.v
│   ├── mod_logic.v
│   ├── mod_colours.v
│   └── ...
├── simulation/              # Verilog testbenches
├── constraints/             # Nexys A7 pin/timing constraints (.xdc)
├── utilities/               # ROM generation and helper scripts
├── hardware/                # Schematics, connection tables, hardware photos (as added)
├── docs/                    # Report, diagrams and test records (as added)
├── .gitignore
└── README.md
```

> Only source files and reproducible project assets should be version-controlled. Ignore generated Vivado caches, runs, logs and temporary outputs using `.gitignore`.

## Build and run

### Requirements

- **AMD/Xilinx Vivado** with support for Artix-7 devices
- **Vivado Simulator** (or compatible Verilog simulator)
- **Git** for cloning and collaboration
- **Python 3** if regenerating ROM data with `utilities/gen_roms.py`

### 1 · Clone the repository

```bash
git clone https://github.com/RickyKYI77/Bomb_Defuser_FF.git
cd Bomb_Defuser_FF
```

### 2 · Create the Vivado project

1. Create a **new RTL project** targeting `xc7a100tcsg324-1` (Nexys A7-100T).
2. Add `sources/*.v` as **Design Sources** and set **`bomb_top`** as the top module.
3. Add `constraints/bomb_defuser.xdc` as the constraints file.
4. Add `simulation/tb_*.v` as **Simulation Sources**.
5. Run behavioral simulation, synthesis and implementation; **inspect timing and warnings**.
6. Generate a bitstream, connect the board through USB/JTAG, and program it using Hardware Manager.
7. Connect the VGA monitor and test the four modules on the board.

This repository originates from a **source-code archive**, not a complete portable Vivado `.xpr` project. Project setup and physical timing must be verified after import.

## Verification and roadmap

| Area                 | What to verify                                                                       |
| -------------------- | ------------------------------------------------------------------------------------ |
| **Game controller**  | Correct level transitions, 3 strikes, timer expiration and restart                   |
| **VGA**              | Sync timing, readable screens and visual correctness                                 |
| **Puzzle inputs**    | Correct and incorrect submissions register once                                      |
| **Wire upgrade**     | All 10 inputs stable, both removal orders accepted, reconnect-to-start check         |
| **Motion upgrade**   | ADXL362 SPI device-ID read, sampled acceleration, tuned shake threshold and cooldown |
| **Full integration** | All four levels, LEDs, 7-segment, sound and timing closure                           |

**Source baseline:** Original four puzzles, timer, VGA output and onboard controls are present in the supplied Verilog files. **Hardware upgrades:** Wire sensing and motion detection remain under development until integrated, simulated and demonstrated on the Nexys A7.

Record test dates, Vivado version, observed results, screenshots and known limitations in `docs/` as those artifacts are created.

## Team and responsibilities

**GP-15 — FIVE FARMERS**  
_Computer Engineering · KMUTT · CPE222 Digital Electronics and Logic Design_

The assignments below follow the team's project proposal.

| Member              | Student ID    | Assigned responsibilities                                                                    |
| ------------------- | ------------- | -------------------------------------------------------------------------------------------- |
| **Htoo Myat Naing** | `68070503403` | VGA synchronization, graphics renderer, font ROM, display testing                            |
| **Myat Noe Paing**  | `68070503406` | Main game FSM, countdown timer, seven-segment display, controller testing                    |
| **Thaw Lin Htut**   | `68070503408` | Wire and binary puzzles, input debouncing, synchronization, puzzle testing                   |
| **Aye Theingi Myo** | `68070503463` | Logic and colour puzzles, random number generator, puzzle testing                            |
| **Kyi Phyu Thaw**   | `68070503464` | Top-level integration, clock enables, pin constraints, GitHub, README, report and demo video |

## Contributing

We collaborate using short-lived feature branches and GitHub Pull Requests. Keep `main` as the integrated, tested branch.

```bash
# Start a feature from the latest main
git switch main
git pull --ff-only origin main
git switch -c feature/my-task

# After making and testing changes
git add <files>
git commit -m "feat: describe the change"
git push -u origin feature/my-task
```

Open a PR into `main` and request a teammate's review before merging. Use prefixes such as `feature/`, `fix/`, `docs/` and `test/`; commit prefixes can include `feat:`, `fix:`, `docs:` and `test:`.

## References and acknowledgments

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)
- [Digilent Nexys A7-100T Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc)
- [AMD Vivado documentation](https://docs.amd.com/)
- **VESA 640 × 480 VGA timing specification** — reference for video timing
- **Keep Talking and Nobody Explodes** — inspiration for cooperative gameplay
- **CPE222 project proposal and future-implementation plan** — project requirements and design scope

> Academic project for CPE222. External designs, code or assets incorporated later should be credited in the repository and final report.
