`timescale 1ns / 1ps
module game_fsm_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  // short timers so the sim runs fast
  localparam int READY = 4, INTRO = 20, DEATH = 128, POWER = 12, FLASH = 4, CLEAR = 4, GAMEOVER = 6;

  logic frame_tick = 0, btn_start = 0, intro_done = 0;
  logic ate_pellet = 0, ate_power = 0, ate_cherry = 0, maze_all_clear = 0;
  logic [3:0] ghost_touch = 0, ghost_frightened = 0;

  logic
      refill_pellets,
      run,
      reset_positions,
      frightened,
      flash,
      death_anim,
      pac_visible,
      ghosts_visible;
  logic [3:0] ghost_eaten;
  logic [2:0] state;
  logic [8:0] state_frames;
  logic [1:0] death_frame, lives;
  logic [23:0] score_bcd;
  logic show_ready, show_game_over, show_press_start, start_screen;
  logic ev_waka, ev_death, ev_intro, ev_eat_ghost, ev_win;

  game_fsm #(
      .READY_FRAMES(READY),
      .INTRO_FRAMES(INTRO),
      .DEATH_FRAMES(DEATH),
      .POWER_FRAMES(POWER),
      .FLASH_FRAMES(FLASH),
      .CLEAR_FRAMES(CLEAR),
      .GAMEOVER_FRAMES(GAMEOVER),
      .EXTRA_LIFE_AT(24'h004500)
  ) dut (
      .clk(clk),
      .frame_tick(frame_tick),
      .btn_start(btn_start),
      .intro_done(intro_done),
      .ate_pellet(ate_pellet),
      .ate_power(ate_power),
      .ate_cherry(ate_cherry),
      .maze_all_clear(maze_all_clear),
      .refill_pellets(refill_pellets),
      .ghost_touch(ghost_touch),
      .ghost_frightened(ghost_frightened),
      .ghost_eaten(ghost_eaten),
      .state(state),
      .state_frames(state_frames),
      .run(run),
      .reset_positions(reset_positions),
      .frightened(frightened),
      .flash(flash),
      .death_anim(death_anim),
      .death_frame(death_frame),
      .pac_visible(pac_visible),
      .ghosts_visible(ghosts_visible),
      .score_bcd(score_bcd),
      .lives(lives),
      .show_ready(show_ready),
      .show_game_over(show_game_over),
      .show_press_start(show_press_start),
      .ev_waka(ev_waka),
      .ev_death(ev_death),
      .ev_intro(ev_intro),
      .ev_eat_ghost(ev_eat_ghost),
      .ev_win(ev_win),
      .start_screen(start_screen)
  );

  localparam logic [2:0] S_ATTRACT = 3'd0, S_READY = 3'd1, S_PLAYING = 3'd2, S_DYING = 3'd3,
                         S_CLEAR = 3'd4, S_GAME_OVER = 3'd5;

  // count every 1-clock pulse so tests can check how many happened
  int n_waka = 0, n_death = 0, n_intro = 0, n_eat = 0, n_win = 0, n_refill = 0, n_reset = 0;
  int n_eaten0 = 0, n_eaten1 = 0, n_eaten2 = 0, n_eaten3 = 0;
  always @(posedge clk) begin
    n_waka += ev_waka;
    n_death += ev_death;
    n_intro += ev_intro;
    n_eat += ev_eat_ghost;
    n_win += ev_win;
    n_refill += refill_pellets;
    n_reset += reset_positions;
    n_eaten0 += ghost_eaten[0];
    n_eaten1 += ghost_eaten[1];
    n_eaten2 += ghost_eaten[2];
    n_eaten3 += ghost_eaten[3];
  end

  int errors = 0;

  task automatic check(input logic ok, input string what);
    if (ok) $display("PASS %s", what);
    else begin
      $display("FAIL %s (state=%0d score=%h lives=%0d)", what, state, score_bcd, lives);
      errors++;
    end
  endtask

  // one frame = a single frame_tick pulse plus a few idle clocks
  task automatic frames(input int n);
    repeat (n) begin
      @(negedge clk) frame_tick = 1;
      @(negedge clk) frame_tick = 0;
      repeat (4) @(posedge clk);
    end
  endtask

  task automatic eat_pellet;
    @(negedge clk) ate_pellet = 1;
    @(negedge clk) ate_pellet = 0;
    repeat (3) @(posedge clk);
  endtask

  task automatic eat_power;
    @(negedge clk) ate_power = 1;
    @(negedge clk) ate_power = 0;
    repeat (3) @(posedge clk);
  endtask

  task automatic finish_intro;
    @(negedge clk) intro_done = 1;
    @(negedge clk) intro_done = 0;
    repeat (3) @(posedge clk);
  endtask

  task automatic press_start;
    @(negedge clk) btn_start = 1;
    repeat (3) @(posedge clk);
    @(negedge clk) btn_start = 0;
    repeat (2) @(posedge clk);
  endtask

  task automatic touch(input logic [3:0] which);
    @(negedge clk) ghost_touch = which;
    frames(1);
    @(negedge clk) ghost_touch = 0;
    repeat (8) @(posedge clk);  // let queued ghost points drain
  endtask

  task automatic start_game;  // attract or game over -> playing
    press_start;
    finish_intro;
    repeat (2) @(posedge clk);
  endtask

  initial begin
    $dumpvars(0, game_fsm_tb);
    repeat (4) @(posedge clk);

    // ---- attract / new game ----
    check(state === S_ATTRACT && show_press_start && start_screen, "powers up in attract");
    frames(5);
    check(state === S_ATTRACT, "stays in attract without start");
    press_start;
    check(state === S_READY && show_ready, "start moves to ready");
    check(n_intro == 1 && n_refill == 1 && n_reset == 1,
          "new game: intro, refill and reset pulses");
    check(lives == 2'd3 && score_bcd == 24'h0, "new game: 3 lives, score 0");
    frames(READY + 2);
    check(state === S_READY, "first ready waits for the intro jingle");
    finish_intro;
    check(state === S_PLAYING && run, "intro done -> playing");

    // ---- pellets ----
    repeat (3) eat_pellet;
    check(score_bcd == 24'h000030 && n_waka == 3, "3 pellets = 30 points, 3 wakas");

    // ---- power pellet and ghosts ----
    eat_power;
    check(score_bcd == 24'h000080 && frightened && !flash, "power pellet = 50 points, frightened");
    ghost_frightened = 4'b1111;
    touch(4'b0011);
    check(score_bcd == 24'h000680, "two ghosts in one frame = 200 + 400");
    check(n_eat == 2 && n_eaten0 == 1 && n_eaten1 == 1 && n_eaten2 == 0,
          "ghost_eaten pulses for ghosts 0 and 1");
    touch(4'b0100);
    check(score_bcd == 24'h001480, "third ghost = 800");
    touch(4'b1000);
    check(score_bcd == 24'h003080, "fourth ghost = 1600");
    check(lives == 2'd3, "no extra life before the threshold");
    frames(POWER - FLASH - 3);
    check(frightened && flash, "frightened ghosts flash near the end");
    frames(6);
    check(!frightened && !flash, "power pellet runs out");
    ghost_frightened = 4'b0000;

    // ---- BCD carries ----
    repeat (93) eat_pellet;
    check(score_bcd == 24'h004010, "BCD carry through several digits (3080 + 930 = 4010)");

    // ---- death ----
    touch(4'b0001);
    check(state === S_DYING && n_death == 1 && !run, "ghost catches pac-man");
    frames(40);
    check(death_anim && death_frame == 2'd0 && !ghosts_visible,
          "death animation starts, ghosts gone");
    frames(DEATH - 40);
    check(state === S_READY && lives == 2'd2, "back to ready with one life fewer");
    check(n_refill == 1, "death does not refill pellets");
    frames(READY);
    check(state === S_PLAYING, "ready after a death uses the short timer");
    repeat (50) eat_pellet;
    check(score_bcd == 24'h004510 && lives == 2'd3, "extra life at 4500 points");

    // ---- level clear ----
    maze_all_clear = 1;
    frames(1);
    maze_all_clear = 0;
    check(state === S_CLEAR && n_win == 1, "last pellet -> level clear");
    frames(CLEAR);
    check(state === S_READY && n_refill == 2, "level clear refills the maze");
    check(score_bcd == 24'h004510 && lives == 2'd3, "score and lives carry over");
    frames(READY);

    // ---- game over ----
    touch(4'b0010);
    frames(DEATH);
    frames(READY);
    touch(4'b0010);
    frames(DEATH);
    frames(READY);
    check(state === S_PLAYING && lives == 2'd1, "two more deaths, one life left");
    touch(4'b0100);
    frames(DEATH);
    check(state === S_GAME_OVER && show_game_over && start_screen, "last life -> game over");
    frames(GAMEOVER);
    check(state === S_ATTRACT, "game over times out to attract");

    // ---- new game from game over ----
    start_game;
    touch(4'b0001);
    frames(DEATH);
    frames(READY);
    touch(4'b0001);
    frames(DEATH);
    frames(READY);
    touch(4'b0001);
    frames(DEATH);
    check(state === S_GAME_OVER, "game over again");
    press_start;
    check(state === S_READY && score_bcd == 24'h0 && lives == 2'd3,
          "start on game over begins a new game");

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
