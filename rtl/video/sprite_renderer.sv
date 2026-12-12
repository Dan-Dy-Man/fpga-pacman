// Angel
// Hardware sprites drawn over the tiles, lowest number on top
module sprite_renderer #(
    parameter int NUM_SPRITES = 5,
    parameter logic [2:0] EYE_RGB = 3'b111
) (
    input  logic                        clk_pix,
    input  logic [            7:0]      gx,
    input  logic [            8:0]      gy,
    input  logic                        on,
    input  logic [NUM_SPRITES-1:0]      spr_en,
    input  logic [NUM_SPRITES-1:0][7:0] spr_x,
    input  logic [NUM_SPRITES-1:0][8:0] spr_y,
    input  logic [NUM_SPRITES-1:0][5:0] spr_tile,
    input  logic [NUM_SPRITES-1:0][2:0] spr_orient,
    input  logic [NUM_SPRITES-1:0][2:0] spr_rgb,
    input  logic [NUM_SPRITES-1:0]      spr_eyes_en,
    input  logic [NUM_SPRITES-1:0][5:0] spr_eyes_tile,
    output logic                        hit,
    output logic [            2:0]      rgb
);
  logic [NUM_SPRITES-1:0] body, eyes;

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

  // Priority, eyes over body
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

// One sprite: hit test and its own art ROM copies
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

  // Hit test and orientation
  logic [7:0] dx;
  logic [8:0] dy;
  logic       in_spr;
  logic [2:0] row0, col0, row, col;

  assign dx     = gx - sx;
  assign dy     = gy - sy;
  assign in_spr = on && en && (dx < 8'd8) && (dy < 9'd8);

  assign row0   = orient[2] ? dx[2:0] : dy[2:0];
  assign col0   = orient[2] ? dy[2:0] : dx[2:0];
  assign row    = orient[1] ? ~row0 : row0;
  assign col    = orient[0] ? ~col0 : col0;

  // Art lookup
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

  always_ff @(posedge clk_pix) begin
    body <= in_spr1 && body_bits[3'd7-col1];
    eyes <= in_spr1 && eyes_en1 && eyes_bits[3'd7-col1];
  end
endmodule
