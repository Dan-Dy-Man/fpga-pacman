## RULESSSSSSSSSSS REAAD TS 
1. Never commit directly to `main`. Make a branchm FOR EXAMPLE: `git checkout -b daniel/i2s-tx`
2. Commit SMALLLL. SMALLLLLL. IF YOU USE CLAUDE SMALLLLLLLL. use the pull requests
3. A teammate reviews and merges. Pull `main` before starting new work. ESPECIALLLLLLLYYYY IF YOU USEE CLAUUUDEEEE
4. Stick to the interfaces in `docs/interfaces.md` so the blocks fit together
## DON"T FORGET THE RULESSS READ THAT^^^^

# FPGA Pac-Man UPduino 3.1 

ES 4 final project. A Pac-Man-style arcade game built in SystemVerilog: arcade joystick in, VGA video out,
sound through an I2S audio codec.

## Team Spliy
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
`apio.ini`                # setup


