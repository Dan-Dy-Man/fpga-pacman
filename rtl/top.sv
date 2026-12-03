// Joey
// change if needed I just included everything that I think 
// would be used, everything from the proposal
module top (
    input  logic clk,           
    output logic vga_hsync, vga_vsync, // video
    output logic [2:0] vga_rgb,
    output logic i2s_bclk, i2s_lrck, i2s_data, //audio
    input  logic joy_up, joy_down, joy_left, joy_right, //controls
    input  logic btn_start,
    output logic [2:0] led     // lives
);

endmodule
