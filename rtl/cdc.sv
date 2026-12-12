// Joey
// Clock-domain crossing helpers for top.sv.
// Input and audio run on clk48 (internal oscillator), game and video on clk_pix (PLL).

// Level signals: two flip-flops in the destination clock.
// Only for slow levels (buttons, modes). For multi-bit values every bit is synced
// on its own, so a value that changes can read wrong for one clock.
module cdc_sync #(
    parameter int W = 1
) (
    input  logic         clk,  // destination clock
    input  logic [W-1:0] d,
    output logic [W-1:0] q
);
  logic [W-1:0] s1;
  initial begin
    s1 = '0;
    q  = '0;
  end
  always_ff @(posedge clk) begin
    s1 <= d;
    q  <= s1;
  end
endmodule

// 1-clock pulses: the source flips a toggle, the destination syncs it and
// turns each flip back into a 1-clock pulse. Works in either direction as long as
// pulses are a few destination clocks apart (game events are frames apart).
module pulse_cross (
    input  logic clk_src,
    input  logic pulse_src,
    input  logic clk_dst,
    output logic pulse_dst
);
  logic toggle;
  initial toggle = 1'b0;
  always_ff @(posedge clk_src) if (pulse_src) toggle <= ~toggle;

  logic [2:0] s;
  initial begin
    s = '0;
    pulse_dst = 1'b0;
  end
  always_ff @(posedge clk_dst) begin
    s <= {s[1:0], toggle};
    pulse_dst <= s[2] ^ s[1];
  end
endmodule
