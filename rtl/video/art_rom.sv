// Angel
// Read-only copy of Joey's 8x8 pixel art (assets/*.hex), all tiles in one ROM.
//
// Joey's format: 1 bit per pixel, one byte per row, bit 7 = leftmost pixel,
// 8 rows per tile.  Every file uses "global tile IDs", so a tile's address is
//   {id[5:0], row[2:0]}   (id 0x00..0x3F, 64 tiles x 8 rows = 512 bytes = 1 BRAM)
// Each file is loaded at (its first ID) * 8:
//   maze_tiles     0x00-0x0D      pacman_sprites 0x0E-0x14
//   ghost_sprites  0x15-0x1C      font_tiles     0x1D-0x35
//   cherry_sprite  0x36
// Each file must hold exactly that many tiles (the simulator warns if not);
// if Joey adds tiles, move the ranges here and in tb/video_tb.sv.
// Paths are relative to the project folder (where apio runs).
// Read latency: 1 clock.
module art_rom #(
    parameter MAZE_FILE   = "assets/maze_tiles.hex",
    parameter PACMAN_FILE = "assets/pacman_sprites.hex",
    parameter GHOST_FILE  = "assets/ghost_sprites.hex",
    parameter FONT_FILE   = "assets/font_tiles.hex",
    parameter CHERRY_FILE = "assets/cherry_sprite.hex"
) (
    input  logic       clk_pix,
    input  logic [5:0] id,
    input  logic [2:0] row,
    output logic [7:0] bits      // bits[7] = leftmost pixel, 1 clock after id / row
);
  logic [7:0] rom[0:511];

  initial begin
    // No zero-fill loop here: Yosys lets it win over $readmemh and the whole
    // ROM ends up blank on the FPGA.  Unused IDs are 0 in hardware anyway.
    if (MAZE_FILE != "") $readmemh(MAZE_FILE, rom, 9'h00 * 8, 9'h0E * 8 - 1);
    if (PACMAN_FILE != "") $readmemh(PACMAN_FILE, rom, 9'h0E * 8, 9'h15 * 8 - 1);
    if (GHOST_FILE != "") $readmemh(GHOST_FILE, rom, 9'h15 * 8, 9'h1D * 8 - 1);
    if (FONT_FILE != "") $readmemh(FONT_FILE, rom, 9'h1D * 8, 9'h36 * 8 - 1);
    if (CHERRY_FILE != "") $readmemh(CHERRY_FILE, rom, 9'h36 * 8, 9'h37 * 8 - 1);
  end

  always_ff @(posedge clk_pix) bits <= rom[{id, row}];
endmodule
