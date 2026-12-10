// Angel
// video_top: the whole video section in one block.
//   vga_timing -> screen_scaler -> tile_renderer (reads maze_map)
//                               -> sprite_renderer
//                               -> color mux -> VGA pins
//
// Screen: David's 28 x 36 tile layout (224 x 288 game pixels) drawn at 1.5x
// = 336 x 432, centered in 640 x 480.  Outside it the monitor shows black.
//
// Everything is on clk_pix (25.125 MHz).  Anything driving the inputs below
// from another clock (e.g. 48 MHz) needs synchronizing first.  Change sprite
// inputs only during vertical blank (after frame_start) so a sprite is never
// drawn half in its old place and half in its new one.
//
// Latency from the scan position to the pins: 4 clocks, the syncs are delayed
// by the same amount so the picture is not shifted.
module video_top #(
    parameter int NUM_SPRITES = 5
) (
    input logic clk_pix,
    input logic rst,

    // ---- to / from David's maze_map render port ----
    output logic [4:0] maze_tile_x,    // screen tile column 0..27
    output logic [5:0] maze_tile_y,    // screen tile row    0..35
    input  logic [7:0] maze_tile_idx,  // 1 clock after maze_tile_x / maze_tile_y

    // ---- sprites (see sprite_renderer.sv) ----
    input logic [    NUM_SPRITES-1:0] spr_en,
    input logic [NUM_SPRITES-1:0][7:0] spr_x,          // top-left, game pixels 0..223
    input logic [NUM_SPRITES-1:0][8:0] spr_y,          //                       0..287
    input logic [NUM_SPRITES-1:0][5:0] spr_tile,       // global tile ID
    input logic [NUM_SPRITES-1:0][2:0] spr_orient,     // {transpose, flip_y, flip_x}
    input logic [NUM_SPRITES-1:0][2:0] spr_rgb,
    input logic [    NUM_SPRITES-1:0] spr_eyes_en,
    input logic [NUM_SPRITES-1:0][5:0] spr_eyes_tile,

    input logic [2:0] wall_rgb,  // maze wall color (can flash at level end)

    // ---- outputs ----
    output logic       frame_start,  // 1-clock pulse, start of vblank, 60 Hz
    output logic       vga_hsync,
    output logic       vga_vsync,
    output logic [2:0] vga_rgb,
    output logic       vga_active    // 1 while drawing visible pixels (for testbenches)
);
  // ---- clock 0: scan position ----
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

  // ---- clock 1: game pixel ----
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

  // ---- clocks 2-3: tiles and sprites ----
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

  // syncs travel through the same 3 clocks as the pixels
  // (cleared by reset, so nothing left over from reset reaches the pins)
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

  // ---- clock 4: output registers, sprites on top of tiles ----
  always_ff @(posedge clk_pix) begin
    if (rst) begin
      vga_rgb    <= 3'b000;
      vga_hsync  <= 1'b1;
      vga_vsync  <= 1'b1;
      vga_active <= 1'b0;
    end else begin
      vga_rgb    <= !act_d[2] ? 3'b000 : spr_hit ? spr_color : tile_rgb;  // black outside the picture
      vga_hsync  <= hs_d[2];
      vga_vsync  <= vs_d[2];
      vga_active <= act_d[2];
    end
  end
endmodule
