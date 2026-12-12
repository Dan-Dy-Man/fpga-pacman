// Angel
// Video pipeline from scan timing to the VGA pins
module video_top #(
    parameter int NUM_SPRITES = 5
) (
    input logic clk_pix,
    input logic rst,

    output logic [4:0] maze_tile_x,
    output logic [5:0] maze_tile_y,
    input  logic [7:0] maze_tile_idx,

    input logic [NUM_SPRITES-1:0]      spr_en,
    input logic [NUM_SPRITES-1:0][7:0] spr_x,
    input logic [NUM_SPRITES-1:0][8:0] spr_y,
    input logic [NUM_SPRITES-1:0][5:0] spr_tile,
    input logic [NUM_SPRITES-1:0][2:0] spr_orient,
    input logic [NUM_SPRITES-1:0][2:0] spr_rgb,
    input logic [NUM_SPRITES-1:0]      spr_eyes_en,
    input logic [NUM_SPRITES-1:0][5:0] spr_eyes_tile,

    input logic [2:0] wall_rgb,

    output logic       frame_start,
    output logic       vga_hsync,
    output logic       vga_vsync,
    output logic [2:0] vga_rgb,
    output logic       vga_active
);

  // Scan position
  logic [9:0] x, y;
  logic hs0, vs0, act0;

  vga_timing u_timing (
      .clk_pix(clk_pix),
      .rst(rst),
      .hsync(hs0),
      .vsync(vs0),
      .active(act0),
      .x(x),
      .y(y),
      .frame_start(frame_start)
  );

  // Game pixel
  logic [7:0] gx;
  logic [8:0] gy;
  logic       on;
  screen_scaler u_scaler (
      .clk_pix(clk_pix),
      .x(x),
      .y(y),
      .gx(gx),
      .gy(gy),
      .on(on)
  );

  // Tiles and sprites
  logic [2:0] tile_rgb;
  tile_renderer u_tiles (
      .clk_pix(clk_pix),
      .gx(gx),
      .gy(gy),
      .on(on),
      .tile_x(maze_tile_x),
      .tile_y(maze_tile_y),
      .tile_idx(maze_tile_idx),
      .wall_rgb(wall_rgb),
      .rgb(tile_rgb)
  );

  logic       spr_hit;
  logic [2:0] spr_color;
  sprite_renderer #(
      .NUM_SPRITES(NUM_SPRITES)
  ) u_sprites (
      .clk_pix(clk_pix),
      .gx(gx),
      .gy(gy),
      .on(on),
      .spr_en(spr_en),
      .spr_x(spr_x),
      .spr_y(spr_y),
      .spr_tile(spr_tile),
      .spr_orient(spr_orient),
      .spr_rgb(spr_rgb),
      .spr_eyes_en(spr_eyes_en),
      .spr_eyes_tile(spr_eyes_tile),
      .hit(spr_hit),
      .rgb(spr_color)
  );

  // Sync delay to match the pixel pipeline
  logic [2:0] hs_d, vs_d, act_d;
  always_ff @(posedge clk_pix) begin
    if (rst) begin
      hs_d  <= 3'b111;
      vs_d  <= 3'b111;
      act_d <= 3'b000;
    end else begin
      hs_d  <= {hs_d[1:0], hs0};
      vs_d  <= {vs_d[1:0], vs0};
      act_d <= {act_d[1:0], act0};
    end
  end

  // Output registers, sprites over tiles
  always_ff @(posedge clk_pix) begin
    if (rst) begin
      vga_rgb    <= 3'b000;
      vga_hsync  <= 1'b1;
      vga_vsync  <= 1'b1;
      vga_active <= 1'b0;
    end else begin
      vga_rgb <= !act_d[2] ? 3'b000 : spr_hit ? spr_color : tile_rgb;
      vga_hsync <= hs_d[2];
      vga_vsync <= vs_d[2];
      vga_active <= act_d[2];
    end
  end
endmodule
