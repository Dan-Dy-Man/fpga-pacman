// Angel
// Tile renderer: draws the 28 x 36 tile screen from David's maze_map, no frame buffer.
//
// Input is the game pixel from screen_scaler (gx 0..223, gy 0..287).
// Pipeline (counted from the clock where gx / gy / on are valid):
//   +0  tile_x = gx / 8, tile_y = gy / 8      -> maze_map render port
//   +1  tile_idx comes back (maze_map has 1 clock latency) -> art_rom
//   +2  art row byte comes back; pick the pixel's bit; color by tile ID
// So rgb is valid 2 clocks after gx / gy.
//
// Art is 1 bit per pixel; the color comes from the tile ID (palette below).
// tile_idx 0x00 = blank, IDs >= 0x40 draw nothing.
module tile_renderer #(
    parameter logic [2:0] DOT_RGB  = 3'b111,  // pellets + power pellets
    parameter logic [2:0] DOOR_RGB = 3'b101,  // ghost door (magenta)
    parameter logic [2:0] TEXT_RGB = 3'b111,  // font tiles
    parameter logic [2:0] FRUIT_RGB = 3'b100, // cherry
    parameter logic [2:0] OTHER_RGB = 3'b110  // anything else (sprite art used as a tile)
) (
    input  logic       clk_pix,
    input  logic [7:0] gx,        // from screen_scaler
    input  logic [8:0] gy,
    input  logic       on,
    output logic [4:0] tile_x,    // to maze_map  (screen tile column 0..27)
    output logic [5:0] tile_y,    //              (screen tile row    0..35)
    input  logic [7:0] tile_idx,  // from maze_map, 1 clock after tile_x / tile_y
    input  logic [2:0] wall_rgb,  // wall color (an input so it can flash at level end)
    output logic [2:0] rgb        // 3'b000 = nothing here, 2 clocks after gx / gy
);
  // ---- +0 ----
  assign tile_x = gx[7:3];
  assign tile_y = gy[8:3];

  // ---- +1 ----
  logic [2:0] row1, col1;
  logic       on1;
  always_ff @(posedge clk_pix) begin
    row1 <= gy[2:0];
    col1 <= gx[2:0];
    on1  <= on;
  end

  logic [7:0] bits2;
  art_rom u_rom (
      .clk_pix(clk_pix),
      .id(tile_idx[5:0]),
      .row(row1),
      .bits(bits2)
  );

  // ---- +2 ----
  logic [7:0] id2;
  logic [2:0] col2;
  logic       on2;
  always_ff @(posedge clk_pix) begin
    id2  <= tile_idx;
    col2 <= col1;
    on2  <= on1;
  end

  function automatic logic [2:0] tile_color(input logic [7:0] id);
    if (id == 8'h00 || id >= 8'h40) tile_color = 3'b000;
    else if (id <= 8'h02) tile_color = DOT_RGB;
    else if (id == 8'h03) tile_color = DOOR_RGB;
    else if (id <= 8'h0D) tile_color = wall_rgb;
    else if (id >= 8'h1D && id <= 8'h35) tile_color = TEXT_RGB;
    else if (id == 8'h36) tile_color = FRUIT_RGB;
    else tile_color = OTHER_RGB;
  endfunction

  logic px;
  assign px  = bits2[3'd7-col2];  // bit 7 = leftmost
  assign rgb = (on2 && px) ? tile_color(id2) : 3'b000;
endmodule
