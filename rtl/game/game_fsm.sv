module game_fsm #(
    parameter int READY_FRAMES    = 120,
    parameter int INTRO_FRAMES    = 300,
    parameter int DEATH_FRAMES    = 96,
    parameter int POWER_FRAMES    = 360,
    parameter int FLASH_FRAMES    = 120,
    parameter int CLEAR_FRAMES    = 120,
    parameter int GAMEOVER_FRAMES = 300,
    parameter int START_LIVES     = 3,
    parameter int PELLET_TOTAL    = 244
) (
    input logic clk,
    input logic frame_tick,
    input logic btn_start,
    input logic btn_reset,
    input logic intro_done,

    input logic       ate_pellet,
    input logic       ate_power,
    input logic       ate_cherry,
    input logic [3:0] ghost_touch,
    input logic [3:0] ghost_eaten_in,
    input logic       all_clear,

    output logic [2:0] state,
    output logic       run,
    output logic       reset_positions,
    output logic       refill_pellets,
    output logic       frightened,
    output logic       flash,
    output logic [3:0] ghost_eaten,
    output logic [1:0] death_frame,

    output logic [23:0] score_bcd,
    output logic [ 1:0] lives,
    output logic        show_ready,
    output logic        show_game_over,
    output logic        start_screen,

    output logic ev_waka,
    output logic ev_death,
    output logic ev_intro,
    output logic ev_eat_ghost,
    output logic ev_win
);
  localparam int ATT = 0, RDY = 1, PLY = 2, DIE = 3, CLR = 4, GOV = 5;
  localparam logic [2:0] S_ATTRACT = 3'd0, S_READY = 3'd1, S_PLAYING = 3'd2, S_DYING = 3'd3,
                         S_CLEAR = 3'd4, S_GAME_OVER = 3'd5;

  logic [5:0] st;
  logic [8:0] st_timer;
  logic new_game, intro_seen;
  logic at_ready, at_intro, at_death, at_clear, at_gover;

  logic [8:0] pellets_left;
  logic [8:0] power_timer;
  logic pellets_zero, fright_r, flash_r;
  logic [ 1:0] ghost_combo;
  logic [ 2:0] bcd_step;
  logic [11:0] bcd_pend;
  logic        bcd_carry;

  initial begin
    st           = 6'b1 << ATT;
    state        = S_ATTRACT;
    st_timer     = '0;
    new_game     = 1'b0;
    intro_seen   = 1'b0;
    at_ready     = (READY_FRAMES == 1);
    at_intro     = (INTRO_FRAMES == 1);
    at_death     = (DEATH_FRAMES == 1);
    at_clear     = (CLEAR_FRAMES == 1);
    at_gover     = (GAMEOVER_FRAMES == 1);
    score_bcd    = 24'd0;
    lives        = 2'(START_LIVES);
    pellets_left = 9'(PELLET_TOTAL);
    pellets_zero = (PELLET_TOTAL == 0);
    power_timer  = 9'd0;
    fright_r     = 1'b0;
    flash_r      = 1'b0;
    ghost_combo  = 2'd0;
    bcd_step     = 3'd0;
    bcd_pend     = 12'd0;
    bcd_carry    = 1'b0;
  end

  logic start_d, reset_d, start_rise, reset_rise;
  initial begin
    start_d = 1'b0;
    reset_d = 1'b0;
  end
  always_ff @(posedge clk) begin
    start_d <= btn_start;
    reset_d <= btn_reset;
  end
  assign start_rise = btn_start & ~start_d;
  assign reset_rise = btn_reset & ~reset_d;

  logic kill, caught, cleared, last_life, ready_go;
  logic
      t_att_rdy,
      t_rdy_ply,
      t_ply_die,
      t_ply_clr,
      t_die_gov,
      t_die_rdy,
      t_clr_rdy,
      t_gov_rdy,
      t_gov_att;
  logic changed, to_ready, new_round, leave_die;

  assign kill = reset_rise && !st[ATT];
  assign caught = |ghost_touch;
  assign cleared = all_clear || pellets_zero;
  assign last_life = (lives <= 2'd1);
  assign ready_go = new_game ? (intro_seen || (frame_tick && at_intro)) : (frame_tick && at_ready);

  assign t_att_rdy = st[ATT] && start_rise;
  assign t_rdy_ply = st[RDY] && !kill && ready_go;
  assign t_ply_die = st[PLY] && !kill && caught;
  assign t_ply_clr = st[PLY] && !kill && !caught && cleared;
  assign t_die_gov = st[DIE] && !kill && frame_tick && at_death && last_life;
  assign t_die_rdy = st[DIE] && !kill && frame_tick && at_death && !last_life;
  assign t_clr_rdy = st[CLR] && !kill && frame_tick && at_clear;
  assign t_gov_rdy = st[GOV] && !kill && start_rise;
  assign t_gov_att = st[GOV] && !kill && !start_rise && frame_tick && at_gover;

  assign new_round = t_att_rdy || t_gov_rdy;
  assign to_ready = new_round || t_die_rdy || t_clr_rdy;
  assign leave_die = (st[DIE] && kill) || t_die_gov || t_die_rdy;
  assign changed   = kill || to_ready || t_rdy_ply || t_ply_die || t_ply_clr || t_die_gov || t_gov_att;

  logic [5:0] st_next;
  always_comb begin
    st_next = st;
    if (kill || t_gov_att) st_next = 6'b1 << ATT;
    else if (to_ready) st_next = 6'b1 << RDY;
    else if (t_rdy_ply) st_next = 6'b1 << PLY;
    else if (t_ply_die) st_next = 6'b1 << DIE;
    else if (t_ply_clr) st_next = 6'b1 << CLR;
    else if (t_die_gov) st_next = 6'b1 << GOV;
  end

  logic [11:0] add_pts_12;
  always_comb begin
    add_pts_12 = 12'h000;
    if (st[PLY]) begin
      if (|ghost_eaten_in) begin
        case (ghost_combo)
          2'd0:    add_pts_12 = 12'h020;
          2'd1:    add_pts_12 = 12'h040;
          2'd2:    add_pts_12 = 12'h080;
          default: add_pts_12 = 12'h160;
        endcase
      end else if (ate_power) begin
        add_pts_12 = 12'h005;
      end else if (ate_pellet) begin
        add_pts_12 = 12'h001;
      end else if (ate_cherry) begin
        add_pts_12 = 12'h010;
      end
    end
  end

  logic [3:0] cur_d, add_d, res_d;
  logic [4:0] sum_d;
  logic       ovf_d;
  always_comb begin
    case (bcd_step)
      3'd1: begin
        cur_d = score_bcd[7:4];
        add_d = bcd_pend[3:0];
      end
      3'd2: begin
        cur_d = score_bcd[11:8];
        add_d = bcd_pend[7:4];
      end
      3'd3: begin
        cur_d = score_bcd[15:12];
        add_d = bcd_pend[11:8];
      end
      3'd4: begin
        cur_d = score_bcd[19:16];
        add_d = 4'd0;
      end
      default: begin
        cur_d = score_bcd[23:20];
        add_d = 4'd0;
      end
    endcase
    sum_d = {1'b0, cur_d} + {1'b0, add_d} + {4'd0, bcd_carry};
    ovf_d = (sum_d >= 5'd10);
    res_d = ovf_d ? (sum_d[3:0] - 4'd10) : sum_d[3:0];
  end

  function automatic logic [2:0] encode(input logic [5:0] s);
    encode = {s[CLR] | s[GOV], s[PLY] | s[DIE], s[RDY] | s[DIE] | s[GOV]};
  endfunction

  always_ff @(posedge clk) begin
    st    <= st_next;
    state <= encode(st_next);

    if (changed) begin
      st_timer   <= 9'd0;
      intro_seen <= 1'b0;
      at_ready   <= (READY_FRAMES == 1);
      at_intro   <= (INTRO_FRAMES == 1);
      at_death   <= (DEATH_FRAMES == 1);
      at_clear   <= (CLEAR_FRAMES == 1);
      at_gover   <= (GAMEOVER_FRAMES == 1);
    end else begin
      if (frame_tick && st_timer != 9'h1FF) begin
        st_timer <= st_timer + 9'd1;
        at_ready <= (st_timer == 9'(READY_FRAMES - 2));
        at_intro <= (st_timer == 9'(INTRO_FRAMES - 2));
        at_death <= (st_timer == 9'(DEATH_FRAMES - 2));
        at_clear <= (st_timer == 9'(CLEAR_FRAMES - 2));
        at_gover <= (st_timer == 9'(GAMEOVER_FRAMES - 2));
      end
      if (st[RDY] && intro_done) intro_seen <= 1'b1;
    end

    if (bcd_step != 3'd0) begin
      case (bcd_step)
        3'd1: score_bcd[7:4] <= res_d;
        3'd2: score_bcd[11:8] <= res_d;
        3'd3: score_bcd[15:12] <= res_d;
        3'd4: score_bcd[19:16] <= res_d;
        default: score_bcd[23:20] <= ovf_d ? 4'd9 : res_d;
      endcase
      bcd_carry <= ovf_d;
      bcd_step  <= (bcd_step == 3'd5) ? 3'd0 : (bcd_step + 3'd1);
    end

    if (new_round || kill) begin
      score_bcd <= 24'd0;
      bcd_step  <= 3'd0;
      bcd_carry <= 1'b0;
      lives     <= 2'(START_LIVES);
      new_game  <= new_round;
    end
    if (t_rdy_ply) new_game <= 1'b0;

    if (new_round || kill || t_clr_rdy) begin
      pellets_left <= 9'(PELLET_TOTAL);
      pellets_zero <= (PELLET_TOTAL == 0);
    end
    if (new_round || kill || t_clr_rdy || t_ply_die) begin
      power_timer <= 9'd0;
      fright_r    <= 1'b0;
      flash_r     <= 1'b0;
      ghost_combo <= 2'd0;
    end

    if (leave_die && lives != 2'd0) lives <= lives - 2'd1;

    if (st[PLY]) begin
      if (add_pts_12 != 12'h000) begin
        bcd_pend  <= add_pts_12;
        bcd_carry <= 1'b0;
        bcd_step  <= 3'd1;
      end

      if ((ate_pellet || ate_power) && !pellets_zero) begin
        pellets_left <= pellets_left - 9'd1;
        pellets_zero <= (pellets_left == 9'd1);
      end

      if (ate_power) begin
        power_timer <= 9'(POWER_FRAMES);
        fright_r    <= (POWER_FRAMES != 0);
        flash_r     <= (POWER_FRAMES != 0) && (POWER_FRAMES <= FLASH_FRAMES);
        ghost_combo <= 2'd0;
      end else if (frame_tick && fright_r) begin
        power_timer <= power_timer - 9'd1;
        fright_r    <= (power_timer != 9'd1);
        flash_r     <= (power_timer <= 9'(FLASH_FRAMES + 1)) && (power_timer != 9'd1);
      end

      if (|ghost_eaten_in && ghost_combo != 2'd3) ghost_combo <= ghost_combo + 2'd1;
    end
  end

  assign run             = st[PLY];
  assign show_ready      = st[RDY];
  assign show_game_over  = st[GOV];
  assign start_screen    = st[ATT] || st[GOV];
  assign frightened      = fright_r;
  assign flash           = flash_r;
  assign death_frame     = st[DIE] ? st_timer[6:5] : 2'd0;

  assign ev_intro        = new_round;
  assign ev_death        = t_ply_die;
  assign ev_win          = t_ply_clr;
  assign ev_waka         = st[PLY] && (ate_pellet || ate_power);
  assign ev_eat_ghost    = st[PLY] && (|ghost_eaten_in);
  assign ghost_eaten     = st[PLY] ? ghost_eaten_in : 4'b0000;
  assign reset_positions = to_ready || kill;
  assign refill_pellets  = new_round || t_clr_rdy || kill;
endmodule
