// Angel
// Sprite renderer: NUM_SPRITES hardware sprites drawn on top of the tiles.
//
// Sprites use Joey's 8x8, 1-bit-per-pixel art (art_rom, by global tile ID):
//   Pac-Man 0x0E-0x14, ghost bodies / frightened 0x15-0x18, ghost eyes
//   0x19-0x1C, cherry 0x36.
// Each sprite has a main layer (its tile in spr_rgb) and an optional eyes
// layer drawn on top of it in EYE_RGB, so one sprite = one whole ghost:
//   normal ghost : tile 0x15/0x16 in its color, eyes_en = 1, eyes_tile 0x19-0x1C
//   frightened   : tile 0x17/0x18 in blue (or white when flashing), eyes_en = 0
//   eaten (eyes) : tile 0x19-0x1C in EYE_RGB, eyes_en = 0
//   Pac-Man      : tile 0x0E/0x0F/0x10 in yellow, eyes_en = 0, turned with spr_orient
// Sprite 0 is drawn on top of sprite 1, 1 on top of 2, and so on.
//
// Coordinates are game pixels of the 224 x 288 screen (same space as the
// tiles: tile column c starts at x = 8*c, tile row r at y = 8*r).
// spr_x / spr_y = top-left corner.  They wrap (x mod 256, y mod 512), so
// x = 252 shows the sprite half off the left edge (side tunnel).
//
// Art faces RIGHT; spr_orient turns it (both layers):  {transpose, flip_y, flip_x}
//   right = 3'b000   left = 3'b001   down = 3'b100   up = 3'b110
//
// hit / rgb are valid 2 clocks after gx / gy (same as tile_renderer).
module sprite_renderer #(
    parameter int NUM_SPRITES = 5,
    parameter logic [2:0] EYE_RGB = 3'b111
) (
    input  logic                        clk_pix,
    input  logic [            7:0]      gx,             // from screen_scaler
    input  logic [            8:0]      gy,
    input  logic                        on,
    input  logic [NUM_SPRITES-1:0]      spr_en,
    input  logic [NUM_SPRITES-1:0][7:0] spr_x,
    input  logic [NUM_SPRITES-1:0][8:0] spr_y,
    input  logic [NUM_SPRITES-1:0][5:0] spr_tile,       // global tile ID of the main layer
    input  logic [NUM_SPRITES-1:0][2:0] spr_orient,
    input  logic [NUM_SPRITES-1:0][2:0] spr_rgb,        // color of the main layer
    input  logic [NUM_SPRITES-1:0]      spr_eyes_en,
    input  logic [NUM_SPRITES-1:0][5:0] spr_eyes_tile,
    output logic                        hit,            // a sprite covers this pixel
    output logic [            2:0]      rgb             // its color (valid when hit)
);
  logic [NUM_SPRITES-1:0] body, eyes;  // +2: this sprite's layers have a pixel here

  for (genvar i = 0; i < NUM_SPRITES; i++) begin : g_spr
    sprite_slot u_slot (
        .clk_pix  (clk_pix),
        .gx       (gx),
        .gy       (gy),
        .on       (on),
        .en       (spr_en[i]),
        .sx       (spr_x[i]),
        .sy       (spr_y[i]),
        .tile     (spr_tile[i]),
        .orient   (spr_orient[i]),
        .eyes_en  (spr_eyes_en[i]),
        .eyes_tile(spr_eyes_tile[i]),
        .body     (body[i]),
        .eyes     (eyes[i])
    );
  end

  // lowest-numbered sprite with a pixel here wins; eyes on top of the body
  always_comb begin
    hit = 1'b0;
    rgb = 3'b000;
    for (int i = NUM_SPRITES - 1; i >= 0; i--) begin
      if (eyes[i]) begin
        hit = 1'b1;
        rgb = EYE_RGB;
      end else if (body[i]) begin
        hit = 1'b1;
        rgb = spr_rgb[i];
      end
    end
  end
endmodule

// One sprite: hit test + its own art_rom copies (so every sprite can be looked
// up in the same clock).  body / eyes are valid 2 clocks after gx / gy.
module sprite_slot (
    input  logic       clk_pix,
    input  logic [7:0] gx,
    input  logic [8:0] gy,
    input  logic       on,
    input  logic       en,
    input  logic [7:0] sx,
    input  logic [8:0] sy,
    input  logic [5:0] tile,
    input  logic [2:0] orient,
    input  logic       eyes_en,
    input  logic [5:0] eyes_tile,
    output logic       body,
    output logic       eyes
);
  // ---- +0: is the pixel inside this sprite, and which art pixel is it? ----
  logic [7:0] dx;
  logic [8:0] dy;
  logic       in_spr;
  logic [2:0] row0, col0, row, col;

  assign dx     = gx - sx;  // wraps, see sprite_renderer header
  assign dy     = gy - sy;
  assign in_spr = on && en && (dx < 8'd8) && (dy < 9'd8);

  // orientation: transpose first, then flips
  assign row0   = orient[2] ? dx[2:0] : dy[2:0];
  assign col0   = orient[2] ? dy[2:0] : dx[2:0];
  assign row    = orient[1] ? ~row0 : row0;
  assign col    = orient[0] ? ~col0 : col0;

  // ---- +1: art bytes back ----
  logic [7:0] body_bits, eyes_bits;
  art_rom u_body (
      .clk_pix(clk_pix),
      .id(tile),
      .row(row),
      .bits(body_bits)
  );
  art_rom u_eyes (
      .clk_pix(clk_pix),
      .id(eyes_tile),
      .row(row),
      .bits(eyes_bits)
  );

  logic in_spr1, eyes_en1;
  logic [2:0] col1;
  always_ff @(posedge clk_pix) begin
    in_spr1  <= in_spr;
    eyes_en1 <= eyes_en;
    col1     <= col;
  end

  // ---- +2: registered so sprites line up with tile_renderer ----
  always_ff @(posedge clk_pix) begin
    body <= in_spr1 && body_bits[3'd7-col1];
    eyes <= in_spr1 && eyes_en1 && eyes_bits[3'd7-col1];
  end
endmodule
