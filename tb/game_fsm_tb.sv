`timescale 1ns / 1ps
module game_fsm_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  // short timers so the sim runs fast
  localparam int READY = 4, DEATH = 4, POWER = 8, FLASH = 3, CLEAR = 4;

  logic frame_tick = 0, btn_start = 0;
  logic ate_pellet = 0, ate_power = 0, ate_cherry = 0;
  logic [3:0] ghost_touch = 0;

  logic [2:0] state;
  logic run, reset_positions, refill_pellets, frightened, flash;
  logic [3:0] ghost_eaten;
  logic [1:0] death_frame, lives;
  logic [23:0] score_bcd;
  logic show_ready, show_game_over;
  logic ev_waka, ev_death, ev_intro, ev_eat_ghost;

  game_fsm #(
      .READY_FRAMES(READY),
      .DEATH_FRAMES(DEATH),
      .POWER_FRAMES(POWER),
      .FLASH_FRAMES(FLASH),
      .CLEAR_FRAMES(CLEAR),
      .PELLET_TOTAL(3)
  ) dut (
      .clk(clk),
      .frame_tick(frame_tick),
      .btn_start(btn_start),
      .ate_pellet(ate_pellet),
      .ate_power(ate_power),
      .ate_cherry(ate_cherry),
      .ghost_touch(ghost_touch),
      .state(state),
      .run(run),
      .reset_positions(reset_positions),
      .refill_pellets(refill_pellets),
      .frightened(frightened),
      .flash(flash),
      .ghost_eaten(ghost_eaten),
      .death_frame(death_frame),
      .score_bcd(score_bcd),
      .lives(lives),
      .show_ready(show_ready),
      .show_game_over(show_game_over),
      .ev_waka(ev_waka),
      .ev_death(ev_death),
      .ev_intro(ev_intro),
      .ev_eat_ghost(ev_eat_ghost)
  );

  localparam logic [2:0] S_ATTRACT = 3'd0, S_READY = 3'd1, S_PLAYING = 3'd2, S_DYING = 3'd3;

  int errors = 0;

  // one frame = a single frame_tick pulse plus a few idle clocks
  task automatic frames(input int n);
    repeat (n) begin
      @(negedge clk) frame_tick = 1;
      @(negedge clk) frame_tick = 0;
      repeat (2) @(posedge clk);
    end
  endtask

  task automatic press_start;
    @(negedge clk) btn_start = 1;
    repeat (3) @(posedge clk);
    @(negedge clk) btn_start = 0;
    repeat (2) @(posedge clk);
  endtask

  task automatic expect_state(input [2:0] want, input string what);
    if (state === want) $display("PASS %s", what);
    else begin
      $display("FAIL %s: state=%0d (want %0d)", what, state, want);
      errors++;
    end
  endtask

  initial begin
    $dumpvars(0, game_fsm_tb);
    repeat (4) @(posedge clk);

    expect_state(S_ATTRACT, "powers up in attract");
    frames(10);
    expect_state(S_ATTRACT, "stays in attract without start");

    press_start;
    expect_state(S_READY, "start moves to ready");

    frames(READY);
    expect_state(S_PLAYING, "ready times out into playing");

    @(negedge clk) ghost_touch = 4'b0001;
    frames(1);
    ghost_touch = 0;
    expect_state(S_DYING, "ghost touch while not frightened kills pac-man");

    frames(DEATH);
    expect_state(S_READY, "back to ready after dying with lives left");

    // TODO once scoring is in:
    //  - eating pellets adds 10 each and counts down pellets_left
    //  - last pellet -> CLEAR -> READY with refill_pellets
    //  - power pellet sets frightened, flash near the end, then clears
    //  - ghost touch while frightened scores 200/400/800/1600
    //  - losing the last life ends in GAME_OVER

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
