// Angel
// Angel
// Tile renderer: draws the maze from David's maze_map without a frame buffer.
//
// Screen = 640x480 VGA, every game pixel is 2x2 VGA pixels -> 320x240 game
// pixels = 40 x 30 tiles of 8x8.  The maze is drawn with its tile (0,0) at
// screen tile (MAZE_X0, MAZE_Y0); outside the maze the output is 0 (black).
//
// Pipeline (all registered, follows the scan):
//   clock 0: x,y        -> tile_x, tile_y        (to maze_map)
//   clock 1: tile_idx   -> tile bitmap ROM        (maze_map answers 1 clock later)
//   clock 2: pix        =  2-bit color index of this pixel, 0..3
//
// Tile bitmap file (Joey's art): one value 0..3 per line, address =
//   {tile_idx, row[2:0], col[2:0]}  -> 64 lines per tile, row 0 = top, col 0 = left.
/* verilator lint_off UNUSEDSIGNAL */
module tile_renderer #(
    parameter TILE_FILE = "",      // e.g. "assets/tiles.hex"
    parameter int TILE_BITS = 7,   // 2^7 = 128 different tiles (uses tile_idx[6:0])
    parameter int MAZE_X0 = 6,     // screen column of maze column 0  (0..39)
    parameter int MAZE_Y0 = 0,     // screen row of maze row 0         (0..29)
    parameter int MAZE_COLS = 28,
    parameter int MAZE_ROWS = 30
) (
    input  logic       clk_pix,
    input  logic [9:0] x,         // from vga_timing
    input  logic [9:0] y,
    output logic [4:0] tile_x,    // to maze_map
    output logic [5:0] tile_y,
    input  logic [7:0] tile_idx,  // from maze_map, 1 clock after tile_x / tile_y
    output logic [1:0] pix        // 2 clocks after x / y
);
  // ---- clock 0: which maze tile is under this pixel? ----
  logic [5:0] scr_col, scr_row;  // screen tile 0..39 / 0..29 (more in blanking)
  logic       in_maze0;
  assign scr_col  = x[9:4];  // VGA pixel / 2 (game pixel) / 8 (tile)
  assign scr_row  = y[9:4];
  logic [5:0] mcol, mrow;  // position inside the maze (wraps to a big number left/above it)
  assign mcol     = scr_col - 6'(MAZE_X0);
  assign mrow     = scr_row - 6'(MAZE_Y0);
  assign in_maze0 = (mcol < 6'(MAZE_COLS)) && (mrow < 6'(MAZE_ROWS));
  assign tile_x   = in_maze0 ? mcol[4:0] : 5'd0;
  assign tile_y   = in_maze0 ? mrow : 6'd0;

  // ---- clock 1: tile_idx is back; read the pixel from the bitmap ROM ----
  logic [2:0] row1, col1;  // pixel inside the 8x8 tile
  logic       in_maze1, in_maze2;
  always_ff @(posedge clk_pix) begin
    row1     <= y[3:1];
    col1     <= x[3:1];
    in_maze1 <= in_maze0;
    in_maze2 <= in_maze1;
  end

  logic [1:0] rom[0:2**(TILE_BITS+6)-1];
  initial if (TILE_FILE != "") $readmemh(TILE_FILE, rom);

  logic [1:0] rom_q;
  always_ff @(posedge clk_pix) rom_q <= rom[{tile_idx[TILE_BITS-1:0], row1, col1}];

  // ---- clock 2 ----
  assign pix = in_maze2 ? rom_q : 2'd0;

  // x[0], y[0]: each game pixel is 2x2 VGA pixels, so bit 0 is not needed.
  // tile_idx[7]: only used when TILE_BITS = 8.
  logic unused_ok;
  assign unused_ok = &{1'b0, x[0], y[0], tile_idx};
endmodule
/* verilator lint_on UNUSEDSIGNAL */
