// Example testbench stub
// use when neeeded
`timescale 1ns / 1ps
module vga_timing_tb;
  logic clk_pix = 0;
  always #20 clk_pix = ~clk_pix;
  logic hsync, vsync, active;
  logic [9:0] x, y;
  vga_timing dut (
      .clk_pix(clk_pix),
      .hsync(hsync),
      .vsync(vsync),
      .active(active),
      .x(x),
      .y(y)
  );
  initial begin
    $dumpfile("build/vga_timing.vcd");
    $dumpvars(0, vga_timing_tb);
    #20000000 $finish;
  end
endmodule
