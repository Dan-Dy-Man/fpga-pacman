// Joey - game state machine: attract, ready, playing, dying, level clear, game over.
// Owns score (BCD), lives, pellet count and the power pellet timer.
module game_fsm #(
    parameter int READY_FRAMES    = 120,  // ~2 s "READY!" between lives / levels
    parameter int INTRO_FRAMES    = 300,  // ~5 s safety timeout for start jingle
    parameter int DEATH_FRAMES    = 96,   // length of the dying animation
    parameter int POWER_FRAMES    = 360,  // ~6 s frightened time
    parameter int FLASH_FRAMES    = 120,  // frightened ghosts flash for the last ~2 s
    parameter int CLEAR_FRAMES    = 120,  // pause after the last pellet
    parameter int GAMEOVER_FRAMES = 300,  // ~5 s on GAME OVER before returning to attract
    parameter int START_LIVES     = 3,
    parameter int PELLET_TOTAL    = 244
) (
    input logic clk,
    input logic frame_tick,  // 1-clock pulse per frame, start of vblank
    input logic btn_start,   // NES start, synchronized to clk, level
    input logic intro_done,  // 1-clock pulse when the start jingle ends (sound_seq game_go)

    // From movement / maze_map (David)
    input logic       ate_pellet,      // 1-cycle pulse: normal pellet eaten
    input logic       ate_power,       // 1-cycle pulse: power pellet eaten
    input logic       ate_cherry,      // 1-cycle pulse: bonus cherry (optional)
    input logic [3:0] ghost_touch,     // 1-cycle pulse: dangerous ghost hit Pac-Man
    input logic [3:0] ghost_eaten_in,  // 1-cycle pulse: Pac-Man ate a frightened ghost
    input logic       all_clear,       // level: maze_map reports 0 pellets left

    // Game state for everyone else
    output logic [2:0] state,            // see S_* below
    output logic       run,              // movement/ghosts may move
    output logic       reset_positions,  // 1-cycle pulse: put Pac-Man and ghosts home
    output logic       refill_pellets,   // 1-cycle pulse: maze_map restores all pellets
    output logic       frightened,       // power pellet active
    output logic       flash,            // frightened ghosts should blink
    output logic [3:0] ghost_eaten,      // 1-cycle pulse per ghost eaten
    output logic [1:0] death_frame,      // which death tile to draw (0x11 + death_frame)

    // HUD
    output logic [23:0] score_bcd,       // 6 BCD digits, [3:0] = ones
    output logic [ 1:0] lives,
    output logic        show_ready,
    output logic        show_game_over,
    output logic        start_screen,    // 1 while on attract or game over

    // Sound events for sound_seq (Daniel)
    output logic ev_waka,
    output logic ev_death,
    output logic ev_intro,
    output logic ev_eat_ghost,
    output logic ev_win
);

  // ---------------------------------------------------------------- states
  localparam logic [2:0] S_ATTRACT   = 3'd0;
  localparam logic [2:0] S_READY     = 3'd1;
  localparam logic [2:0] S_PLAYING   = 3'd2;
  localparam logic [2:0] S_DYING     = 3'd3;
  localparam logic [2:0] S_CLEAR     = 3'd4;
  localparam logic [2:0] S_GAME_OVER = 3'd5;

  logic [2:0] st, st_next;
  logic [8:0] st_timer;
  logic new_game, intro_seen;
  initial begin
    st         = S_ATTRACT;
    st_timer   = 9'd0;
    new_game   = 1'b0;
    intro_seen = 1'b0;
  end

  // ---------------------------------------------------------------- game registers
  logic [ 8:0] pellets_left;
  logic [ 8:0] power_timer;
  logic [ 1:0] ghost_combo;  // 0..3 -> 200, 400, 800, 1600
  logic [ 2:0] bcd_step;  // 0 = idle, 1..5 = digit being added
  logic [11:0] bcd_pend;  // digits 1..3 of pending score add (tens..thousands)
  logic        bcd_carry;
  initial begin
    score_bcd    = 24'd0;
    lives        = 2'(START_LIVES);
    pellets_left = 9'(PELLET_TOTAL);
    power_timer  = 9'd0;
    ghost_combo  = 2'd0;
    bcd_step     = 3'd0;
    bcd_pend     = 12'd0;
    bcd_carry    = 1'b0;
  end

  // ---------------------------------------------------------------- start button edge
  logic start_d, start_rise;
  initial start_d = 1'b0;
  always_ff @(posedge clk) start_d <= btn_start;
  assign start_rise = btn_start & ~start_d;

  function automatic logic at(input logic [8:0] t, input int frames);
    at = (t == 9'(frames - 1));
  endfunction

  // ---------------------------------------------------------------- next state
  logic caught, cleared, starting_new;
  assign caught       = |ghost_touch;
  assign cleared      = all_clear || (pellets_left == 9'd0);
  assign starting_new = ((st == S_ATTRACT) || (st == S_GAME_OVER)) && (st_next == S_READY);

  always_comb begin
    st_next = st;
    case (st)
      S_ATTRACT: if (start_rise) st_next = S_READY;
      S_READY: begin
        if (new_game) begin
          if (intro_seen || (frame_tick && at(st_timer, INTRO_FRAMES))) st_next = S_PLAYING;
        end else if (frame_tick && at(st_timer, READY_FRAMES)) begin
          st_next = S_PLAYING;
        end
      end
      S_PLAYING: begin
        if (caught) st_next = S_DYING;
        else if (cleared) st_next = S_CLEAR;
      end
      S_DYING: begin
        if (frame_tick && at(st_timer, DEATH_FRAMES))
          st_next = (lives <= 2'd1) ? S_GAME_OVER : S_READY;
      end
      S_CLEAR:   if (frame_tick && at(st_timer, CLEAR_FRAMES)) st_next = S_READY;
      S_GAME_OVER: begin
        if (start_rise) st_next = S_READY;
        else if (frame_tick && at(st_timer, GAMEOVER_FRAMES)) st_next = S_ATTRACT;
      end
      default:   st_next = S_ATTRACT;
    endcase
  end

  // ---------------------------------------------------------------- 1-digit-per-clock BCD adder
  logic [11:0] add_pts_12;
  always_comb begin
    add_pts_12 = 12'h000;
    if (st == S_PLAYING) begin
      if (|ghost_eaten_in) begin
        case (ghost_combo)
          2'd0:    add_pts_12 = 12'h020;  // 200
          2'd1:    add_pts_12 = 12'h040;  // 400
          2'd2:    add_pts_12 = 12'h080;  // 800
          default: add_pts_12 = 12'h160;  // 1600
        endcase
      end else if (ate_power) begin
        add_pts_12 = 12'h005;  // 50
      end else if (ate_pellet) begin
        add_pts_12 = 12'h001;  // 10
      end else if (ate_cherry) begin
        add_pts_12 = 12'h010;  // 100
      end
    end
  end

  logic [3:0] cur_d, add_d, res_d;
  logic [4:0] sum_d;
  logic       ovf_d;
  always_comb begin
    cur_d = 4'd0;
    add_d = 4'd0;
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

  always_ff @(posedge clk) begin
    st <= st_next;
    if (st_next != st) begin
      st_timer   <= 9'd0;
      intro_seen <= 1'b0;
      if (st_next == S_READY) new_game <= starting_new;
    end else begin
      if (frame_tick && st_timer != 9'h1FF) st_timer <= st_timer + 9'd1;
      if (st == S_READY && intro_done) intro_seen <= 1'b1;
    end

    // 1-digit-per-clock BCD ripple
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

    // New game from attract or game over
    if (starting_new) begin
      score_bcd    <= 24'd0;
      bcd_step     <= 3'd0;
      bcd_carry    <= 1'b0;
      lives        <= 2'(START_LIVES);
      pellets_left <= 9'(PELLET_TOTAL);
      power_timer  <= 9'd0;
      ghost_combo  <= 2'd0;
    end

    // Next level after clear
    if (st == S_CLEAR && st_next == S_READY) begin
      pellets_left <= 9'(PELLET_TOTAL);
      power_timer  <= 9'd0;
      ghost_combo  <= 2'd0;
    end

    // Entering dying: stop power mode
    if (st == S_PLAYING && st_next == S_DYING) begin
      power_timer <= 9'd0;
      ghost_combo <= 2'd0;
    end

    // Leaving dying: decrement lives
    if (st == S_DYING && st_next != S_DYING) begin
      if (lives != 2'd0) lives <= lives - 2'd1;
    end

    // Active play scoring and timers
    if (st == S_PLAYING) begin
      if (add_pts_12 != 12'h000) begin
        bcd_pend  <= add_pts_12;
        bcd_carry <= 1'b0;
        bcd_step  <= 3'd1;
      end

      if ((ate_pellet || ate_power) && pellets_left != 9'd0) pellets_left <= pellets_left - 9'd1;

      if (ate_power) begin
        power_timer <= 9'(POWER_FRAMES);
        ghost_combo <= 2'd0;
      end else if (frame_tick && power_timer != 9'd0) begin
        power_timer <= power_timer - 9'd1;
      end

      if (|ghost_eaten_in && ghost_combo != 2'd3) ghost_combo <= ghost_combo + 2'd1;
    end
  end

  // ---------------------------------------------------------------- outputs
  assign state           = st;
  assign run             = (st == S_PLAYING);
  assign show_ready      = (st == S_READY);
  assign show_game_over  = (st == S_GAME_OVER);
  assign start_screen    = (st == S_ATTRACT) || (st == S_GAME_OVER);
  assign frightened      = (power_timer != 9'd0);
  assign flash           = frightened && (power_timer <= 9'(FLASH_FRAMES));
  assign death_frame     = (st == S_DYING) ? st_timer[6:5] : 2'd0;

  assign ev_intro        = starting_new;
  assign ev_death        = (st == S_PLAYING) && (st_next == S_DYING);
  assign ev_win          = (st == S_PLAYING) && (st_next == S_CLEAR);
  assign ev_waka         = (st == S_PLAYING) && (ate_pellet || ate_power);
  assign ev_eat_ghost    = (st == S_PLAYING) && (|ghost_eaten_in);
  assign ghost_eaten     = (st == S_PLAYING) ? ghost_eaten_in : 4'b0000;
  assign reset_positions = (st != S_READY) && (st_next == S_READY);
  assign refill_pellets  = starting_new || ((st == S_CLEAR) && (st_next == S_READY));

endmodule
