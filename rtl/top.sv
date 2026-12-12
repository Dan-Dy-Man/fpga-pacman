// merged top.sv with full integration: video + movement + game_fsm + sound + input
module top (
    output logic       vga_hsync,
    output logic       vga_vsync,
    output logic [2:0] vga_rgb,
    input  logic       nes_data,
    output logic       nes_latch,
    output logic       nes_clock,
    output logic       audio_l,
    output logic       audio_r,
    output logic [2:0] led
);

  // clocks used
  logic clk48;
  SB_HFOSC #(
      .CLKHF_DIV("0b00")
  ) u_hfosc (
      .CLKHFPU(1'b1),
      .CLKHFEN(1'b1),
      .CLKHF  (clk48)
  );

  logic clk_pix, pix_locked, pix_rst;
  pix_clock u_pix (
      .clk48  (clk48),
      .clk_pix(clk_pix),
      .locked (pix_locked),
      .rst    (pix_rst)
  );

  // Controller + sound
  logic [7:0] nes_btn;

  nes_controller u_nes (
      .clk      (clk48),
      .nes_data (nes_data),
      .nes_latch(nes_latch),
      .nes_clock(nes_clock),
      .btn      (nes_btn)
  );

  // sycronization of events (clk_pix -> clk48)
  logic ev_death_tog_pix, ev_eat_tog_pix, ev_win_tog_pix;
  logic fsm_fright, fsm_start_screen;

  logic [2:0] death_sync_48, eat_sync_48, win_sync_48;
  logic [1:0] fright_sync_48, start_scr_sync_48;
  initial begin
    death_sync_48     = 3'b000;
    eat_sync_48       = 3'b000;
    win_sync_48       = 3'b000;
    fright_sync_48    = 2'b00;
    start_scr_sync_48 = 2'b11;
  end
  always_ff @(posedge clk48) begin
    death_sync_48     <= {death_sync_48[1:0], ev_death_tog_pix};
    eat_sync_48       <= {eat_sync_48[1:0], ev_eat_tog_pix};
    win_sync_48       <= {win_sync_48[1:0], ev_win_tog_pix};
    fright_sync_48    <= {fright_sync_48[0], fsm_fright};
    start_scr_sync_48 <= {start_scr_sync_48[0], fsm_start_screen};
  end

  logic ev_death_sig, ev_eat_ghost_sig, ev_win_sig, power_pellet_sig, start_screen_sig;
  assign ev_death_sig     = death_sync_48[2] ^ death_sync_48[1];
  assign ev_eat_ghost_sig = eat_sync_48[2] ^ eat_sync_48[1];
  assign ev_win_sig       = win_sync_48[2] ^ win_sync_48[1];
  assign power_pellet_sig = fright_sync_48[1];
  assign start_screen_sig = start_scr_sync_48[1];

  logic [19:0] snd_freq;
  logic [ 3:0] snd_vol;
  logic game_go, snd_busy;

  sound_seq u_snd (
      .clk         (clk48),
      .btn         (nes_btn),
      .ev_death    (ev_death_sig),
      .ev_eat_ghost(ev_eat_ghost_sig),
      .ev_win      (ev_win_sig),
      .power_pellet(power_pellet_sig),
      .start_screen(start_screen_sig),
      .freq_word   (snd_freq),
      .volume      (snd_vol),
      .game_go     (game_go),
      .busy        (snd_busy)
  );

  logic sample_tick, audio_pwm;
  logic [7:0] v0;

  wave_voice u_v0 (
      .clk      (clk48),
      .tick     (sample_tick),
      .freq_word(snd_freq),
      .volume   ({2'b00, snd_vol}),
      .out      (v0)
  );

  logic [7:0] vol_x15, dc_offset, sample8;
  assign vol_x15   = {snd_vol, 4'd0} - {4'd0, snd_vol};
  assign dc_offset = {1'b0, vol_x15[7:1]};
  assign sample8   = 8'd128 + v0 - dc_offset;

  pwm_dac #(
      .W(8)
  ) u_dac (
      .clk        (clk48),
      .sample     (sample8),
      .sample_tick(sample_tick),
      .pwm_out    (audio_pwm)
  );
  assign audio_l = audio_pwm;
  assign audio_r = audio_pwm;

  // sycronization to clk_pix
  logic [7:0] nes_btn_s1, nes_btn_pix;
  logic [1:0] dir_req_pix;
  logic       dir_valid_pix;

  initial begin
    nes_btn_s1  = 8'd0;
    nes_btn_pix = 8'd0;
  end
  always_ff @(posedge clk_pix) begin
    nes_btn_s1  <= nes_btn;
    nes_btn_pix <= nes_btn_s1;
  end

  joystick u_joy_pix (
      .clk      (clk_pix),
      .up       (nes_btn_pix[3]),
      .down     (nes_btn_pix[2]),
      .left     (nes_btn_pix[1]),
      .right    (nes_btn_pix[0]),
      .dir_req  (dir_req_pix),
      .dir_valid(dir_valid_pix)
  );

  // map
  logic [4:0] maze_tile_x;
  logic [5:0] maze_tile_y;
  logic [7:0] maze_tile_idx;

  logic [4:0] mq_req, mq_gnt;
  logic [4:0][4:0] mq_x, mq_y;
  logic [2:0] arb_owner;
  logic       arb_busy;
  logic       owner_req;
  logic [4:0] maze_q_x, maze_q_y;

  always_comb begin
    owner_req = 1'b0;
    maze_q_x  = 5'd0;
    maze_q_y  = 5'd0;
    mq_gnt    = 5'b00000;
    case (arb_owner)
      3'd0: begin
        owner_req = mq_req[0];
        maze_q_x  = mq_x[0];
        maze_q_y  = mq_y[0];
        mq_gnt[0] = arb_busy;
      end
      3'd1: begin
        owner_req = mq_req[1];
        maze_q_x  = mq_x[1];
        maze_q_y  = mq_y[1];
        mq_gnt[1] = arb_busy;
      end
      3'd2: begin
        owner_req = mq_req[2];
        maze_q_x  = mq_x[2];
        maze_q_y  = mq_y[2];
        mq_gnt[2] = arb_busy;
      end
      3'd3: begin
        owner_req = mq_req[3];
        maze_q_x  = mq_x[3];
        maze_q_y  = mq_y[3];
        mq_gnt[3] = arb_busy;
      end
      default: begin
        owner_req = mq_req[4];
        maze_q_x  = mq_x[4];
        maze_q_y  = mq_y[4];
        mq_gnt[4] = arb_busy;
      end
    endcase
  end

  always_ff @(posedge clk_pix) begin
    if (pix_rst) begin
      arb_busy  <= 1'b0;
      arb_owner <= 3'd0;
    end else if (arb_busy) begin
      if (!owner_req) arb_busy <= 1'b0;
    end else begin
      if (mq_req[0]) begin
        arb_owner <= 3'd0;
        arb_busy  <= 1'b1;
      end else if (mq_req[1]) begin
        arb_owner <= 3'd1;
        arb_busy  <= 1'b1;
      end else if (mq_req[2]) begin
        arb_owner <= 3'd2;
        arb_busy  <= 1'b1;
      end else if (mq_req[3]) begin
        arb_owner <= 3'd3;
        arb_busy  <= 1'b1;
      end else if (mq_req[4]) begin
        arb_owner <= 3'd4;
        arb_busy  <= 1'b1;
      end
    end
  end

  logic maze_q_wall, maze_q_door, maze_q_pellet, maze_q_power;
  logic pac_eat_en, pac_eat_power;
  logic [4:0] pac_eat_x, pac_eat_y;
  logic fsm_refill, maze_busy, maze_all_clear;

  maze_map u_maze (
      .clk         (clk_pix),
      .tile_x      (maze_tile_x),
      .tile_y      (maze_tile_y),
      .tile_idx    (maze_tile_idx),
      .q_x         (maze_q_x),
      .q_y         (maze_q_y),
      .q_tile      (),
      .q_wall      (maze_q_wall),
      .q_door      (maze_q_door),
      .q_pellet    (maze_q_pellet),
      .q_power     (maze_q_power),
      .clear_en    (pac_eat_en),
      .clear_x     (pac_eat_x),
      .clear_y     (pac_eat_y),
      .restore     (fsm_refill),
      .busy        (maze_busy),
      .pellets_left(),
      .all_clear   (maze_all_clear)
  );

  // sprites (not the drink)
  logic frame_start;
  logic fsm_run, fsm_reset_pos, fsm_flash;
  logic [2:0] fsm_state;
  logic [1:0] fsm_death_frame, fsm_lives;
  logic [23:0] fsm_score_bcd;
  logic fsm_show_ready, fsm_show_game_over;
  logic fsm_ev_death, fsm_ev_eat_ghost, fsm_ev_win;

  logic game_en, reload_pos;
  logic [3:0] ghost_go_out;

  logic [7:0] pac_x, pac_y;
  logic [1:0] pac_dir;
  logic       pac_moving;

  assign game_en = fsm_run && !maze_busy && !pix_rst;

  movement #(
      .START_X  (5'd13),
      .START_Y  (5'd23),
      .START_DIR(2'd2),
      .EATS     (1)
  ) u_pacman (
      .clk      (clk_pix),
      .tick     (frame_start),
      .en       (game_en),
      .load     (reload_pos),
      .dir_req  (dir_req_pix),
      .dir_valid(dir_valid_pix),
      .can_door (1'b0),
      .q_req    (mq_req[0]),
      .q_gnt    (mq_gnt[0]),
      .q_x      (mq_x[0]),
      .q_y      (mq_y[0]),
      .q_wall   (maze_q_wall),
      .q_door   (maze_q_door),
      .q_pellet (maze_q_pellet),
      .q_power  (maze_q_power),
      .eat_en   (pac_eat_en),
      .eat_power(pac_eat_power),
      .eat_x    (pac_eat_x),
      .eat_y    (pac_eat_y),
      .x_px     (pac_x),
      .y_px     (pac_y),
      .tile_x   (),
      .tile_y   (),
      .dir      (pac_dir),
      .moving   (pac_moving),
      .ready    (),
      .open_mask()
  );

  logic [3:0][7:0] g_x, g_y;
  logic [3:0][4:0] g_tx, g_ty;
  logic [3:0][1:0] g_dir, g_mode;
  logic [3:0] g_hit, g_eaten;

  genvar gi;
  generate
    for (gi = 0; gi < 4; gi = gi + 1) begin : g_ghosts
      localparam [1:0] GID = gi;
      ghost #(
          .ID(GID)
      ) u_ghost (
          .clk       (clk_pix),
          .tick      (frame_start),
          .en        (game_en),
          .load      (reload_pos),
          .go_out    (ghost_go_out[gi]),
          .frightened(fsm_fright),
          .scatter   (1'b0),
          .pac_x_px  (pac_x),
          .pac_y_px  (pac_y),
          .pac_dir   (pac_dir),
          .blinky_tx (g_tx[0]),
          .blinky_ty (g_ty[0]),
          .q_req     (mq_req[gi+1]),
          .q_gnt     (mq_gnt[gi+1]),
          .q_x       (mq_x[gi+1]),
          .q_y       (mq_y[gi+1]),
          .q_wall    (maze_q_wall),
          .q_door    (maze_q_door),
          .q_pellet  (maze_q_pellet),
          .q_power   (maze_q_power),
          .x_px      (g_x[gi]),
          .y_px      (g_y[gi]),
          .tile_x    (g_tx[gi]),
          .tile_y    (g_ty[gi]),
          .dir       (g_dir[gi]),
          .mode      (g_mode[gi]),
          .moving    (),
          .hit_pacman(g_hit[gi]),
          .got_eaten (g_eaten[gi])
      );
    end
  endgenerate

  // game fsm (Joey)
  game_fsm u_fsm (
      .clk            (clk_pix),
      .frame_tick     (frame_start),
      .btn_start      (nes_btn_pix[4]),
      .ate_pellet     (pac_eat_en && !pac_eat_power),
      .ate_power      (pac_eat_en && pac_eat_power),
      .ate_cherry     (1'b0),
      .ghost_touch    (g_hit),
      .ghost_eaten_in (g_eaten),
      .all_clear      (maze_all_clear && !maze_busy),
      .state          (fsm_state),
      .run            (fsm_run),
      .reset_positions(fsm_reset_pos),
      .refill_pellets (fsm_refill),
      .frightened     (fsm_fright),
      .flash          (fsm_flash),
      .ghost_eaten    (),
      .death_frame    (fsm_death_frame),
      .score_bcd      (fsm_score_bcd),
      .lives          (fsm_lives),
      .show_ready     (fsm_show_ready),
      .show_game_over (fsm_show_game_over),
      .start_screen   (fsm_start_screen),
      .ev_waka        (),
      .ev_death       (fsm_ev_death),
      .ev_intro       (),
      .ev_eat_ghost   (fsm_ev_eat_ghost),
      .ev_win         (fsm_ev_win)
  );

  // reload handshake, ghost release timer, and CDC toggles
  logic [9:0] release_frames;
  logic [7:0] fcount;
  logic       pending_reload;

  initial begin
    release_frames   = 10'd0;
    fcount           = 8'd0;
    ev_death_tog_pix = 1'b0;
    ev_eat_tog_pix   = 1'b0;
    ev_win_tog_pix   = 1'b0;
    reload_pos       = 1'b0;
    pending_reload   = 1'b0;
    ghost_go_out     = 4'b0000;
  end

  always_ff @(posedge clk_pix) begin
    reload_pos   <= 1'b0;
    ghost_go_out <= 4'b0000;

    if (pix_rst) begin
      release_frames <= 10'd0;
      fcount         <= 8'd0;
      pending_reload <= 1'b1;
    end else begin
      if (fsm_reset_pos) pending_reload <= 1'b1;
      else if (pending_reload && !maze_busy && !fsm_refill) begin
        reload_pos     <= 1'b1;
        pending_reload <= 1'b0;
      end

      if (fsm_ev_death) ev_death_tog_pix <= ~ev_death_tog_pix;
      if (fsm_ev_eat_ghost) ev_eat_tog_pix <= ~ev_eat_tog_pix;
      if (fsm_ev_win) ev_win_tog_pix <= ~ev_win_tog_pix;

      if (!fsm_run) begin
        release_frames <= 10'd0;
      end else if (frame_start) begin
        if (release_frames < 10'd600) release_frames <= release_frames + 10'd1;
        if (release_frames == 10'd60) ghost_go_out[1] <= 1'b1;  // Pinky
        if (release_frames == 10'd180) ghost_go_out[2] <= 1'b1;  // Inky
        if (release_frames == 10'd300) ghost_go_out[3] <= 1'b1;  // Clyde
      end

      if (frame_start) fcount <= fcount + 8'd1;
    end
  end

  // lives on LEDs
  assign led = (fsm_lives == 2'd3) ? 3'b111 :
               (fsm_lives == 2'd2) ? 3'b011 :
               (fsm_lives == 2'd1) ? 3'b001 : 3'b000;

  // HUD tile overlay (1-clock delayed to match maze_map read latency)
  logic [4:0] hud_x;
  logic [5:0] hud_y;
  always_ff @(posedge clk_pix) begin
    hud_x <= maze_tile_x;
    hud_y <= maze_tile_y;
  end

  logic [7:0] video_tile_idx;
  always_comb begin
    video_tile_idx = maze_tile_idx;

    // Row 0: "SCORE"
    if (hud_y == 6'd0) begin
      case (hud_x)
        5'd1: video_tile_idx = 8'h30;  // S
        5'd2: video_tile_idx = 8'h28;  // C
        5'd3: video_tile_idx = 8'h1D;  // O
        5'd4: video_tile_idx = 8'h2F;  // R
        5'd5: video_tile_idx = 8'h2A;  // E
        default: ;
      endcase
    end

    // Row 1: 6-digit BCD score
    if (hud_y == 6'd1) begin
      case (hud_x)
        5'd1: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[23:20]};
        5'd2: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[19:16]};
        5'd3: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[15:12]};
        5'd4: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[11:8]};
        5'd5: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[7:4]};
        5'd6: video_tile_idx = 8'h1D + {4'd0, fsm_score_bcd[3:0]};
        default: ;
      endcase
    end

    // Row 20 (below ghost house): PRESS START / READY! / GAME OVER
    if (hud_y == 6'd20) begin
      if (fsm_state == 3'd0) begin
        case (hud_x)
          5'd8: video_tile_idx = 8'h2E;  // P
          5'd9: video_tile_idx = 8'h2F;  // R
          5'd10: video_tile_idx = 8'h2A;  // E
          5'd11: video_tile_idx = 8'h30;  // S
          5'd12: video_tile_idx = 8'h30;  // S
          5'd13: video_tile_idx = 8'h00;  // space
          5'd14: video_tile_idx = 8'h30;  // S
          5'd15: video_tile_idx = 8'h31;  // T
          5'd16: video_tile_idx = 8'h27;  // A
          5'd17: video_tile_idx = 8'h2F;  // R
          5'd18: video_tile_idx = 8'h31;  // T
          default: ;
        endcase
      end else if (fsm_show_ready) begin
        case (hud_x)
          5'd11:   video_tile_idx = 8'h2F;  // R
          5'd12:   video_tile_idx = 8'h2A;  // E
          5'd13:   video_tile_idx = 8'h27;  // A
          5'd14:   video_tile_idx = 8'h29;  // D
          5'd15:   video_tile_idx = 8'h34;  // Y
          5'd16:   video_tile_idx = 8'h35;  // !
          default: ;
        endcase
      end else if (fsm_show_game_over) begin
        case (hud_x)
          5'd9: video_tile_idx = 8'h2B;  // G
          5'd10: video_tile_idx = 8'h27;  // A
          5'd11: video_tile_idx = 8'h2D;  // M
          5'd12: video_tile_idx = 8'h2A;  // E
          5'd13: video_tile_idx = 8'h00;  // space
          5'd14: video_tile_idx = 8'h1D;  // O
          5'd15: video_tile_idx = 8'h33;  // V
          5'd16: video_tile_idx = 8'h2A;  // E
          5'd17: video_tile_idx = 8'h2F;  // R
          default: ;
        endcase
      end
    end

    // Row 34: life icons
    if (hud_y == 6'd34) begin
      if ((hud_x == 5'd2 && fsm_lives >= 2'd1) ||
          (hud_x == 5'd3 && fsm_lives >= 2'd2) ||
          (hud_x == 5'd4 && fsm_lives >= 2'd3)) begin
        video_tile_idx = 8'h10;
      end
    end
  end

  // the wiring of the sprites
  function automatic [2:0] dir_to_orient(input [1:0] d);
    case (d)
      2'd0:    dir_to_orient = 3'b101;  // up
      2'd1:    dir_to_orient = 3'b100;  // down
      2'd2:    dir_to_orient = 3'b001;  // left
      default: dir_to_orient = 3'b000;  // right
    endcase
  endfunction

  function automatic [5:0] dir_to_eyes(input [1:0] d);
    case (d)
      2'd0:    dir_to_eyes = 6'h1B;  // up
      2'd1:    dir_to_eyes = 6'h1C;  // down
      2'd2:    dir_to_eyes = 6'h1A;  // left
      default: dir_to_eyes = 6'h19;  // right
    endcase
  endfunction

  function automatic [2:0] ghost_color(input [1:0] id);
    case (id)
      2'd0:    ghost_color = 3'b100;  // Blinky
      2'd1:    ghost_color = 3'b101;  // Pinky
      2'd2:    ghost_color = 3'b011;  // Inky
      default: ghost_color = 3'b010;  // Clyde
    endcase
  endfunction

  logic [4:0] spr_en, spr_eyes_en;
  logic [4:0][7:0] spr_x;
  logic [4:0][8:0] spr_y;
  logic [4:0][5:0] spr_tile, spr_eyes_tile;
  logic [4:0][2:0] spr_orient, spr_rgb;
  logic [2:0] wall_rgb;

  assign wall_rgb = (fsm_state == 3'd4 && fcount[3]) ? 3'b111 : 3'b001;

  integer i;
  always_ff @(posedge clk_pix) begin
    if (pix_rst) begin
      spr_en        <= 5'b00000;
      spr_x         <= '0;
      spr_y         <= '0;
      spr_tile      <= '0;
      spr_orient    <= '0;
      spr_rgb       <= '0;
      spr_eyes_en   <= '0;
      spr_eyes_tile <= '0;
    end else if (frame_start) begin
      if (fsm_state == 3'd5) spr_en <= 5'b00000;  // GAME OVER: hide sprites
      else if (fsm_state == 3'd3) spr_en <= 5'b00001;  // DYING: Pac-Man only
      else spr_en <= 5'b11111;

      // Pac Man
      spr_x[0]         <= pac_x;
      spr_y[0]         <= {1'b0, pac_y} + 9'd24;
      spr_rgb[0]       <= 3'b110;  // yellow
      spr_eyes_en[0]   <= 1'b0;
      spr_eyes_tile[0] <= 6'h00;

      if (fsm_state == 3'd3) begin
        spr_orient[0] <= 3'b000;
        spr_tile[0]   <= 6'h11 + {4'd0, fsm_death_frame};
      end else begin
        spr_orient[0] <= dir_to_orient(pac_dir);
        if (!pac_moving || !fsm_run) spr_tile[0] <= 6'h0F;
        else begin
          case (fcount[3:2])
            2'd0:    spr_tile[0] <= 6'h0E;
            2'd2:    spr_tile[0] <= 6'h10;
            default: spr_tile[0] <= 6'h0F;
          endcase
        end
      end

      // Ghosts
      for (i = 0; i < 4; i = i + 1) begin
        spr_x[i+1]         <= g_x[i];
        spr_y[i+1]         <= {1'b0, g_y[i]} + 9'd24;
        spr_orient[i+1]    <= 3'b000;
        spr_eyes_tile[i+1] <= dir_to_eyes(g_dir[i]);

        if (g_mode[i] == 2'd2) begin
          spr_tile[i+1]    <= dir_to_eyes(g_dir[i]);
          spr_rgb[i+1]     <= 3'b111;
          spr_eyes_en[i+1] <= 1'b0;
        end else if (g_mode[i] == 2'd1) begin
          spr_tile[i+1]    <= fcount[2] ? 6'h18 : 6'h17;
          spr_rgb[i+1]     <= (fsm_flash && fcount[3]) ? 3'b111 : 3'b001;
          spr_eyes_en[i+1] <= 1'b0;
        end else begin
          spr_tile[i+1]    <= fcount[2] ? 6'h16 : 6'h15;
          spr_rgb[i+1]     <= (i == 3) ? (fcount[0] ? 3'b110 : 3'b100) : ghost_color(i[1:0]);
          spr_eyes_en[i+1] <= 1'b1;
        end
      end
    end
  end

  video_top u_video (
      .clk_pix      (clk_pix),
      .rst          (pix_rst),
      .maze_tile_x  (maze_tile_x),
      .maze_tile_y  (maze_tile_y),
      .maze_tile_idx(video_tile_idx),
      .spr_en       (spr_en),
      .spr_x        (spr_x),
      .spr_y        (spr_y),
      .spr_tile     (spr_tile),
      .spr_orient   (spr_orient),
      .spr_rgb      (spr_rgb),
      .spr_eyes_en  (spr_eyes_en),
      .spr_eyes_tile(spr_eyes_tile),
      .wall_rgb     (wall_rgb),
      .frame_start  (frame_start),
      .vga_hsync    (vga_hsync),
      .vga_vsync    (vga_vsync),
      .vga_rgb      (vga_rgb),
      .vga_active   ()
  );

endmodule
