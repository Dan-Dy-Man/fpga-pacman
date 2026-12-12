// Daniel
// D-pad direction request
module joystick (
    input  logic       clk,
    input  logic       up,
    down,
    left,
    right,
    output logic [1:0] dir_req,
    output logic       dir_valid
);
  logic [3:0] now, prev, fresh;

  always_comb begin
    now   = {right, left, down, up};
    fresh = now & ~prev;
  end

  initial begin
    prev = 4'b0000;
    dir_req = 2'd3;
    dir_valid = 1'b0;
  end

  always_ff @(posedge clk) begin
    prev      <= now;
    dir_valid <= |now;

    if (|fresh) begin
      if (fresh[0]) dir_req <= 2'd0;
      else if (fresh[1]) dir_req <= 2'd1;
      else if (fresh[2]) dir_req <= 2'd2;
      else dir_req <= 2'd3;
    end else if (|now && !now[dir_req]) begin

      if (now[0]) dir_req <= 2'd0;
      else if (now[1]) dir_req <= 2'd1;
      else if (now[2]) dir_req <= 2'd2;
      else dir_req <= 2'd3;
    end
  end
endmodule
