`timescale 1ns / 1ps
module maze_map_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  logic [4:0] tile_x = 0;
  logic [5:0] tile_y = 0;
  wire  [7:0] tile_idx;
  logic [4:0] q_x = 0, q_y = 0;
  wire [7:0] q_tile;
  wire q_wall, q_door, q_pellet, q_power;
  logic clear_en = 0;
  logic [4:0] clear_x = 0, clear_y = 0;
  logic restore = 0;
  wire busy, all_clear;
  wire [9:0] pellets_left;

  maze_map dut (.*);

  integer x, y, pel, walls, first_pel, errors;

  task scan;
    begin
      pel   = 0;
      walls = 0;
      for (y = 0; y < 31; y = y + 1)
      for (x = 0; x < 28; x = x + 1) begin
        q_x = x;
        q_y = y;
        repeat (2) @(posedge clk);
        #1;
        if (q_pellet || q_power) pel = pel + 1;
        if (q_wall) walls = walls + 1;
      end
    end
  endtask

  task clear_all;
    begin
      for (y = 0; y < 31; y = y + 1)
      for (x = 0; x < 28; x = x + 1) begin
        q_x = x;
        q_y = y;
        repeat (2) @(posedge clk);
        #1;
        if (q_pellet || q_power) begin
          clear_x  = x;
          clear_y  = y;
          clear_en = 1;
          @(posedge clk);
          #1 clear_en = 0;
        end
      end
    end
  endtask

  initial begin
    errors = 0;
    $dumpvars(0, maze_map_tb);

    wait (!busy);
    repeat (2) @(posedge clk);

    // 1. count what is in the maze
    scan;
    first_pel = pel;
    $display("maze: %0d pellets + power pellets, %0d wall tiles", pel, walls);
    if (pel != pellets_left) begin
      $display("FAIL: counted %0d but pellets_left = %0d. Set TOTAL_PELLETS to %0d", pel,
               pellets_left, pel);
      errors = errors + 1;
    end

    // 2. render port: maze row 0 must appear on screen row 3, nothing on row 2
    q_x = 5;
    q_y = 0;
    tile_x = 5;
    tile_y = 3;
    repeat (2) @(posedge clk);
    #1;
    if (tile_idx !== q_tile) begin
      $display("FAIL: render row 3 = %h but maze row 0 = %h", tile_idx, q_tile);
      errors = errors + 1;
    end
    tile_y = 2;
    repeat (2) @(posedge clk);
    #1;
    if (tile_idx !== 8'h00) begin
      $display("FAIL: row above maze should be blank, got %h", tile_idx);
      errors = errors + 1;
    end

    // 3. eat everything
    clear_all;
    scan;
    if (pel != 0 || pellets_left != 0 || !all_clear) begin
      $display("FAIL: after clearing, pel=%0d pellets_left=%0d all_clear=%b", pel, pellets_left,
               all_clear);
      errors = errors + 1;
    end

    // 4. restore for a new game
    restore = 1;
    @(posedge clk);
    #1 restore = 0;
    @(posedge clk);
    wait (!busy);
    repeat (2) @(posedge clk);
    scan;
    if (pel != first_pel || pellets_left != first_pel) begin
      $display("FAIL: after restore pel=%0d pellets_left=%0d (expected %0d)", pel, pellets_left,
               first_pel);
      errors = errors + 1;
    end

    if (errors == 0) $display("PASS");
    else $display("%0d check(s) FAILED", errors);
    $finish;
  end
endmodule
