`timescale 1ns / 1ps
module joystick_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  logic up = 0, down = 0, left = 0, right = 0;
  logic [1:0] dir_req;
  logic       dir_valid;

  joystick dut (
      .clk(clk),
      .up(up),
      .down(down),
      .left(left),
      .right(right),
      .dir_req(dir_req),
      .dir_valid(dir_valid)
  );

  int errors = 0;

  task automatic expect_state(input [1:0] want_dir, input want_valid, input string what);
    repeat (4) @(posedge clk);
    if (dir_req === want_dir && dir_valid === want_valid) $display("PASS  %s", what);
    else begin
      $display("FAIL  %s: dir_req=%0d (want %0d) dir_valid=%b (want %b)", what, dir_req, want_dir,
               dir_valid, want_valid);
      errors++;
    end
  endtask

  initial begin
    $dumpvars(0, joystick_tb);

    up = 1;
    expect_state(2'd0, 1'b1, "up pressed");
    up = 0;
    expect_state(2'd0, 1'b0, "up released, direction is remembered");
    left = 1;
    expect_state(2'd2, 1'b1, "left pressed");
    right = 1;
    expect_state(2'd3, 1'b1, "right pressed while left held, newest wins");
    right = 0;
    expect_state(2'd2, 1'b1, "right released, falls back to left");
    left = 0;
    expect_state(2'd2, 1'b0, "all released");

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
