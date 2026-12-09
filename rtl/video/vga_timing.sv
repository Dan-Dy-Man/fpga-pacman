// Angel
// 640x480 @ 60 Hz VGA timing.  Pixel clock 25.175 MHz nominal; the 25.125 MHz
// the UPduino PLL makes is close enough for monitors.
//
//   horizontal (pixel clocks): 640 visible | 16 front porch | 96 sync | 48 back porch = 800
//   vertical   (lines):        480 visible | 10 front porch |  2 sync | 33 back porch = 525
//   hsync and vsync are active LOW in this mode.
//
// The parameters ARE the 640x480 mode; leave them alone in the real design.
// They only exist so a testbench can make a tiny version with small waveforms.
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
    input  logic       rst,          // synchronous, active high
    output logic       hsync,        // active low
    output logic       vsync,        // active low
    output logic       active,       // 1 inside the 640x480 picture
    output logic [9:0] x,            // 0..799, visible when < 640
    output logic [9:0] y,            // 0..524, visible when < 480
    output logic       frame_start   // 1-clock pulse at x = 0, y = 480 (start of vblank)
);
  localparam int H_TOTAL = H_VISIBLE + H_FRONT + H_SYNC + H_BACK;  // 800
  localparam int V_TOTAL = V_VISIBLE + V_FRONT + V_SYNC + V_BACK;  // 525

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

  assign hsync = ~((x >= 10'(H_VISIBLE + H_FRONT)) && (x < 10'(H_VISIBLE + H_FRONT + H_SYNC)));
  assign vsync = ~((y >= 10'(V_VISIBLE + V_FRONT)) && (y < 10'(V_VISIBLE + V_FRONT + V_SYNC)));
  assign active = (x < 10'(H_VISIBLE)) && (y < 10'(V_VISIBLE));
  assign frame_start = (x == 10'd0) && (y == 10'(V_VISIBLE));
endmodule
