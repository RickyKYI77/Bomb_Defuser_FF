# Physical Wire Puzzle — Pin Mapping

**Project:** Bomb Defuser — GP-15 (FIVE FARMERS)  
**Board:** Digilent Nexys A7-100T  
**Module:** Level 1 (ten-wire resistor-color code puzzle)

## Fixed assignments

| Digit | Wire color | Pmod connection | Verilog bit |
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

The ten input nodes are separate. All removable colored wires connect between their individual input nodes and a **common GND rail** tied to the Nexys A7 ground. No external 3.3 V wiring to the removable wires is required when FPGA internal pull-ups are enabled.

## Logic levels

| Physical state | Expected input value |
| --- | :---: |
| Wire connected to GND | `0` |
| Wire removed / open circuit | `1` |

Use 3.3 V LVCMOS input constraints and set `PULLUP` to `true` for **every** wire input port. For example, if the top-level port is named `wire_in`:

```tcl
set_property PULLUP true [get_ports {wire_in[0]}]
set_property PULLUP true [get_ports {wire_in[1]}]
# Repeat for wire_in[2] through wire_in[9].
```

**Important:** The example names must match the actual top-level Verilog ports, and each port also needs its proper package-pin and I/O-standard constraints. Verify the JA/JB connector signal positions against Digilent's Nexys A7 reference manual before connecting hardware.

## Hardware diagrams

- [Full 10-wire circuit](schematics/wire_puzzle_overview.png)
- [Wire connected (LOW)](schematics/wire_input_connected.png)
- [Wire removed (HIGH)](schematics/wire_input_removed.png)

## Functional behavior

On arming, all ten inputs must read LOW. The game presents two different digits (0–9). Removing either matching color in any order marks that digit as correct; each incorrect color is counted for only one strike. Input synchronization and debouncing prevent contact bounce from registering multiple events.
