// Joey - game state machine: attract, ready, playing, dying, level clear, game over.
// Owns score (BCD), lives, pellet count and the power pellet timer.
//
// Everything game-related updates once per frame on frame_tick (one clk pulse when
// the beam enters vblank), so the renderers never see a half-updated value.
//
// Status: skeleton. State flow, start edge detect and outputs are wired up.
// Scoring, power timer, collisions and level clear are marked TODO.
module game_fsm #(
    parameter int READY_FRAMES = 120,  // ~2 s "READY!" before play starts
    parameter int DEATH_FRAMES = 96,   // length of the dying animation
    parameter int POWER_FRAMES = 360,  // ~6 s frightened time
    parameter int FLASH_FRAMES = 120,  // frightened ghosts flash for the last ~2 s
    parameter int CLEAR_FRAMES = 120,  // pause after the last pellet
    parameter int START_LIVES  = 3,
    parameter int PELLET_TOTAL = 244   // TODO: get the real count from David's maze
) (
    input logic clk,
    input logic frame_tick,  // 1-cycle pulse per frame, from top (vga_timing vblank)
    input logic btn_start,   // NES start button, level (edge detected here)

    // From movement / maze_map (David). 1-cycle pulses, at most one per frame.
    input logic       ate_pellet,  // Pac-Man entered a tile with a pellet
    input logic       ate_power,   // ... with a power pellet
    input logic       ate_cherry,  // TODO: only if we add the bonus cherry
    // From ghost logic (David) or a compare in top: ghost i touched Pac-Man this frame
    input logic [3:0] ghost_touch,

    // Game state for everyone else
    output logic [2:0] state,            // see S_* below
    output logic       run,              // movement/ghosts may move this frame
    output logic       reset_positions,  // 1-cycle pulse: put Pac-Man and ghosts home
    output logic       refill_pellets,   // 1-cycle pulse: maze_map restores all pellets
    output logic       frightened,       // power pellet active
    output logic       flash,            // frightened ghosts should blink
    output logic [3:0] ghost_eaten,      // 1-cycle pulse per ghost eaten (send its eyes home)
    output logic [1:0] death_frame,      // which death tile to draw (0x11 + death_frame)

    // HUD (tile mux in top draws these with font tiles 0x1D + digit)
    output logic [23:0] score_bcd,       // 6 BCD digits, [3:0] = ones
    output logic [ 1:0] lives,
    output logic        show_ready,
    output logic        show_game_over,

    // Sound events for sound_seq (Daniel). 1-cycle pulses.
    output logic ev_waka,
    output logic ev_death,
    output logic ev_intro,
    output logic ev_eat_ghost
);

  // ---------------------------------------------------------------- states
  localparam logic [2:0] S_ATTRACT = 3'd0;
  localparam logic [2:0] S_READY = 3'd1;
  localparam logic [2:0] S_PLAYING = 3'd2;
  localparam logic [2:0] S_DYING = 3'd3;
  localparam logic [2:0] S_CLEAR = 3'd4;
  localparam logic [2:0] S_GAME_OVER = 3'd5;

  logic [2:0] st, st_next;
  logic [8:0] st_timer;  // frames spent in the current state
  initial begin
    st = S_ATTRACT;
    st_timer = '0;
  end

  // ---------------------------------------------------------------- game registers
  logic [8:0] pellets_left;
  logic [8:0] power_timer;
  logic [1:0] ghost_combo;  // 0..3 -> 200, 400, 800, 1600
  initial begin
    score_bcd = '0;
    lives = 2'(START_LIVES);
    pellets_left = 9'(PELLET_TOTAL);
    power_timer = '0;
    ghost_combo = '0;
  end

  // ---------------------------------------------------------------- start button edge
  logic start_d, start_rise;
  initial start_d = 1'b0;
  always_ff @(posedge clk) start_d <= btn_start;
  assign start_rise = btn_start & ~start_d;

  // ---------------------------------------------------------------- next state
  logic caught;  // a non-frightened ghost touched Pac-Man
  assign caught = |ghost_touch & ~frightened;  // TODO: per-ghost frightened once ghosts can be eaten individually

  always_comb begin
    st_next = st;
    case (st)
      S_ATTRACT:   if (start_rise) st_next = S_READY;
      S_READY:     if (frame_tick && st_timer == 9'(READY_FRAMES - 1)) st_next = S_PLAYING;
      S_PLAYING: begin
        if (frame_tick && caught) st_next = S_DYING;
        else if (frame_tick && pellets_left == '0) st_next = S_CLEAR;
      end
      S_DYING: begin
        if (frame_tick && st_timer == 9'(DEATH_FRAMES - 1))
          st_next = (lives <= 2'd1) ? S_GAME_OVER : S_READY;
      end
      S_CLEAR:     if (frame_tick && st_timer == 9'(CLEAR_FRAMES - 1)) st_next = S_READY;
      S_GAME_OVER: if (start_rise) st_next = S_ATTRACT;
      default:     st_next = S_ATTRACT;
    endcase
  end

  always_ff @(posedge clk) begin
    st <= st_next;
    if (st_next != st) st_timer <= '0;
    else if (frame_tick && st_timer != '1) st_timer <= st_timer + 1'b1;
  end

  // ---------------------------------------------------------------- per-state actions
  // TODO (next step):
  //  - ATTRACT -> READY: clear score_bcd, lives <= START_LIVES, refill pellets
  //  - PLAYING: on ate_pellet add 10, pellets_left - 1, ev_waka
  //             on ate_power add 50, pellets_left - 1, load power_timer, ghost_combo <= 0
  //             on ghost_touch while frightened: add 200 << ghost_combo, ghost_combo + 1,
  //             ghost_eaten, ev_eat_ghost
  //  - power_timer counts down on frame_tick; frightened = (power_timer != 0)
  //  - entering DYING: ev_death; leaving DYING: lives - 1
  //  - CLEAR -> READY: refill_pellets, pellets_left <= PELLET_TOTAL
  //  - BCD adder for score (add 10/50/100/200..1600, no division needed for the HUD)

  // ---------------------------------------------------------------- outputs
  assign state = st;
  assign run = (st == S_PLAYING);
  assign show_ready = (st == S_READY);
  assign show_game_over = (st == S_GAME_OVER);
  assign frightened = (power_timer != '0);
  assign flash = frightened && (power_timer <= 9'(FLASH_FRAMES));
  assign death_frame = (st == S_DYING) ? st_timer[6:5] : 2'd0;  // 4 frames, 32 ticks each

  // pulses on state entry
  assign ev_intro = (st == S_ATTRACT) && (st_next == S_READY);
  assign ev_death = (st == S_PLAYING) && (st_next == S_DYING);
  assign reset_positions = (st != S_READY) && (st_next == S_READY);
  assign refill_pellets = 1'b0;  // TODO
  assign ev_waka = 1'b0;  // TODO
  assign ev_eat_ghost = 1'b0;  // TODO
  assign ghost_eaten = 4'b0;  // TODO

endmodule
