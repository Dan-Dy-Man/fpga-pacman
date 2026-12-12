// Angel
// Tile and sprite art ROM, one byte per row, bit 7 is the leftmost pixel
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
    output logic [7:0] bits
);
  logic [7:0] rom[0:511];

  initial begin

    // No zero fill loop here, yosys lets it override $readmemh and the ROM ends up blank
    if (MAZE_FILE != "") $readmemh(MAZE_FILE, rom, 9'h00 * 8, 9'h0E * 8 - 1);
    if (PACMAN_FILE != "") $readmemh(PACMAN_FILE, rom, 9'h0E * 8, 9'h15 * 8 - 1);
    if (GHOST_FILE != "") $readmemh(GHOST_FILE, rom, 9'h15 * 8, 9'h1D * 8 - 1);
    if (FONT_FILE != "") $readmemh(FONT_FILE, rom, 9'h1D * 8, 9'h36 * 8 - 1);
    if (CHERRY_FILE != "") $readmemh(CHERRY_FILE, rom, 9'h36 * 8, 9'h37 * 8 - 1);
  end

  always_ff @(posedge clk_pix) bits <= rom[{id, row}];
endmodule
