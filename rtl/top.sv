// Joey
// change if needed I just included everything that I think 
// would be used, everything from the proposal
module top (
    input logic clk,  // I don't need this no more angel, if you don't use it angel delete. - Daniel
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

endmodule
