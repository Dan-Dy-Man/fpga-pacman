// Pulse width modulation digital to analog converter 
module pwm_dac #(
    parameter int W = 8
) (
    input logic clk,
    input logic [W-1:0] sample,
    output logic sample_tick,
    output logic pwm_out
);
  logic [W-1:0] cnt, held;

  initial begin
    cnt = '0;
    held = '0;
    sample_tick = 1'b0;
    pwm_out = 1'b0;
  end

  always_ff @(posedge clk) begin
    cnt         <= cnt + 1'b1;
    sample_tick <= (cnt == '1);
    if (cnt == '1) held <= sample;
    pwm_out <= (cnt < held);
  end
endmodule
