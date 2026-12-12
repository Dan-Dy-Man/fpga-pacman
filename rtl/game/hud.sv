// Joey
// HUD overlay for score, lives and messages on top of the maze tiles
module hud #(
    parameter logic [5:0] MSG_ROW   = 6'd20,
    parameter logic [5:0] LIVES_ROW = 6'd34
) (
    input logic clk,

    input  logic [4:0] tile_x,
    input  logic [5:0] tile_y,
    input  logic [7:0] maze_tile_idx,
    output logic [7:0] tile_idx,

    input logic [23:0] score_bcd,
    input logic [ 1:0] lives,
    input logic        show_ready,
    input logic        show_game_over,
    input logic        show_press_start
);
  localparam logic [7:0] T_0 = 8'h1D, T_O = 8'h1D, T_A = 8'h27, T_C = 8'h28, T_D = 8'h29,
      T_E = 8'h2A, T_G = 8'h2B, T_H = 8'h2C, T_M = 8'h2D, T_P = 8'h2E, T_R = 8'h2F,
      T_S = 8'h30, T_T = 8'h31, T_U = 8'h32, T_V = 8'h33, T_Y = 8'h34, T_BANG = 8'h35;
  localparam logic [7:0] T_LIFE = 8'h0F;
  localparam logic [7:0] NONE = 8'h00;

  // Score digits with leading zeros blanked
  function automatic logic [5:0] shown_digits(input logic [23:0] s);
    logic seen;
    seen = 1'b0;
    for (int k = 5; k >= 0; k--) begin
      seen = seen | (s[4*k+:4] != 4'd0);
      shown_digits[k] = seen || (k < 2);
    end
  endfunction

  logic [5:0] digit_shown;
  assign digit_shown = shown_digits(score_bcd);

  function automatic logic [7:0] score_tile(input logic [4:0] col);
    logic [2:0] k;
    k = 3'(5'd7 - col);
    if (col < 5'd2 || col > 5'd7 || !digit_shown[k]) score_tile = NONE;
    else score_tile = T_0 + {4'b0, score_bcd[4*k+:4]};
  endfunction

  // Text rows
  function automatic logic [7:0] score_label(input logic [4:0] col);
    case (col)
      5'd2: score_label = T_S;
      5'd3: score_label = T_C;
      5'd4: score_label = T_O;
      5'd5: score_label = T_R;
      5'd6: score_label = T_E;
      default: score_label = NONE;
    endcase
  endfunction

  function automatic logic [7:0] ready_text(input logic [4:0] col);
    case (col)
      5'd11:   ready_text = T_R;
      5'd12:   ready_text = T_E;
      5'd13:   ready_text = T_A;
      5'd14:   ready_text = T_D;
      5'd15:   ready_text = T_Y;
      5'd16:   ready_text = T_BANG;
      default: ready_text = NONE;
    endcase
  endfunction

  function automatic logic [7:0] game_over_text(input logic [4:0] col);
    case (col)
      5'd9: game_over_text = T_G;
      5'd10: game_over_text = T_A;
      5'd11: game_over_text = T_M;
      5'd12: game_over_text = T_E;
      5'd14: game_over_text = T_O;
      5'd15: game_over_text = T_V;
      5'd16: game_over_text = T_E;
      5'd17: game_over_text = T_R;
      default: game_over_text = NONE;
    endcase
  endfunction

  function automatic logic [7:0] press_start_text(input logic [4:0] col);
    case (col)
      5'd9: press_start_text = T_P;
      5'd10: press_start_text = T_U;
      5'd11: press_start_text = T_S;
      5'd12: press_start_text = T_H;
      5'd14: press_start_text = T_S;
      5'd15: press_start_text = T_T;
      5'd16: press_start_text = T_A;
      5'd17: press_start_text = T_R;
      5'd18: press_start_text = T_T;
      default: press_start_text = NONE;
    endcase
  endfunction

  function automatic logic [7:0] lives_tile(input logic [4:0] col);
    if (lives >= 2'd2 && col == 5'd2) lives_tile = T_LIFE;
    else if (lives >= 2'd3 && col == 5'd4) lives_tile = T_LIFE;
    else lives_tile = NONE;
  endfunction

  // Tile select, same 1 clock latency as maze_map
  logic [7:0] hud_tile;
  always_comb begin
    hud_tile = NONE;
    if (tile_y == 6'd0) hud_tile = score_label(tile_x);
    else if (tile_y == 6'd1) hud_tile = score_tile(tile_x);
    else if (tile_y == MSG_ROW) begin
      if (show_ready) hud_tile = ready_text(tile_x);
      else if (show_game_over) hud_tile = game_over_text(tile_x);
      else if (show_press_start) hud_tile = press_start_text(tile_x);
    end else if (tile_y == LIVES_ROW) hud_tile = lives_tile(tile_x);
  end

  logic [7:0] hud_q;
  initial hud_q = NONE;
  always_ff @(posedge clk) hud_q <= hud_tile;

  assign tile_idx = (hud_q != NONE) ? hud_q : maze_tile_idx;
endmodule
