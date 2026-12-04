// Joey
// change if needed I just included everything that I think 
// would be used, everything from the proposal
module top (
    input  logic       clk,        // may not be used, angel's choice if he uses
    output logic       vga_hsync,
    vga_vsync,  // video
    output logic [2:0] vga_rgb,
    output logic       i2s_bclk,
    i2s_lrck,
    i2s_data,  // audio
    input  logic       nes_data,   // controls, replacing the joystick since we using nes now
    output logic       nes_latch,
    nes_clock,
    output logic [2:0] led         // for the lives
);

  // Input from NES Controller - Daniel
  logic clk48;
  SB_HFOSC #(
      .CLKHF_DIV("0b00")
  ) u_hfosc (
      .CLKHFPU(1'b1),
      .CLKHFEN(1'b1),
      .CLKHF  (clk48)
  );

  logic [7:0] nes_btn;
  logic [1:0] dir_req;
  logic       dir_valid;
  logic       start_pressed;

  nes_controller u_nes (
      .clk(clk48),
      .nes_data(nes_data),
      .nes_latch(nes_latch),
      .nes_clock(nes_clock),
      .btn(nes_btn)
  );

  joystick u_joystick (
      .clk(clk48),
      .up(nes_btn[3]),
      .down(nes_btn[2]),
      .left(nes_btn[1]),
      .right(nes_btn[0]),
      .dir_req(dir_req),
      .dir_valid(dir_valid)
  );

  assign start_pressed = nes_btn[4];   // This is the start button now that we have a NES controller - Daniel


endmodule
