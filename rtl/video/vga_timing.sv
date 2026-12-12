// Angel
// 640x480 at 60 Hz VGA timing
module vga_timing #(
    parameter int H_VISIBLE = 640,
    parameter int H_FRONT   = 16,
    parameter int H_SYNC    = 96,
    parameter int H_BACK    = 48,
    parameter int V_VISIBLE = 480,
    parameter int V_FRONT   = 10,
    parameter int V_SYNC    = 2,
    parameter int V_BACK    = 33
) (
    input  logic       clk_pix,
    input  logic       rst,
    output logic       hsync,
    output logic       vsync,
    output logic       active,
    output logic [9:0] x,
    output logic [9:0] y,
    output logic       frame_start
);
  localparam int H_TOTAL = H_VISIBLE + H_FRONT + H_SYNC + H_BACK;
  localparam int V_TOTAL = V_VISIBLE + V_FRONT + V_SYNC + V_BACK;

  always_ff @(posedge clk_pix) begin
    if (rst) begin
      x <= '0;
      y <= '0;
    end else if (x == 10'(H_TOTAL - 1)) begin
      x <= '0;
      y <= (y == 10'(V_TOTAL - 1)) ? '0 : y + 10'd1;
    end else begin
      x <= x + 10'd1;
    end
  end

  assign hsync  = ~((x >= 10'(H_VISIBLE + H_FRONT)) && (x < 10'(H_VISIBLE + H_FRONT + H_SYNC)));
  assign vsync  = ~((y >= 10'(V_VISIBLE + V_FRONT)) && (y < 10'(V_VISIBLE + V_FRONT + V_SYNC)));
  assign active = (x < 10'(H_VISIBLE)) && (y < 10'(V_VISIBLE));
  initial frame_start = 1'b0;
  always_ff @(posedge clk_pix)
    frame_start <= !rst && (x == 10'(H_TOTAL - 1)) && (y == 10'(V_VISIBLE - 1));
endmodule
