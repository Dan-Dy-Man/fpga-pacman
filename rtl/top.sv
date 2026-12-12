// Joey
// change if needed I just included everything that I think 
// would be used, everything from the proposal
module top (
    input logic clk12,  // 12 MHz crystal on pin 35 -> video PLL - Angel
    output logic vga_hsync,
    vga_vsync,  // video
    output logic [2:0] vga_rgb,
    input logic nes_data,  // controls, replacing the joystick since we using nes now
    output logic nes_latch,
    nes_clock,
    output logic audio_l,
    audio_r,  // audio: left and right (same mono signal) // audio
    output logic [2:0] led  // for the lives
);

  // Input from NES Controller - Daniel
  logic clk48;
  SB_HFOSC #(
      .CLKHF_DIV("0b00")
  ) u_hfosc (
      .CLKHFPU(1'b1),
      .CLKHFEN(1'b1),
      .CLKHF  (clk48)
  );

  logic [7:0] nes_btn;
  logic [1:0] dir_req;
  logic       dir_valid;
  logic       start_pressed;

  nes_controller u_nes (
      .clk(clk48),
      .nes_data(nes_data),
      .nes_latch(nes_latch),
      .nes_clock(nes_clock),
      .btn(nes_btn)
  );

  joystick u_joystick (
      .clk(clk48),
      .up(nes_btn[3]),
      .down(nes_btn[2]),
      .left(nes_btn[1]),
      .right(nes_btn[0]),
      .dir_req(dir_req),
      .dir_valid(dir_valid)
  );

  assign start_pressed = nes_btn[4];  // This is the start button now that we have a NES controller - Daniel

  // Hook these to game_fsm once it's finished TODO David.
  // TODO PLEASE they are literally place holders at 0 David.
  logic ev_death_sig, ev_eat_ghost_sig, ev_win_sig, power_pellet_sig, start_screen_sig;
  assign ev_death_sig     = 1'b0;  // u_game.ev_death
  assign ev_eat_ghost_sig = 1'b0;  // u_game.ev_eat_ghost
  assign ev_win_sig       = 1'b0;  // u_game.ev_win
  assign power_pellet_sig = 1'b0;  //  while in power-pellet state
  assign start_screen_sig = 1'b0;  //  when on Start screen 

  logic [19:0] snd_freq;
  logic [ 5:0] snd_vol;
  logic game_go, snd_busy;

  sound_seq u_snd (
      .clk(clk48),
      .btn(nes_btn),
      .ev_death(ev_death_sig),
      .ev_eat_ghost(ev_eat_ghost_sig),
      .ev_win(ev_win_sig),
      .power_pellet(power_pellet_sig),
      .start_screen(start_screen_sig),
      .freq_word(snd_freq),
      .volume(snd_vol),
      .game_go(game_go),
      .busy(snd_busy)
  );

  logic sample_tick, audio_pwm;
  logic [7:0] v0;

  wave_voice u_v0 (
      .clk(clk48),
      .tick(sample_tick),
      .freq_word(snd_freq),
      .volume(snd_vol),
      .out(v0)
  );


  logic [7:0] vol_x15, dc_offset, sample8;
  assign vol_x15   = {snd_vol, 4'd0} - {4'd0, snd_vol};
  assign dc_offset = {1'b0, vol_x15[7:1]};
  assign sample8   = 8'd128 + v0 - dc_offset;

  pwm_dac #(
      .W(8)
  ) u_dac (
      .clk(clk48),
      .sample(sample8),
      .sample_tick(sample_tick),
      .pwm_out(audio_pwm)
  );
  assign audio_l = audio_pwm;
  assign audio_r = audio_pwm;

  // ---------------- Video - Angel ----------------
  // pixel clock (25.125 MHz from the 12 MHz crystal) + video reset
  logic clk_pix, pix_locked, pix_rst;
  pix_clock u_pix (
      .clk12_pad(clk12),
      .clk_pix(clk_pix),
      .locked (pix_locked),
      .rst    (pix_rst)
  );

  // maze_map (David) - runs on clk_pix so the video can read it.
  // Game port (q_*, clear_*, restore) tied off until movement / game_fsm use it.
  logic [4:0] maze_tile_x;
  logic [5:0] maze_tile_y;
  logic [7:0] maze_tile_idx;
  maze_map u_maze (
      .clk(clk_pix),
      .tile_x(maze_tile_x), .tile_y(maze_tile_y), .tile_idx(maze_tile_idx),
      .q_x(5'd0), .q_y(5'd0), .q_tile(), .q_wall(), .q_door(), .q_pellet(), .q_power(),
      .clear_en(1'b0), .clear_x(5'd0), .clear_y(5'd0),
      .restore(1'b0), .busy(), .pellets_left(), .all_clear()
  );

  // sprites: TEMPORARY until game logic exists - Pac-Man parked at maze (13,23).
  // Joey / David: replace these assigns with the real Pac-Man and ghost positions.
  logic [4:0]      spr_en;
  logic [4:0][7:0] spr_x;
  logic [4:0][8:0] spr_y;
  logic [4:0][5:0] spr_tile, spr_eyes_tile;
  logic [4:0][2:0] spr_orient, spr_rgb;
  logic [4:0]      spr_eyes_en;
  assign spr_en        = 5'b00001;
  assign spr_x         = {4'b0, 8'd104};       // 8 * 13
  assign spr_y         = {4'b0, 9'd208};       // 8 * (23 + 3)
  assign spr_tile      = {4'b0, 6'h10};        // Pac-Man, mouth open
  assign spr_orient    = '0;
  assign spr_rgb       = {{4{3'b000}}, 3'b110};  // yellow
  assign spr_eyes_en   = '0;
  assign spr_eyes_tile = '0;

  logic frame_start;
  video_top u_video (
      .clk_pix      (clk_pix),
      .rst          (pix_rst),
      .maze_tile_x  (maze_tile_x),
      .maze_tile_y  (maze_tile_y),
      .maze_tile_idx(maze_tile_idx),
      .spr_en       (spr_en),
      .spr_x        (spr_x),
      .spr_y        (spr_y),
      .spr_tile     (spr_tile),
      .spr_orient   (spr_orient),
      .spr_rgb      (spr_rgb),
      .spr_eyes_en  (spr_eyes_en),
      .spr_eyes_tile(spr_eyes_tile),
      .wall_rgb     (3'b001),
      .frame_start  (frame_start),
      .vga_hsync    (vga_hsync),
      .vga_vsync    (vga_vsync),
      .vga_rgb      (vga_rgb),
      .vga_active   ()
  );
  // ---------------- end Video - Angel ----------------

endmodule