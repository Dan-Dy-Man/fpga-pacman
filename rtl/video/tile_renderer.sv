// Angel
// Tile renderer for the 28x36 tile screen, no frame buffer
module tile_renderer #(
    parameter logic [2:0] DOT_RGB   = 3'b110,
    parameter logic [2:0] DOOR_RGB  = 3'b101,
    parameter logic [2:0] TEXT_RGB  = 3'b111,
    parameter logic [2:0] FRUIT_RGB = 3'b100,
    parameter logic [2:0] OTHER_RGB = 3'b110
) (
    input  logic       clk_pix,
    input  logic [7:0] gx,
    input  logic [8:0] gy,
    input  logic       on,
    output logic [4:0] tile_x,
    output logic [5:0] tile_y,
    input  logic [7:0] tile_idx,
    input  logic [2:0] wall_rgb,
    output logic [2:0] rgb
);
  assign tile_x = gx[7:3];
  assign tile_y = gy[8:3];

  logic [2:0] row1, col1;
  logic on1;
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
  assign px  = bits2[3'd7-col2];
  assign rgb = (on2 && px) ? tile_color(id2) : 3'b000;
endmodule
