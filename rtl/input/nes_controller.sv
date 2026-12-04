// Daniel
// reads an NES controller 
module nes_controller #(
    parameter bit ACTIVE_LOW = 1'b1
) (
    input  logic       clk,
    input  logic       nes_data,
    output logic       nes_latch,
    output logic       nes_clock,
    output logic [7:0] btn
);

  logic [19:0] counter;
  initial counter = '0;
  always_ff @(posedge clk) counter <= counter + 1'b1;

  logic        NESclk;
  logic [10:0] NEScount;
  assign NESclk   = counter[8];
  assign NEScount = counter[19:9];

  initial begin
    nes_latch = 1'b0;
    nes_clock = 1'b0;
  end
  always_ff @(posedge clk) begin
    nes_latch <= (NEScount == 11'd0);
    nes_clock <= NESclk && (NEScount >= 11'd1) && (NEScount <= 11'd8);
  end

  logic d1, d2;
  initial begin
    d1 = 1'b0;
    d2 = 1'b0;
  end
  always_ff @(posedge clk) begin
    d1 <= nes_data;
    d2 <= d1;
  end

  logic sample_pt;
  logic [7:0] shift, raw;
  assign sample_pt = (counter[8:0] == 9'd255) && (NEScount >= 11'd1) && (NEScount <= 11'd8);

  initial begin
    shift = '0;
    raw   = '0;
  end
  always_ff @(posedge clk) begin
    if (sample_pt) begin
      shift <= {shift[6:0], d2};
      if (NEScount == 11'd8) raw <= {shift[6:0], d2};
    end
  end

  assign btn = ACTIVE_LOW ? ~raw : raw;
endmodule
