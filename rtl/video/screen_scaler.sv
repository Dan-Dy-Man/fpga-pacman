// Angel
// Maps the 640x480 scan onto the 224x288 game screen at 1.5x, centered
module screen_scaler #(
    parameter int SCR_W = 224,
    parameter int SCR_H = 288,
    parameter int SCALE_NUM = 3,
    parameter int SCALE_DEN = 2,
    parameter int VIS_W = 640,
    parameter int VIS_H = 480,
    parameter int OUT_W = SCR_W * SCALE_NUM / SCALE_DEN,
    parameter int OUT_H = SCR_H * SCALE_NUM / SCALE_DEN,
    parameter int X0 = (VIS_W - OUT_W) / 2,
    parameter int Y0 = (VIS_H - OUT_H) / 2
) (
    input  logic       clk_pix,
    input  logic [9:0] x,
    input  logic [9:0] y,
    output logic [7:0] gx,
    output logic [8:0] gy,
    output logic       on
);
  localparam int AW = 4;

  initial begin
    gx = 8'd0;
    gy = 9'd0;
    on = 1'b0;
  end

  // Horizontal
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

  // Vertical, once per line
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
