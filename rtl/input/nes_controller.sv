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

  // NEScount in 1..8 using equality checks (no carry chain)
  logic in_win, is_last;
  assign in_win  = (NEScount[10:4] == 7'd0) &&
                   ((!NEScount[3] && (NEScount[2:0] != 3'd0)) || (NEScount[3:0] == 4'd8));
  assign is_last = (NEScount == 11'd8);

  initial begin
    nes_latch = 1'b0;
    nes_clock = 1'b0;
  end
  always_ff @(posedge clk) begin
    nes_latch <= (NEScount == 11'd0);
    nes_clock <= NESclk && in_win;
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

  // Registered sample_pt and last_pt keep compare logic off shift/raw CEN
  logic sample_pt, last_pt;
  logic [7:0] shift, raw;

  initial begin
    sample_pt = 1'b0;
    last_pt   = 1'b0;
    shift     = '0;
    raw       = '0;
  end
  always_ff @(posedge clk) begin
    sample_pt <= (counter[8:0] == 9'd254) && in_win;
    last_pt   <= is_last;
    if (sample_pt) begin
      shift <= {shift[6:0], d2};
      if (last_pt) raw <= {shift[6:0], d2};
    end
  end

  assign btn = ACTIVE_LOW ? ~raw : raw;
endmodule
