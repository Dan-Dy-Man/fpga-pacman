module wave_voice (
    input  logic        clk,
    input  logic        tick,
    input  logic [19:0] freq_word,
    input  logic [ 5:0] volume,
    output logic [ 7:0] out
);
  logic [19:0] phase;
  logic [ 4:0] idx;
  logic [ 3:0] wave;

  assign idx  = phase[19:15];
  assign wave = idx[4] ? ~idx[3:0] : idx[3:0];

  initial begin
    phase = '0;
    out   = '0;
  end

  always_ff @(posedge clk) begin
    if (tick) begin
      phase <= phase + freq_word;
      out   <= wave * volume;
    end
  end
endmodule
