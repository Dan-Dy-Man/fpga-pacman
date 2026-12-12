# FPGA Pac-Man UPduino 3.1 
ES 4 final project. A Pac-Man-style arcade game built in SystemVerilog: arcade joystick in, VGA video out,
sound using a PWM digital to analog converter through speakers.

## Team Split
Person - Area - Folders / files 
------------------------------------------
  - Daniel - Audio + joystick input, integration - `rtl/audio/`, `rtl/input/`, `rtl/top.sv/`
  - David  - Game logic + ghosts  - `rtl/game/maze_map.sv`, `movement.sv`, `ghost.sv` 
  - Angel  - Video (VGA, tiles, sprites) - `rtl/video/` 
  - Joey   - Game state, art assets - `rtl/game/game_fsm.sv`, `assets/`, `scripts/`

## Files
- `rtl/`  SystemVerilog
- `tb/` testbenches '_tb.sv'
- `assets/` tile/sprite/stuff
- `constraints/` pcf
- `scripts/` helper scripts 
- `docs/` proposal, notes

## Parts

- UPduino 3.1 iCE40UP5K FPGA,
- Nes Controller,
- Funlogy Speaker FLSS1,
- 2 1000 Ohm Resistors, 
- 2 10 MicroFarad Polarized Capacitors, 
- 2 10000 Ohm Resistors
- FPGA - VGA Adapter
- DELL Monitor
