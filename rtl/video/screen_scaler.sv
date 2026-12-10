// Angel
// Maps the 640x480 VGA scan onto the game screen.
//
// Game screen = 28 x 36 tiles of 8x8 = 224 x 288 game pixels (the layout David's
// maze_map uses: 3 rows on top, the 31-row maze, 2 rows at the bottom).
// 288 lines do not fit in 480 at 2x, so the screen is drawn at 1.5x
// (SCALE_NUM / SCALE_DEN = 3/2): 336 x 432 VGA pixels, centered.
// Each game pixel is 1 or 2 VGA pixels wide/tall, alternating (a 2-2-... pair
// of game pixels always covers exactly 3 VGA pixels).
//
//   gx = floor((x - X0) * SCALE_DEN / SCALE_NUM)     0..223
//   gy = floor((y - Y0) * SCALE_DEN / SCALE_NUM)     0..287
//
// No divider: gx is a counter that restarts at x = X0 and steps by the
// fraction with an accumulator; gy does the same once per line (at x = 0).
// Outputs are registered: they belong to the x, y of the previous clock.
module screen_scaler #(
    parameter int SCR_W = 224,      // game pixels
    parameter int SCR_H = 288,
    parameter int SCALE_NUM = 3,    // scale = NUM / DEN  (3/2, 2/1, 1/1 all work)
    parameter int SCALE_DEN = 2,
    parameter int VIS_W = 640,
    parameter int VIS_H = 480,
    // computed: screen size on the monitor and top-left corner (centered)
    parameter int OUT_W = SCR_W * SCALE_NUM / SCALE_DEN,
    parameter int OUT_H = SCR_H * SCALE_NUM / SCALE_DEN,
    parameter int X0 = (VIS_W - OUT_W) / 2,
    parameter int Y0 = (VIS_H - OUT_H) / 2
) (
    input  logic       clk_pix,
    input  logic [9:0] x,        // from vga_timing
    input  logic [9:0] y,
    output logic [7:0] gx,       // game pixel x (only meaningful when on = 1)
    output logic [8:0] gy,       // game pixel y
    output logic       on        // this VGA pixel is inside the game screen
);
  localparam int AW = 4;  // accumulator bits (SCALE_NUM must be < 8)

  // start values only matter for the first lines after power-up (and keep
  // simulation free of X); they are not needed for correct pictures.
  initial begin
    gx = 8'd0;
    gy = 9'd0;
    on = 1'b0;
  end

  // ---- horizontal: restarts at x = X0 ----
  logic [AW-1:0] accx = '0, accx_n;
  assign accx_n = accx + AW'(SCALE_DEN);
  always_ff @(posedge clk_pix) begin
    if (x == 10'(X0)) begin
      gx   <= 8'd0;
      accx <= '0;
    end else if (accx_n >= AW'(SCALE_NUM)) begin
      gx   <= gx + 8'd1;
      accx <= accx_n - AW'(SCALE_NUM);
    end else begin
      accx <= accx_n;
    end
  end

  // ---- vertical: updated once per line, at x = 0 (left of the screen area) ----
  logic [AW-1:0] accy = '0, accy_n;
  assign accy_n = accy + AW'(SCALE_DEN);
  always_ff @(posedge clk_pix) begin
    if (x == 10'd0) begin
      if (y == 10'(Y0)) begin
        gy   <= 9'd0;
        accy <= '0;
      end else if (accy_n >= AW'(SCALE_NUM)) begin
        gy   <= gy + 9'd1;
        accy <= accy_n - AW'(SCALE_NUM);
      end else begin
        accy <= accy_n;
      end
    end
  end

  always_ff @(posedge clk_pix)
    on <= (x >= 10'(X0)) && (x < 10'(X0 + OUT_W)) && (y >= 10'(Y0)) && (y < 10'(Y0 + OUT_H));
endmodule
