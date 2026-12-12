// Angel - testbench for the whole video section (rtl/video/video_top.sv)
//
//   apio sim tb/video_tb.sv
//
// Uses the REAL pieces that exist already:
//   * David's rtl/game/maze_map.sv (render port), which reads rtl/game/maze.hex
//   * Joey's art in assets/*.hex
// and PLACEHOLDERS (bottom of this file) for what is not written yet:
//   * hud_placeholder  - puts text tiles in the rows above / below the maze
//                        (score area), the way game state could do it
//   * game_placeholder - moves 5 sprites around: Pac-Man, two ghosts, one
//                        frightened ghost going through the side tunnel, one
//                        pair of "eaten" eyes.  Updated at frame_start.
// The testbench also "eats" two pellets through maze_map's clear port.
//
// What it checks, for FRAMES frames:
//   * VGA timing on the output pins (800 clocks per line, 96-clock hsync,
//     525 lines per frame, 2-line vsync)
//   * vga_rgb is black whenever the beam is outside the picture
//   * EVERY visible pixel matches a reference model written independently in
//     this testbench (1.5x scaling, tiles, palette, sprites, eyes, priority,
//     orientation, tunnel wrap)
// Each frame is also saved as a picture: _build/video_tb_frame_<n>.ppm
// (or ./video_tb_frame_<n>.ppm if there is no _build folder).
// Open .ppm files with GIMP, IrfanView, Preview (Mac), or convert with
//   python3 -c "from PIL import Image; Image.open('f.ppm').save('f.png')"
//
// Run from the project root (the .hex files are loaded by relative path).
`timescale 1ns / 1ps

module video_tb;
  parameter int FRAMES = 2;  // more frames = longer run (each frame is about 6 s)
  localparam MAZE_FILE = "rtl/game/maze.hex";  // must be the file maze_map.sv reads
  localparam int NS = 5;

  // screen placement, written out here on purpose (not taken from the RTL)
  localparam int X0 = 152, Y0 = 24, OUT_W = 336, OUT_H = 432;

  logic clk = 1'b0;
  logic rst = 1'b1;
  always #19.9 clk = ~clk;  // 25.125 MHz

  // ---------------- maze (David's real module) ----------------
  logic [4:0] tile_x;
  logic [5:0] tile_y;
  logic [7:0] maze_idx, tile_idx;
  logic clear_en = 1'b0;
  logic [4:0] clear_x = 5'd0, clear_y = 5'd0;
  logic maze_busy;

  maze_map u_maze (
      .clk(clk),
      .tile_x(tile_x),
      .tile_y(tile_y),
      .tile_idx(maze_idx),
      .q_x(5'd0),
      .q_y(5'd0),
      .q_tile(),
      .q_wall(),
      .q_door(),
      .q_pellet(),
      .q_power(),
      .clear_en(clear_en),
      .clear_x(clear_x),
      .clear_y(clear_y),
      .restore(1'b0),
      .busy(maze_busy),
      .pellets_left(),
      .all_clear()
  );

  hud_placeholder u_hud (
      .clk(clk),
      .tile_x(tile_x),
      .tile_y(tile_y),
      .maze_idx(maze_idx),
      .tile_idx(tile_idx)
  );

  // ---------------- sprites ----------------
  logic frame_start;
  logic [NS-1:0] spr_en, spr_eyes_en;
  logic [NS-1:0][7:0] spr_x;
  logic [NS-1:0][8:0] spr_y;
  logic [NS-1:0][5:0] spr_tile, spr_eyes_tile;
  logic [NS-1:0][2:0] spr_orient, spr_rgb;
  logic [2:0] wall_rgb;

  game_placeholder u_game (
      .clk(clk),
      .rst(rst),
      .frame_start(frame_start),
      .spr_en(spr_en),
      .spr_x(spr_x),
      .spr_y(spr_y),
      .spr_tile(spr_tile),
      .spr_orient(spr_orient),
      .spr_rgb(spr_rgb),
      .spr_eyes_en(spr_eyes_en),
      .spr_eyes_tile(spr_eyes_tile),
      .wall_rgb(wall_rgb)
  );

  // ---------------- the video section ----------------
  logic vga_hsync, vga_vsync, vga_active;
  logic [2:0] vga_rgb;

  video_top #(
      .NUM_SPRITES(NS)
  ) dut (
      .clk_pix(clk),
      .rst(rst),
      .maze_tile_x(tile_x),
      .maze_tile_y(tile_y),
      .maze_tile_idx(tile_idx),
      .spr_en(spr_en),
      .spr_x(spr_x),
      .spr_y(spr_y),
      .spr_tile(spr_tile),
      .spr_orient(spr_orient),
      .spr_rgb(spr_rgb),
      .spr_eyes_en(spr_eyes_en),
      .spr_eyes_tile(spr_eyes_tile),
      .wall_rgb(wall_rgb),
      .frame_start(frame_start),
      .vga_hsync(vga_hsync),
      .vga_vsync(vga_vsync),
      .vga_rgb(vga_rgb),
      .vga_active(vga_active)
  );

  // ---------------- reference model ----------------
  // The testbench's own copies of the art and the maze, used to work out what
  // every pixel SHOULD be, independently of the RTL pipeline.
  logic [7:0] ref_art  [0:511];
  logic [7:0] ref_maze [0:867];
  bit         ref_eaten[0:867];
  initial begin
    for (int i = 0; i < 512; i++) ref_art[i] = 8'h00;
    $readmemh("assets/maze_tiles.hex", ref_art, 'h00 * 8, 'h0E * 8 - 1);
    $readmemh("assets/pacman_sprites.hex", ref_art, 'h0E * 8, 'h15 * 8 - 1);
    $readmemh("assets/ghost_sprites.hex", ref_art, 'h15 * 8, 'h1D * 8 - 1);
    $readmemh("assets/font_tiles.hex", ref_art, 'h1D * 8, 'h36 * 8 - 1);
    $readmemh("assets/cherry_sprite.hex", ref_art, 'h36 * 8, 'h37 * 8 - 1);
    $readmemh(MAZE_FILE, ref_maze);
  end

  function automatic bit art_bit(input int id, input int row, input int col);
    logic [7:0] b;
    b = ref_art[(id%64)*8+row];
    return b[7-col];
  endfunction

  function automatic logic [2:0] ref_tile_color(input int id);
    if (id == 0 || id >= 'h40) return 3'b000;
    if (id <= 'h02) return 3'b111;  // pellets
    if (id == 'h03) return 3'b101;  // door
    if (id <= 'h0D) return wall_rgb;  // walls
    if (id >= 'h1D && id <= 'h35) return 3'b111;  // text
    if (id == 'h36) return 3'b100;  // cherry
    return 3'b110;
  endfunction

  function automatic logic [2:0] expected_rgb(input int px, input int py);
    int gx, gy, dx, dy, r, c, mr, id;
    logic [2:0] o;
    if (px < X0 || px >= X0 + OUT_W || py < Y0 || py >= Y0 + OUT_H) return 3'b000;
    gx = (px - X0) * 2 / 3;  // 1.5x scaling
    gy = (py - Y0) * 2 / 3;
    // sprites: lowest index wins, eyes on top of the body
    for (int i = 0; i < NS; i++) begin
      if (spr_en[i]) begin
        dx = (gx - spr_x[i]) & 255;  // coordinates wrap
        dy = (gy - spr_y[i]) & 511;
        if (dx < 8 && dy < 8) begin
          o = spr_orient[i];  // {transpose, flip_y, flip_x}
          r = o[2] ? dx : dy;
          c = o[2] ? dy : dx;
          if (o[1]) r = 7 - r;
          if (o[0]) c = 7 - c;
          if (spr_eyes_en[i] && art_bit(spr_eyes_tile[i], r, c)) return 3'b111;
          if (art_bit(spr_tile[i], r, c)) return spr_rgb[i];
        end
      end
    end
    // tiles: HUD text in screen rows 0-2 and 34-35, maze in rows 3-33
    r = gy / 8;
    c = gx / 8;
    if (u_hud.is_hud_row(r)) id = u_hud.text[r*28+c];
    else begin
      mr = r - 3;
      id = ref_eaten[mr*28+c] ? 0 : ref_maze[mr*28+c];
    end
    if (!art_bit(id, gy % 8, gx % 8)) return 3'b000;
    return ref_tile_color(id);
  endfunction

  // ---------------- checking ----------------
  int errors = 0, pixel_checks = 0, frames_done = 0;
  int px = 0, py = 0;
  int clk_since_hs = 0, hs_low = 0, lines = 0, vs_low = 0;
  bit seen_hs = 0, seen_vs = 0;
  logic prev_hs = 1, prev_vs = 1, prev_act = 0;
  logic [2:0] frame_buf[0:640*480-1];

  task automatic fail(input string what);
    errors++;
    if (errors <= 15) $display("  ERROR (frame %0d, x=%0d y=%0d): %s", frames_done, px, py, what);
  endtask

  task automatic save_frame(input int n);
    int fd;
    string name;
    name = $sformatf("_build/video_tb_frame_%0d.ppm", n);
    fd   = $fopen(name, "w");
    if (fd == 0) begin
      name = $sformatf("video_tb_frame_%0d.ppm", n);
      fd   = $fopen(name, "w");
    end
    if (fd == 0) begin
      $display("  (could not write a picture file)");
    end else begin
      $fwrite(fd, "P3\n640 480\n1\n");  // plain-text PPM, each color 0 or 1
      for (int i = 0; i < 640 * 480; i++)
      $fwrite(fd, "%0d %0d %0d\n", frame_buf[i][2], frame_buf[i][1], frame_buf[i][0]);
      $fclose(fd);
      $display("  frame %0d saved to %s", n, name);
    end
  endtask

  // sample half a clock after the outputs change
  always @(negedge clk) begin
    if (!rst) begin
      clk_since_hs++;
      if (!vga_hsync) hs_low++;
      if (!vga_vsync) vs_low++;

      if (!vga_active && vga_rgb !== 3'b000) fail("color is not black outside the picture");

      if (vga_active) begin
        if (px < 640 && py < 480) begin
          frame_buf[py*640+px] = vga_rgb;
          pixel_checks++;
          if (vga_rgb !== expected_rgb(px, py))
            fail($sformatf("pixel is %b, expected %b", vga_rgb, expected_rgb(px, py)));
        end
        px++;
      end
      if (prev_act && !vga_active) begin  // end of a visible line
        if (px != 640) fail($sformatf("line had %0d pixels", px));
        px = 0;
        py++;
      end

      if (prev_hs && !vga_hsync) begin
        if (seen_hs && clk_since_hs != 800) fail($sformatf("line was %0d clocks", clk_since_hs));
        seen_hs = 1;
        clk_since_hs = 0;
        lines++;
      end
      if (!prev_hs && vga_hsync) begin
        if (hs_low != 96) fail($sformatf("hsync was %0d clocks", hs_low));
        hs_low = 0;
      end

      if (prev_vs && !vga_vsync) begin  // a frame has been drawn
        if (seen_vs && lines != 525) fail($sformatf("frame was %0d lines", lines));
        if (py != 480) fail($sformatf("frame had %0d visible lines", py));
        save_frame(frames_done);
        frames_done++;
        seen_vs = 1;
        lines = 0;
        py = 0;
      end
      if (!prev_vs && vga_vsync) begin
        if (vs_low != 1600) fail($sformatf("vsync was %0d clocks", vs_low));
        vs_low = 0;
      end

      prev_hs  = vga_hsync;
      prev_vs  = vga_vsync;
      prev_act = vga_active;
    end
  end

  // eat one pellet through maze_map's game port (one clock pulse), and
  // remember it in the reference model
  task automatic eat(input int mx, input int my);
    @(negedge clk);
    clear_x  = 5'(mx);
    clear_y  = 5'(my);
    clear_en = 1'b1;
    @(negedge clk);
    clear_en = 1'b0;
    ref_eaten[my*28+mx] = 1'b1;
  endtask

  // ---------------- run ----------------
  initial begin
    // small waveform: the first 4 lines only (a whole frame would be huge)
    $dumpvars(1, video_tb.clk, video_tb.rst, video_tb.vga_hsync, video_tb.vga_vsync,
              video_tb.vga_rgb, video_tb.vga_active, video_tb.tile_x, video_tb.tile_y,
              video_tb.tile_idx);
    $display("==== video_tb ====");

    // files loaded?  (fails if the sim is not run from the project root)
    #1;
    if (ref_art['h04*8+2] !== 8'hFF || ref_maze[0] === 8'bx) begin
      $display("  FAIL: could not read assets/*.hex or %s - run from the project root", MAZE_FILE);
      $finish;
    end

    repeat (5) @(posedge clk);
    @(negedge clk) rst = 1'b0;
    wait (!maze_busy);
    eat(2, 5);  // two pellets in maze row 5
    eat(3, 5);
    wait (dut.y == 10'd4);
    $dumpoff;

    wait (frames_done == FRAMES);
    $display("");
    $display("  frames: %0d   pixels compared: %0d   errors: %0d", frames_done, pixel_checks,
             errors);
    if (errors == 0) $display("  PASS");
    else $display("  FAIL");
    $display("==================");
    $finish;
  end

  initial begin
    #((FRAMES + 2) * 17_000_000);
    $display("  FAIL: timeout - no frames came out");
    $finish;
  end
endmodule


// ============================================================================
// PLACEHOLDER for the score / text rows.  maze_map only knows the maze (screen
// rows 3-33) and returns 0 above and below it.  This puts font tiles in rows
// 0-2 and 34-35 instead, with the same 1-clock latency, so the video sees one
// tile map.  Real game state could do the same with live score digits.
// ============================================================================
module hud_placeholder (
    input  logic       clk,
    input  logic [4:0] tile_x,
    input  logic [5:0] tile_y,
    input  logic [7:0] maze_idx,  // from maze_map (already 1 clock late)
    output logic [7:0] tile_idx   // to video_top
);
  logic [7:0] text[0:36*28-1];

  function automatic bit is_hud_row(input int r);
    return (r < 3) || (r >= 34);
  endfunction

  // font tile ID for a character (Joey's font_tiles: 0-9, A C D E G H M P R S T U V Y !)
  function automatic logic [7:0] font_id(input byte ch);
    case (ch)
      "0", "O": font_id = 8'h1D;
      "1": font_id = 8'h1E;
      "2": font_id = 8'h1F;
      "3": font_id = 8'h20;
      "4": font_id = 8'h21;
      "5": font_id = 8'h22;
      "6": font_id = 8'h23;
      "7": font_id = 8'h24;
      "8": font_id = 8'h25;
      "9": font_id = 8'h26;
      "A": font_id = 8'h27;
      "C": font_id = 8'h28;
      "D": font_id = 8'h29;
      "E": font_id = 8'h2A;
      "G": font_id = 8'h2B;
      "H": font_id = 8'h2C;
      "M": font_id = 8'h2D;
      "P": font_id = 8'h2E;
      "R": font_id = 8'h2F;
      "S": font_id = 8'h30;
      "T": font_id = 8'h31;
      "U": font_id = 8'h32;
      "V": font_id = 8'h33;
      "Y": font_id = 8'h34;
      "!": font_id = 8'h35;
      default: font_id = 8'h00;  // space
    endcase
  endfunction

  task automatic put(input int row, input int col, input string s);
    for (int i = 0; i < s.len(); i++) text[row*28+col+i] = font_id(s[i]);
  endtask

  initial begin
    for (int i = 0; i < 36 * 28; i++) text[i] = 8'h00;
    put(0, 3, "1UP");
    put(1, 2, "001230");
    put(0, 12, "SCORE");
    put(1, 12, "002600");
    put(34, 8, "PRESS START!");
    put(35, 2, "PAC TEST 0123456789");
  end

  logic [7:0] text_q;
  logic       hud_q;
  always_ff @(posedge clk) begin
    text_q <= text[tile_y*28+tile_x];
    hud_q  <= is_hud_row(tile_y);
  end
  assign tile_idx = hud_q ? text_q : maze_idx;
endmodule


// ============================================================================
// PLACEHOLDER for the game logic / game state.  No maze rules: sprites just
// follow fixed rectangles along corridors, 1 game pixel per frame, updated at
// frame_start (during vblank, like real game logic should).
// Sprite (x, y) for maze tile (c, r) = (8*c, 8*(r+3)) - the maze starts at
// screen tile row 3.
//   0  Pac-Man   tiles 0E/0F/10 (mouth), yellow, turned by spr_orient
//   1  ghost     red,     body 15/16 + eyes 19-1C by direction
//   2  ghost     magenta  (same)
//   3  ghost     frightened (17/18, blue/white), moving left through the side
//                tunnel forever -> tests the screen edge and x wrap
//   4  eaten ghost: eyes only
// ============================================================================
module game_placeholder (
    input  logic            clk,
    input  logic            rst,
    input  logic            frame_start,
    output logic [4:0]      spr_en,
    output logic [4:0][7:0] spr_x,
    output logic [4:0][8:0] spr_y,
    output logic [4:0][5:0] spr_tile,
    output logic [4:0][2:0] spr_orient,
    output logic [4:0][2:0] spr_rgb,
    output logic [4:0]      spr_eyes_en,
    output logic [4:0][5:0] spr_eyes_tile,
    output logic [2:0]      wall_rgb
);
  localparam logic [1:0] R = 2'd0, D = 2'd1, L = 2'd2, U = 2'd3;

  function automatic logic [7:0] tx(input int c);  // maze column -> x
    tx = c * 8;
  endfunction
  function automatic logic [8:0] ty(input int r);  // maze row -> y
    ty = (r + 3) * 8;
  endfunction

  // the rectangle each of sprites 0, 1, 2, 4 runs around (corners in maze tiles)
  function automatic logic [7:0] left_x(input int i);
    left_x = (i == 0) ? tx(1) : (i == 1) ? tx(21) : (i == 2) ? tx(6) : tx(1);
  endfunction
  function automatic logic [7:0] right_x(input int i);
    right_x = (i == 0) ? tx(6) : (i == 1) ? tx(26) : (i == 2) ? tx(21) : tx(12);
  endfunction
  function automatic logic [8:0] top_y(input int i);
    top_y = (i == 0) ? ty(1) : (i == 1) ? ty(1) : (i == 2) ? ty(5) : ty(26);
  endfunction
  function automatic logic [8:0] bottom_y(input int i);
    bottom_y = (i == 0) ? ty(5) : (i == 1) ? ty(5) : (i == 2) ? ty(23) : ty(29);
  endfunction

  logic [7:0] sx[0:4];
  logic [8:0] sy[0:4];
  logic [1:0] dir[0:4];
  logic [7:0] fcount;

  always @(posedge clk) begin
    if (rst) begin
      fcount <= 8'd0;
      // start positions chosen so the first frames show every orientation
      sx[0]  <= tx(6);
      sy[0]  <= ty(3);
      dir[0] <= U;
      sx[1]  <= tx(26);
      sy[1]  <= ty(3);
      dir[1] <= D;
      sx[2]  <= tx(13);
      sy[2]  <= ty(23);
      dir[2] <= L;
      sx[3]  <= 8'd252;
      sy[3]  <= ty(14);
      dir[3] <= L;  // half in the left tunnel
      sx[4]  <= tx(4);
      sy[4]  <= ty(26);
      dir[4] <= R;
    end else if (frame_start) begin
      fcount <= fcount + 8'd1;
      for (int i = 0; i < 5; i++) begin
        if (i == 3) sx[i] <= sx[i] - 8'd1;  // wraps from 0 to 255
        // turn at the corners of the rectangle, otherwise move 1 pixel
        else if (dir[i] == R && sx[i] == right_x(i)) dir[i] <= D;
        else if (dir[i] == D && sy[i] == bottom_y(i)) dir[i] <= L;
        else if (dir[i] == L && sx[i] == left_x(i)) dir[i] <= U;
        else if (dir[i] == U && sy[i] == top_y(i)) dir[i] <= R;
        else begin
          case (dir[i])
            R: sx[i] <= sx[i] + 8'd1;
            L: sx[i] <= sx[i] - 8'd1;
            D: sy[i] <= sy[i] + 9'd1;
            default: sy[i] <= sy[i] - 9'd1;
          endcase
        end
      end
    end
  end

  assign wall_rgb = 3'b001;  // blue walls

  for (genvar i = 0; i < 5; i++) begin : g_out
    assign spr_en[i] = 1'b1;
    assign spr_x[i]  = sx[i];
    assign spr_y[i]  = sy[i];

    always @* begin
      spr_orient[i]    = 3'b000;
      spr_eyes_en[i]   = 1'b0;
      spr_eyes_tile[i] = 6'h19 + 6'(dir[i] == L) + 6'(dir[i] == U) * 2 + 6'(dir[i] == D) * 3;
      if (i == 0) begin  // Pac-Man: closed / half / wide / half ...
        case (fcount[3:2])
          2'd0: spr_tile[i] = 6'h0E;
          2'd2: spr_tile[i] = 6'h10;
          default: spr_tile[i] = 6'h0F;
        endcase
        spr_rgb[i] = 3'b110;  // yellow
        case (dir[i])  // art faces right
          R: spr_orient[i] = 3'b000;
          L: spr_orient[i] = 3'b001;
          D: spr_orient[i] = 3'b100;
          default: spr_orient[i] = 3'b110;
        endcase
      end else if (i == 3) begin  // frightened, flashing white every 8 frames
        spr_tile[i] = fcount[2] ? 6'h18 : 6'h17;
        spr_rgb[i]  = fcount[3] ? 3'b111 : 3'b001;
      end else if (i == 4) begin  // eaten: eyes only, drawn as the main layer
        spr_tile[i] = spr_eyes_tile[i];
        spr_rgb[i]  = 3'b111;
      end else begin  // normal ghost: body + eyes
        spr_tile[i]    = fcount[2] ? 6'h16 : 6'h15;
        spr_rgb[i]     = (i == 1) ? 3'b100 : 3'b101;  // red, magenta
        spr_eyes_en[i] = 1'b1;
      end
    end
  end
endmodule
