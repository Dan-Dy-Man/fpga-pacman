# FPGA Pac-Man UPduino 3.1 

ES 4 final project. A Pac-Man-style arcade game built in SystemVerilog: arcade joystick in, VGA video out,
sound using a PWM digital to analog converter through speakers.

## Team Split
Person - Area - Folders / files 
------------------------------------------
  Daniel - Audio + joystick input - `rtl/audio/`, `rtl/input/` 
  David  - Game logic + ghosts  - `rtl/game/maze_map.sv`, `movement.sv`, `ghost.sv` 
  Angel  - Video (VGA, tiles, sprites) - `rtl/video/` 
  Joey   - Game state, art assets, integration - `rtl/top.sv`, `rtl/game/game_fsm.sv`, `assets/`, `scripts/`

## Files
- `rtl/`  SystemVerilog
- `tb/` testbenches '_tb.sv'
- `assets/` tile/sprite/stuff
- `constraints/` pcf
- `scripts/` helper scripts 
- `docs/` proposal, notes

## Build with apio
apio lint               
apio build                
apio upload            
apio sim                  # run the testbench 
apio sim tb/other_tb.sv   # run a different testbench
apio test                 # run all *_tb.sv testbenches
apio format               # auto-format the code 
apio clean

## Parts

  UPduino 3.1 iCE40UP5K FPGA
  Nes Controller
  Funlogy Speaker FLSS1 
