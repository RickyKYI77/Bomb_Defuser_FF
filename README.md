# Bomb Defuser

**A two-player FPGA bomb-defusal game built with Verilog HDL.**

**CPE222 · Digital Electronics and Logic Design**  
**Group GP-15 — FIVE FARMERS**  
**King Mongkut's University of Technology Thonburi (KMUTT)**

Bomb Defuser is a cooperative digital-logic puzzle game implemented on the **Digilent Nexys A7-100T** FPGA development board. One player operates the FPGA hardware while a second player interprets the puzzles and provides instructions. The FPGA drives a **640 × 480 VGA** interface, handles inputs and timing, evaluates answers, and tracks game progression.

The players have **3 minutes** to complete four modules. Three strikes or a timer reaching `00:00` ends the game with **BOOM**; completing all four modules displays **DEFUSED**.

> **Development note:** The original five-wire, switch-controlled game is the source-code baseline. The ten-wire physical interface and motion-sensitive penalty are the next-stage design described below. They should not be treated as hardware-verified features until integrated and tested.

<!-- Add a real photo or screenshot after testing, for example:
![Bomb Defuser VGA gameplay](docs/images/gameplay.png)
-->

## Contents

- [Features](#features)
- [Demonstration and game flow](#demonstration-and-game-flow)
- [Game modules](#game-modules)
- [Hardware requirements](#hardware-requirements)
- [Software requirements](#software-requirements)
- [Repository structure](#repository-structure)
- [System architecture](#system-architecture)
- [Controls](#controls)
- [FPGA pin assignments](#fpga-pin-assignments)
- [Getting started with Vivado](#getting-started-with-vivado)
- [Simulation and testing](#simulation-and-testing)
- [Development status and roadmap](#development-status-and-roadmap)
- [Contributing](#contributing)
- [Team](#team)
- [References](#references)

## Features

- Four sequential puzzles involving resistor color codes, binary numbers, logic gates, and color memory.
- A central **finite state machine (FSM)** coordinating game states, successes, failures, and strikes.
- A **3:00 countdown** and **three-strike limit**.
- A custom **640 × 480 VGA** interface generated in Verilog.
- Input handling for onboard buttons and switches, plus LEDs, seven-segment output, and basic sound effects.
- A **24-bit linear-feedback shift register (LFSR)** used to select puzzle parameters at the start of a game.
- Planned extensions: **ten physical removable wires** using Pmod JA/JB and **ADXL362 shake detection** over SPI.

## Demonstration and game flow

1. **Start:** The FPGA enters `IDLE`. In the original design, set `SW0–SW14` down and press `BTNC` to arm the bomb. The game starts at `03:00` with zero strikes.
2. **Wires:** Decode the displayed resistor-color target and disconnect the correct wire(s).
3. **Binary:** Convert a decimal number to a four-bit binary value.
4. **Logic:** Set three input switches so two connected gates produce the required output.
5. **Colours:** Avoid previously flashed colors while completing three memory stages.
6. **Finish:** Complete all four modules to reach `DEFUSED`; receive three strikes or run out of time to reach `BOOM`.

```mermaid
flowchart TD
    IDLE[IDLE / START] --> WIRES[LEVEL 1: WIRES]
    WIRES -->|Solved| BINARY[LEVEL 2: BINARY]
    BINARY -->|Solved| LOGIC[LEVEL 3: LOGIC]
    LOGIC -->|Solved| COLOURS[LEVEL 4: COLOURS]
    COLOURS -->|Solved| WIN[DEFUSED]
    WIRES -->|3 strikes / timeout| BOOM[BOOM]
    BINARY -->|3 strikes / timeout| BOOM
    LOGIC -->|3 strikes / timeout| BOOM
    COLOURS -->|3 strikes / timeout| BOOM
    WIN -->|BTNC| IDLE
    BOOM -->|BTNC| IDLE
```

## Game modules

| Level  | Puzzle                    | Goal                                                                                                     | Main input                                                       |
| ------ | ------------------------- | -------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------- |
| **01** | Resistor color-code wires | Identify the colors associated with the target digit(s).                                                 | Original: `SW0–SW4`. Upgrade: ten physical wire inputs on JA/JB. |
| **02** | Binary conversion         | Convert a displayed decimal number from **1–15** to four-bit binary and submit.                          | `SW11–SW8`, `BTNC`                                               |
| **03** | Logic gates               | Set inputs **A, B, C** so `G2(G1(A, B), C)` equals the target output.                                    | `SW7–SW5`, `BTNC`                                                |
| **04** | Color memory              | Across **three stages**, select all colors that have **not** flashed, without pressing any banned color. | `BTNU`, `BTNL`, `BTNR`, `BTND`                                   |

### Level 1 upgrade: ten real wires

The future wire module replaces the original five switch-controlled wires with **ten physically removable, fixed-color wires**. The VGA displays **two different decimal digits**, each between 0 and 9. Both matching wires must be removed, **in either order**.

| Digit | Color  | Pmod input |
| :---: | ------ | ---------- |
|   0   | Black  | JA1        |
|   1   | Brown  | JA2        |
|   2   | Red    | JA3        |
|   3   | Orange | JA4        |
|   4   | Yellow | JA7        |
|   5   | Green  | JA8        |
|   6   | Blue   | JA9        |
|   7   | Violet | JA10       |
|   8   | Grey   | JB1        |
|   9   | White  | JB2        |

Example: a target of `27` requires **red** and **violet**. A correct removal turns its corresponding digit green on screen. An incorrect wire adds **one strike for that wire**. A new game can start only when all ten wires are reconnected.

Each sensor uses a **10 kΩ pull-up to 3.3 V** and a removable wire connecting its input to ground:

```text
3.3 V ── 10 kΩ ──┬── FPGA input (JA/JB)
                  │
               removable
              colored wire
                  │
                 GND

Connected = logic 0     Removed = logic 1
```

Use only **3.3 V-compatible** connections on the Pmod pins, a common ground, and a secure connector or soldered interface rather than relying on loose breadboard contacts for the final demo. Synchronization and debouncing are required to avoid false events. Physical color-to-pin mapping stays fixed; **the target digits can change from game to game**.

### Motion-sensitive extension

The Nexys A7's onboard **ADXL362 accelerometer** will be read through SPI. A sufficiently strong shake during **Levels 2–4** will add a strike. The detector will include a tunable threshold and cooldown so one shake is not counted repeatedly.

Shake detection is disabled in Level 1 because wire removal can move the hardware. This extension remains optional until validated on the board.

## Hardware requirements

| Item                                                           | Purpose                                                                 |
| -------------------------------------------------------------- | ----------------------------------------------------------------------- |
| **Digilent Nexys A7-100T** (`xc7a100tcsg324-1`)                | FPGA development board                                                  |
| **VGA monitor and cable**                                      | 640 × 480 gameplay display                                              |
| **USB cable**                                                  | Power/programming connection to the development computer                |
| **Onboard switches, buttons, LEDs, and seven-segment display** | Controls and status feedback                                            |
| **Ten removable colored wires** _(upgrade)_                    | Physical resistor-code inputs                                           |
| **Ten 10 kΩ pull-up resistors** _(upgrade)_                    | Safe digital continuity sensing                                         |
| **Pmod-compatible breakout or connector assembly** _(upgrade)_ | Reliable JA/JB wiring                                                   |
| **Onboard ADXL362** _(upgrade)_                                | Motion-sensitive strike detection; no additional sensor purchase needed |

## Software requirements

- **AMD/Xilinx Vivado** with support for the Artix-7 FPGA target.
- A Verilog simulator (Vivado Simulator is sufficient for the supplied testbenches).
- **Git** and a GitHub account for collaboration.
- **Python 3** if regenerating the supplied ROM-related source data.

## Repository structure

The provided source archive uses the following layout. If the team reorganizes it (for example, renaming `sources/` to `rtl/`), update the paths in this README and in the Vivado project.

```text
Bomb_Defuser_FF/
├── sources/                 # Synthesizable Verilog RTL
│   ├── bomb_top.v           # Top-level board connections
│   ├── bomb_ctrl.v          # Main game FSM
│   ├── mod_wires.v          # Original 5-wire puzzle
│   ├── mod_binary.v
│   ├── mod_logic.v
│   ├── mod_colours.v
│   ├── vga_sync.v
│   ├── renderer.v
│   └── ...                  # Timing, ROMs, sound, input and display modules
├── simulation/              # Testbenches (tb_*.v)
├── constraints/
│   └── bomb_defuser.xdc     # Nexys A7 pins and timing constraints
├── utilities/
│   └── gen_roms.py          # ROM-generation utility
├── docs/                    # Documentation, report and test evidence (as added)
├── hardware/                # Circuit diagrams and hardware notes (as added)
├── .gitignore               # Excludes locally generated build files
└── README.md
```

> The repository may differ from this proposed layout until all files are committed. The source archive is **not** a complete `.xpr` project and does **not** include a generated FPGA bitstream.

## System architecture

```mermaid
flowchart TD
    IN[Buttons / Switches / Physical Wires] --> COND[Input Synchronization + Debounce]
    COND --> PUZZLES[Four Puzzle Modules]
    CLK[100 MHz Board Clock] --> TIMING[Timing Enables / Countdown]
    RNG[24-bit LFSR] --> FSM[Main Game Controller / FSM]
    TIMING --> FSM
    TIMING --> VGA[VGA Sync + Renderer]
    PUZZLES -->|Solved / Strike Pulses| FSM
    FSM --> PUZZLES
    FSM --> VGA
    PUZZLES --> VGA
    FSM --> OUT[LEDs / Seven-segment / Sound]
    VGA --> SCREEN[640 × 480 VGA Monitor]
    ACC[ADXL362 via SPI - planned] -.->|Shake Strike| FSM
```

### Main Verilog modules

| Module                                                        | Responsibility                                              |
| ------------------------------------------------------------- | ----------------------------------------------------------- |
| `bomb_top.v`                                                  | Connects board signals and all game modules.                |
| `bomb_ctrl.v`                                                 | Controls `IDLE`, four puzzle states, `DEFUSED`, and `BOOM`. |
| `tick_gen.v`, `countdown.v`                                   | Generate timing enables and the 3-minute timer.             |
| `lfsr24.v`                                                    | Produces pseudo-random values used when arming the game.    |
| `mod_wires.v`, `mod_binary.v`, `mod_logic.v`, `mod_colours.v` | Evaluate player answers and generate solved/strike signals. |
| `sync_switches.v`, `debounce.v`                               | Condition external inputs.                                  |
| `vga_sync.v`, `renderer.v`                                    | Generate VGA timing and pixel colors.                       |
| `font_rom.v`, `gate_rom.v`                                    | Store graphics data for text and gates.                     |
| `sevenseg.v`, `beeper.v`                                      | Generate hardware feedback.                                 |

**Planned new modules:** `wire_sense.v` (ten-wire sensing), updated `mod_wires.v` or `mod_wires10.v` (two-digit checker), `accel_spi.v` (ADXL362 communication), and `shake_detect.v` (threshold and cooldown).

## Controls

The following controls describe the **original source-code baseline**:

| Control                        | Function                                           |
| ------------------------------ | -------------------------------------------------- |
| `CPU_RESETN`                   | Hardware reset (active low)                        |
| `BTNC`                         | Start / Submit / Return to idle                    |
| `SW0–SW4`                      | Original virtual wire removal controls             |
| `SW11–SW8`                     | Four-bit binary answer (`SW11` is the 8's bit)     |
| `SW7–SW5`                      | Logic inputs A, B, C                               |
| `BTNU`, `BTNL`, `BTNR`, `BTND` | Red, blue, green, yellow choices for memory puzzle |
| `SW15`                         | Sound on/off                                       |

In the ten-wire upgrade, **SW0–SW4 no longer act as wire inputs**. The game must verify that all ten physical wires are connected before arming.

## FPGA pin assignments

- The board-wide pin and timing constraints for the baseline are in **`constraints/bomb_defuser.xdc`**.
- The source design uses the onboard **100 MHz** clock and a **25 MHz pixel-enable** timing scheme for a nominal **640 × 480 VGA** display at approximately 60 Hz.
- The physical-wire upgrade assigns its ten inputs to **JA1–JA4, JA7–JA10, JB1–JB2**, with fixed colors as shown above.
- The motion extension uses the onboard ADXL362 SPI signals `ACL_SCLK`, `ACL_MOSI`, `ACL_MISO`, and `ACL_CSN`.

**Before implementation**, add the new top-level ports and verify their package-pin assignments against the official **Nexys A7-100T Master XDC**. Do not connect external hardware to a pin configured as a driven output.

## Getting started with Vivado

### 1. Clone the repository

```bash
git clone https://github.com/RickyKYI77/Bomb_Defuser_FF.git
cd Bomb_Defuser_FF
```

### 2. Create a Vivado project

1. Launch Vivado and choose **Create Project**.
2. Choose **RTL Project**; select **Do not specify sources at this time** if you prefer to add files in the following steps.
3. Target the FPGA **`xc7a100tcsg324-1`** (Nexys A7-100T).
4. Add all `sources/*.v` files as **Design Sources**.
5. Set **`bomb_top`** as the top-level design module.
6. Add `constraints/bomb_defuser.xdc` as a **Constraints** file.
7. Add `simulation/tb_*.v` as **Simulation Sources**.
8. Select a testbench as the simulation top and run **Behavioral Simulation**.
9. Run **Synthesis → Implementation**, inspect timing and critical warnings, then **Generate Bitstream**.
10. Connect the board through USB/JTAG and use **Hardware Manager → Program Device**.

> Paths above describe the source archive. Update them if your team's GitHub repository has been reorganized. Do not assume a bitstream is valid without checking timing and testing on the real board.

### 3. Run the baseline game

1. Connect the VGA monitor and program the FPGA.
2. Press `CPU_RESETN` if needed to reset the design.
3. Put `SW0–SW14` down, then press `BTNC`.
4. Complete the puzzles in order before the countdown reaches zero.
5. Press `BTNC` on a terminal screen to return to `IDLE`.

The ten-wire build will add a preflight check requiring all physical wires to be reconnected before a new game begins.

## Simulation and testing

The supplied source archive contains five testbenches:

```text
simulation/tb_bomb_ctrl.v
simulation/tb_mod_binary.v
simulation/tb_mod_colours.v
simulation/tb_mod_logic.v
simulation/tb_vga_sync.v
```

Recommended verification plan:

| Test                          | Expected result                                                    | Evidence to capture                       |
| ----------------------------- | ------------------------------------------------------------------ | ----------------------------------------- |
| Start game                    | `IDLE → WIRES`; timer begins at `03:00`                            | VGA image and simulation waveform         |
| Complete a module             | FSM advances exactly one state                                     | FSM waveform                              |
| Wrong answer                  | Strike increases once                                              | Strike counter waveform / LED observation |
| Third strike                  | Transition to `BOOM`                                               | VGA photo / FSM waveform                  |
| Countdown expires             | Transition to `BOOM`                                               | Countdown simulation                      |
| All puzzles solved            | Transition to `DEFUSED`                                            | VGA photo                                 |
| Wire removal _(upgrade)_      | Stable `0 → 1` creates one event per disconnected wire             | Pmod input waveform / LED test            |
| Two correct wires _(upgrade)_ | Either removal order completes Level 1                             | Wire checker testbench                    |
| Shake _(upgrade)_             | One hard shake produces one strike with cooldown during Levels 2–4 | SPI samples and strike waveform           |

Record **pass/fail results, Vivado version, board configuration, and test date** in the technical report. Do not claim a test has passed until it has actually run.

## Development status and roadmap

| Feature                                             | Source / design status                     |
| --------------------------------------------------- | ------------------------------------------ |
| Original four-game architecture                     | Present in supplied Verilog source archive |
| VGA renderer and timer                              | Present in supplied Verilog source archive |
| Original five-wire switch-controlled puzzle         | Present in supplied Verilog source archive |
| Ten physical wire inputs via JA/JB                  | Planned / experimental integration         |
| Two-digit wire targets and per-wire strike handling | Planned / experimental integration         |
| All-wires-connected startup check                   | Planned                                    |
| ADXL362 SPI reader and motion-sensitive strikes     | Planned                                    |
| Full-system hardware validation and final report    | In progress; results to be documented      |

### Next milestones

1. Preserve the original source as a known baseline.
2. Validate physical wire sensing independently with LEDs and simulation.
3. Integrate the two-digit puzzle and its VGA feedback.
4. Read the ADXL362 device ID and sample acceleration over SPI.
5. Add shake detection to the central strike logic, enabled only during Levels 2–4.
6. Complete board-level regression tests, timing verification, and the final report.

## Contributing

We use feature branches and pull requests to keep the `main` branch stable.

```bash
# Start from the latest main
git switch main
git pull --ff-only origin main

# Create a branch for one task
git switch -c feature/wire-sensing

# After editing and testing
git add .
git commit -m "feat: add wire sensing"
git push -u origin feature/wire-sensing
```

Then open a **Pull Request** targeting `main`. Another team member should review the changes and related test evidence before merging.

Suggested branch prefixes: `feature/`, `fix/`, `docs/`, `test/`. Suggested commit prefixes: `feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`.

## Team

**GP-15 — FIVE FARMERS**  
CPE222 Digital Electronics and Logic Design, KMUTT

Project contributors and individual responsibilities may be listed here once the team agrees to publish them. GitHub's **Contributors** tab also records code contributions.

## References

- [Digilent Nexys A7 Reference Manual](https://digilent.com/reference/programmable-logic/nexys-a7/reference-manual)
- [Digilent Nexys A7-100T Master XDC](https://github.com/Digilent/digilent-xdc/blob/master/Nexys-A7-100T-Master.xdc)
- [AMD Vivado Design Suite Documentation](https://docs.amd.com/)
- [GitHub Docs — Collaborating with Pull Requests](https://docs.github.com/en/pull-requests/collaborating-with-pull-requests)
- CPE222 project proposal and GP-15 future-implementation specification (course documents)

---

_Developed as an academic digital-electronics project. Feature descriptions marked as planned are design goals until verified in simulation and on the Nexys A7 hardware._
