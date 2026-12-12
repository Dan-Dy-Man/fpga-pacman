// Angel
// Pixel clock for VGA: 48 MHz (SB_HFOSC in top.sv) -> PLL -> 25.125 MHz.
//   48 MHz / (DIVR+1 = 4) * (DIVF+1 = 67) / 2^(DIVQ = 5) = 25.125 MHz
// Also makes the video reset: held high until the PLL has been locked for
// 256 pixel clocks.
module pix_clock (
    input  logic clk48,
    output logic clk_pix,
    output logic locked,
    output logic rst
);
  SB_PLL40_CORE #(
      .FEEDBACK_PATH("SIMPLE"),
      .DIVR(4'b0011),
      .DIVF(7'b1000010),
      .DIVQ(3'b101),
      .FILTER_RANGE(3'b001)
  ) u_pll (
      .REFERENCECLK(clk48),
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
