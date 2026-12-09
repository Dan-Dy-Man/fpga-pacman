// Angel
// Angel
// Sprite renderer: NUM_SPRITES hardware sprites drawn on top of the tiles.
//
// Each sprite is 16x16 game pixels (32x32 on the monitor), 2 bits per pixel:
//   0 = transparent, 1 = the sprite's own color (spr_rgb), 2 = white, 3 = eye blue
// Sprite 0 is drawn on top of sprite 1, 1 on top of 2, and so on.
//
// Coordinates are game pixels (320x240): spr_x/spr_y = top-left corner.
// They wrap (x mod 512, y mod 256), so x = 508 shows a sprite partly off the
// left edge, which is what the side tunnel needs.
//
// Art faces RIGHT; spr_orient turns it:  {transpose, flip_y, flip_x}
//   right = 3'b000   left = 3'b001   down = 3'b100   up = 3'b110
//
// Sprite image file (Joey's art): one value 0..3 per line, address =
//   {frame[3:0], row[3:0], col[3:0]}  -> 256 lines per image, 16 images.
//
// Output is valid 2 clocks after x / y (same as tile_renderer).
/* verilator lint_off UNUSEDSIGNAL */
module sprite_renderer #(
    parameter SPRITE_FILE = "",       // e.g. "assets/sprites.hex"
    parameter int NUM_SPRITES = 5,
    parameter logic [2:0] WHITE_RGB = 3'b111,
    parameter logic [2:0] EYE_RGB = 3'b001
) (
    input  logic                             clk_pix,
    input  logic [                      9:0] x,           // from vga_timing
    input  logic [                      9:0] y,
    input  logic [          NUM_SPRITES-1:0] spr_en,
    input  logic [NUM_SPRITES-1:0][8:0] spr_x,
    input  logic [NUM_SPRITES-1:0][7:0] spr_y,
    input  logic [NUM_SPRITES-1:0][3:0] spr_frame,   // which image 0..15
    input  logic [NUM_SPRITES-1:0][2:0] spr_orient,
    input  logic [NUM_SPRITES-1:0][2:0] spr_rgb,     // color of the "1" pixels
    output logic                             hit,         // a sprite covers this pixel
    output logic [                      2:0] rgb          // its color (valid when hit)
);
  // ---- clock 1: game pixel being drawn ----
  logic [8:0] gx1;
  logic [7:0] gy1;
  always_ff @(posedge clk_pix) begin
    gx1 <= x[9:1];
    gy1 <= y[8:1];
  end

  // ---- clock 2: each sprite's pixel ----
  logic [NUM_SPRITES-1:0][1:0] spix;
  for (genvar i = 0; i < NUM_SPRITES; i++) begin : g_spr
    sprite_slot #(
        .SPRITE_FILE(SPRITE_FILE)
    ) u_slot (
        .clk_pix(clk_pix),
        .gx(gx1),
        .gy(gy1),
        .en(spr_en[i]),
        .sx(spr_x[i]),
        .sy(spr_y[i]),
        .frame(spr_frame[i]),
        .orient(spr_orient[i]),
        .pix(spix[i])
    );
  end

  // x[0], y[0]: each game pixel is 2x2 VGA pixels.  y[9]: only in blanking.
  logic unused_ok;
  assign unused_ok = &{1'b0, x[0], y[0], y[9]};

  // lowest-numbered sprite with a non-transparent pixel wins
  always_comb begin
    hit = 1'b0;
    rgb = 3'b000;
    for (int i = NUM_SPRITES - 1; i >= 0; i--) begin
      if (spix[i] != 2'd0) begin
        hit = 1'b1;
        case (spix[i])
          2'd1:    rgb = spr_rgb[i];
          2'd2:    rgb = WHITE_RGB;
          default: rgb = EYE_RGB;
        endcase
      end
    end
  end
endmodule

/* verilator lint_on UNUSEDSIGNAL */

// One sprite: hit test + its own copy of the image ROM (so every sprite can
// be looked up in the same clock).  pix is valid 1 clock after gx / gy.
module sprite_slot #(
    parameter SPRITE_FILE = ""
) (
    input  logic       clk_pix,
    input  logic [8:0] gx,
    input  logic [7:0] gy,
    input  logic       en,
    input  logic [8:0] sx,
    input  logic [7:0] sy,
    input  logic [3:0] frame,
    input  logic [2:0] orient,
    output logic [1:0] pix
);
  logic [8:0] dx;
  logic [7:0] dy;
  logic hit, hit_q;
  logic [3:0] row0, col0, row, col;

  assign dx   = gx - sx;  // wraps, see header
  assign dy   = gy - sy;
  assign hit  = en && (dx < 9'd16) && (dy < 8'd16);

  // orientation: transpose first, then flips
  assign row0 = orient[2] ? dx[3:0] : dy[3:0];
  assign col0 = orient[2] ? dy[3:0] : dx[3:0];
  assign row  = orient[1] ? ~row0 : row0;
  assign col  = orient[0] ? ~col0 : col0;

  logic [1:0] rom[0:4095];
  initial if (SPRITE_FILE != "") $readmemh(SPRITE_FILE, rom);

  logic [1:0] rom_q;
  always_ff @(posedge clk_pix) begin
    rom_q <= rom[{frame, row, col}];
    hit_q <= hit;
  end
  assign pix = hit_q ? rom_q : 2'd0;
endmodule
