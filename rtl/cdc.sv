// Joey
// Clock domain crossing helpers

// Two flip-flop synchronizer for slow levels
module cdc_sync #(
    parameter int W = 1
) (
    input  logic         clk,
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

// Pulse crossing through a toggle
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
