`timescale 1ns / 1ps
module hud_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  logic [4:0] tile_x = 0;
  logic [5:0] tile_y = 0;
  logic [7:0] maze_tile_idx = 8'h01, tile_idx;
  logic [23:0] score_bcd = 24'h012340;
  logic [ 1:0] lives = 2'd3;
  logic show_ready = 0, show_game_over = 0, show_press_start = 0;

  hud dut (
      .clk(clk),
      .tile_x(tile_x),
      .tile_y(tile_y),
      .maze_tile_idx(maze_tile_idx),
      .tile_idx(tile_idx),
      .score_bcd(score_bcd),
      .lives(lives),
      .show_ready(show_ready),
      .show_game_over(show_game_over),
      .show_press_start(show_press_start)
  );

  int errors = 0;

  // ask for one tile, wait the 1 clock of latency, compare
  task automatic expect_tile(input int x, input int y, input logic [7:0] want, input string what);
    @(negedge clk);
    tile_x = 5'(x);
    tile_y = 6'(y);
    @(negedge clk);
    if (tile_idx === want) $display("PASS %s", what);
    else begin
      $display("FAIL %s: tile (%0d,%0d) = %h, want %h", what, x, y, tile_idx, want);
      errors++;
    end
  endtask

  // read a whole row back as text, for the messages
  function automatic string tile_char(input logic [7:0] t);
    case (t)
      8'h1D:   return "O";
      8'h27:   return "A";
      8'h28:   return "C";
      8'h29:   return "D";
      8'h2A:   return "E";
      8'h2B:   return "G";
      8'h2C:   return "H";
      8'h2D:   return "M";
      8'h2E:   return "P";
      8'h2F:   return "R";
      8'h30:   return "S";
      8'h31:   return "T";
      8'h32:   return "U";
      8'h33:   return "V";
      8'h34:   return "Y";
      8'h35:   return "!";
      8'h1E:   return "1";
      8'h1F:   return "2";
      8'h20:   return "3";
      8'h21:   return "4";
      8'h22:   return "5";
      8'h23:   return "6";
      8'h24:   return "7";
      8'h25:   return "8";
      8'h26:   return "9";
      default: return ".";
    endcase
  endfunction

  task automatic expect_row(input int y, input int x0, input int x1, input string want,
                            input string what);
    string got;
    got = "";
    for (int x = x0; x <= x1; x++) begin
      @(negedge clk);
      tile_x = 5'(x);
      tile_y = 6'(y);
      @(negedge clk);
      got = {got, tile_char(tile_idx)};
    end
    if (got == want) $display("PASS %s: \"%s\"", what, got);
    else begin
      $display("FAIL %s: \"%s\", want \"%s\"", what, got, want);
      errors++;
    end
  endtask

  initial begin
    $dumpvars(0, hud_tb);
    maze_tile_idx = 8'h00;
    expect_row(0, 2, 6, "SCORE", "score label");
    expect_row(1, 1, 8, "..1234O.", "score right-aligned, leading zero blanked");
    score_bcd = 24'h000000;
    expect_row(1, 2, 7, "....OO", "zero score shows 00");
    score_bcd = 24'h999999;
    expect_row(1, 2, 7, "999999", "six digits");

    expect_row(20, 9, 18, "..........", "no message while playing");
    show_ready = 1;
    expect_row(20, 9, 18, "..READY!..", "READY!");
    show_ready = 0;
    show_game_over = 1;
    expect_row(20, 9, 18, "GAME.OVER.", "GAME OVER");
    show_game_over   = 0;
    show_press_start = 1;
    expect_row(20, 9, 18, "PUSH.START", "PUSH START");
    show_press_start = 0;

    expect_tile(2, 34, 8'h0F, "spare life icon 1");
    expect_tile(4, 34, 8'h0F, "spare life icon 2");
    lives = 2'd1;
    expect_tile(2, 34, 8'h00, "no spare life icons on the last life");

    maze_tile_idx = 8'h01;
    expect_tile(5, 10, 8'h01, "maze tiles pass through");
    show_ready = 1;
    expect_tile(10, 20, 8'h01, "maze shows through the gaps in a message");
    expect_tile(11, 20, 8'h2F, "message covers the maze");

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
