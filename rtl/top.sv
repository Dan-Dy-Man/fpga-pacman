// merged top.sv with the integration from video+movement+sound+input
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

  // sycronization of events
  logic ev_death_tog_pix, ev_eat_tog_pix, ev_win_tog_pix;
  logic fright_active_pix;

  logic [2:0] death_sync_48, eat_sync_48, win_sync_48;
  logic [1:0] fright_sync_48;
  initial begin
    death_sync_48  = 3'b000;
    eat_sync_48    = 3'b000;
    win_sync_48    = 3'b000;
    fright_sync_48 = 2'b00;
  end
  always_ff @(posedge clk48) begin
    death_sync_48  <= {death_sync_48[1:0], ev_death_tog_pix};
    eat_sync_48    <= {eat_sync_48[1:0], ev_eat_tog_pix};
    win_sync_48    <= {win_sync_48[1:0], ev_win_tog_pix};
    fright_sync_48 <= {fright_sync_48[0], fright_active_pix};
  end

  logic ev_death_sig, ev_eat_ghost_sig, ev_win_sig, power_pellet_sig, start_screen_sig;
  assign ev_death_sig     = death_sync_48[2] ^ death_sync_48[1];
  assign ev_eat_ghost_sig = eat_sync_48[2] ^ eat_sync_48[1];
  assign ev_win_sig       = win_sync_48[2] ^ win_sync_48[1];
  assign power_pellet_sig = fright_sync_48[1];
  assign start_screen_sig = 1'b0;  // hook to game_fsm when done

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

  // sycronization to clk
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
  logic maze_restore, maze_busy, maze_all_clear;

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
      .restore     (maze_restore),
      .busy        (maze_busy),
      .pellets_left(),
      .all_clear   (maze_all_clear)
  );

  // sprites (not the drink)
  logic frame_start;
  logic game_en, reload_pos;
  logic [3:0] ghost_go_out;

  logic [7:0] pac_x, pac_y;
  logic [1:0] pac_dir;
  logic       pac_moving;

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
          .frightened(fright_active_pix),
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

  // game controls (replacing with joey's shit later)
  logic [8:0] fright_frames;
  logic [9:0] release_frames;  // stagger the release of the ghosts
  logic [7:0] fcount;
  logic       pending_reload;

  assign fright_active_pix = (fright_frames != 9'd0);
  assign game_en           = !maze_busy && !pix_rst;

  initial begin
    fright_frames    = 9'd0;
    release_frames   = 10'd0;
    fcount           = 8'd0;
    ev_death_tog_pix = 1'b0;
    ev_eat_tog_pix   = 1'b0;
    ev_win_tog_pix   = 1'b0;
    maze_restore     = 1'b0;
    reload_pos       = 1'b0;
    pending_reload   = 1'b0;
    ghost_go_out     = 4'b0000;
  end

  always_ff @(posedge clk_pix) begin
    maze_restore <= 1'b0;
    reload_pos   <= 1'b0;
    ghost_go_out <= 4'b0000;

    if (pix_rst) begin
      fright_frames  <= 9'd0;
      release_frames <= 10'd0;
      fcount         <= 8'd0;
      pending_reload <= 1'b1;
    end else begin
      if (pending_reload && !maze_busy) begin
        reload_pos     <= 1'b1;
        pending_reload <= 1'b0;
      end

      if (pac_eat_power) fright_frames <= 9'd360;
      else if (frame_start && fright_frames != 9'd0) fright_frames <= fright_frames - 9'd1;

      if (|g_eaten) ev_eat_tog_pix <= ~ev_eat_tog_pix;

      if (|g_hit) begin
        ev_death_tog_pix <= ~ev_death_tog_pix;
        fright_frames    <= 9'd0;
        release_frames   <= 10'd0;
        reload_pos       <= 1'b1;
      end else if (maze_all_clear && !maze_busy && !pending_reload) begin
        ev_win_tog_pix <= ~ev_win_tog_pix;
        fright_frames  <= 9'd0;
        release_frames <= 10'd0;
        maze_restore   <= 1'b1;
        pending_reload <= 1'b1;
      end

      if (frame_start) begin
        fcount <= fcount + 8'd1;
        if (release_frames < 10'd600) release_frames <= release_frames + 10'd1;
        if (release_frames == 10'd60) ghost_go_out[1] <= 1'b1;  // Pinky
        if (release_frames == 10'd180) ghost_go_out[2] <= 1'b1;  // Inky
        if (release_frames == 10'd300) ghost_go_out[3] <= 1'b1;  // Clyde
      end
    end
  end

  assign led = 3'b111;

  // the wiring of the sprites
  function automatic [2:0] dir_to_orient(input [1:0] d);
    case (d)
      2'd0:    dir_to_orient = 3'b101;  // up (fixed from 3'b110)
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

  integer i;
  always_ff @(posedge clk_pix) begin
    if (pix_rst) begin
      spr_en        <= 5'b11111;
      spr_x         <= '0;
      spr_y         <= '0;
      spr_tile      <= '0;
      spr_orient    <= '0;
      spr_rgb       <= '0;
      spr_eyes_en   <= '0;
      spr_eyes_tile <= '0;
    end else if (frame_start) begin
      spr_en           <= 5'b11111;

      // Pac Man
      spr_x[0]         <= pac_x;
      spr_y[0]         <= {1'b0, pac_y} + 9'd24;  // MAZE_ROW0 = 3 -> +24 px
      spr_orient[0]    <= dir_to_orient(pac_dir);
      spr_rgb[0]       <= 3'b110;  // yellow
      spr_eyes_en[0]   <= 1'b0;
      spr_eyes_tile[0] <= 6'h00;
      if (!pac_moving) spr_tile[0] <= 6'h0F;
      else begin
        case (fcount[3:2])
          2'd0:    spr_tile[0] <= 6'h0E;
          2'd2:    spr_tile[0] <= 6'h10;
          default: spr_tile[0] <= 6'h0F;
        endcase
      end

      // Ghosts
      for (i = 0; i < 4; i = i + 1) begin
        spr_x[i+1]         <= g_x[i];
        spr_y[i+1]         <= {1'b0, g_y[i]} + 9'd24;
        spr_orient[i+1]    <= 3'b000;
        spr_eyes_tile[i+1] <= dir_to_eyes(g_dir[i]);

        if (g_mode[i] == 2'd2) begin
          // Eaten: eyes only
          spr_tile[i+1]    <= dir_to_eyes(g_dir[i]);
          spr_rgb[i+1]     <= 3'b111;
          spr_eyes_en[i+1] <= 1'b0;
        end else if (g_mode[i] == 2'd1) begin
          // Frightened: blue, flashing white during last ~1.5 s
          spr_tile[i+1]    <= fcount[2] ? 6'h18 : 6'h17;
          spr_rgb[i+1]     <= ((fright_frames < 9'd90) && fcount[3]) ? 3'b111 : 3'b001;
          spr_eyes_en[i+1] <= 1'b0;
        end else begin
          // Normal ghost: colored body + white eyes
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

endmodule
