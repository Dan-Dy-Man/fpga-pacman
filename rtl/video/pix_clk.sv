// Angel
// Pixel clock for VGA: the UPduino's 12 MHz crystal oscillator -> PLL -> 25.125 MHz.
//   12 MHz / (DIVR+1 = 1) * (DIVF+1 = 67) / 2^(DIVQ = 5) = 25.125 MHz   (VCO 804 MHz)
// The crystal is used instead of the internal 48 MHz oscillator (SB_HFOSC):
// HFOSC jitters, the PLL passes that on, and the picture wobbles sideways.
//
// clk12_pad must come STRAIGHT from the top-level input port on pin 35
// (the PLL's dedicated input pad), no logic in between.
// UPduino 3.x: the 12 MHz oscillator reaches pin 35 only when the board's
// OSC jumper is closed, or with a wire from the "12M" header pin to pin 35.
//
// Also makes the video reset: held high until the PLL has been locked for
// 256 pixel clocks.
module pix_clock (
    input  logic clk12_pad,  // top-level port on pin 35
    output logic clk_pix,
    output logic locked,
    output logic rst
);
  SB_PLL40_PAD #(
      .FEEDBACK_PATH("SIMPLE"),
      .DIVR(4'b0000),
      .DIVF(7'b1000010),
      .DIVQ(3'b101),
      .FILTER_RANGE(3'b001)
  ) u_pll (
      .PACKAGEPIN(clk12_pad),
      .PLLOUTGLOBAL(clk_pix),
      .LOCK(locked),
      .RESETB(1'b1),
      .BYPASS(1'b0)
  );

  logic [7:0] cnt = 8'd0;
  initial rst = 1'b1;
  always_ff @(posedge clk_pix) begin
    if (!locked) begin
      cnt <= 8'd0;
      rst <= 1'b1;
    end else if (cnt != 8'hFF) begin
      cnt <= cnt + 8'd1;
    end else begin
      rst <= 1'b0;
    end
  end
endmodule