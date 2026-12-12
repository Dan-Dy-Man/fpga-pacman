// David
// Maze tile ROM with an eaten bit per tile, a render port and a game port
module maze_map #(
    parameter [5:0] MAZE_ROW0 = 6'd3,
    parameter [9:0] TOTAL_PELLETS = 10'd244
) (
    input logic clk,

    input  logic [4:0] tile_x,
    input  logic [5:0] tile_y,
    output logic [7:0] tile_idx,

    input  logic [4:0] q_x,
    input  logic [4:0] q_y,
    output logic [7:0] q_tile,
    output logic       q_wall,
    output logic       q_door,
    output logic       q_pellet,
    output logic       q_power,

    input logic       clear_en,
    input logic [4:0] clear_x,
    input logic [4:0] clear_y,

    input  logic       restore,
    output logic       busy,
    output logic [9:0] pellets_left,
    output logic       all_clear
);

  localparam MAZE_W = 28;
  localparam MAZE_H = 31;
  localparam LAST   = MAZE_W * MAZE_H - 1;

  function automatic [9:0] maze_addr(input [4:0] x, input [4:0] y);
    logic [9:0] yy;
    begin
      yy = {5'b0, y};
      maze_addr = (yy << 5) - (yy << 2) + {5'b0, x};
    end
  endfunction

  logic [7:0] rom[0:LAST];
  logic eaten[0:1023];
  integer i;

  initial begin
    $readmemh("rtl/game/maze.hex", rom);
    for (i = 0; i < 1024; i = i + 1) eaten[i] = 1'b0;
  end

  // Addresses
  wire [5:0] r_row = tile_y - MAZE_ROW0;
  wire r_ok = (tile_y >= MAZE_ROW0) && (r_row < MAZE_H) && (tile_x < MAZE_W);
  wire [9:0] r_addr = r_ok ? maze_addr(tile_x, r_row[4:0]) : 10'd0;

  wire q_ok = (q_x < MAZE_W) && (q_y < MAZE_H);
  wire [9:0] q_addr = q_ok ? maze_addr(q_x, q_y) : 10'd0;

  // Reads
  logic [7:0] r_rom, q_rom;
  logic r_eaten, q_eaten, r_ok_d, q_ok_d;

  always_ff @(posedge clk) begin
    r_rom   <= rom[r_addr];
    r_eaten <= eaten[r_addr];
    r_ok_d  <= r_ok;
    q_rom   <= rom[q_addr];
    q_eaten <= eaten[q_addr];
    q_ok_d  <= q_ok;
  end

  assign tile_idx = (r_ok_d && !r_eaten) ? r_rom : 8'h00;
  assign q_tile   = (q_ok_d && !q_eaten) ? q_rom : 8'h00;

  assign q_wall   = (q_tile >= 8'h04);
  assign q_door   = (q_tile == 8'h03);
  assign q_pellet = (q_tile == 8'h01);
  assign q_power  = (q_tile == 8'h02);

  // Pellet clear and restore
  logic       sweeping;
  logic [9:0] sweep_addr;

  initial begin
    sweeping     = 1'b1;
    sweep_addr   = 10'd0;
    pellets_left = TOTAL_PELLETS;
  end

  always_ff @(posedge clk) begin
    if (sweeping) begin
      eaten[sweep_addr] <= 1'b0;
      if (sweep_addr == LAST) sweeping <= 1'b0;
      else sweep_addr <= sweep_addr + 10'd1;
    end else if (restore) begin
      sweeping     <= 1'b1;
      sweep_addr   <= 10'd0;
      pellets_left <= TOTAL_PELLETS;
    end else if (clear_en) begin
      eaten[maze_addr(clear_x, clear_y)] <= 1'b1;
      if (pellets_left != 10'd0) pellets_left <= pellets_left - 10'd1;
    end
  end

  assign busy      = sweeping;
  assign all_clear = (pellets_left == 10'd0) && !sweeping;

endmodule
