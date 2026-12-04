`timescale 1ns / 1ps
module nes_controller_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  logic nes_latch, nes_clock, nes_data;
  logic [7:0] btn;
  logic [7:0] pressed = 8'h00;
  logic [7:0] sr = 8'hFF;
  assign nes_data = sr[7];
  always @(posedge nes_latch) sr <= ~pressed;
  always @(posedge nes_clock) sr <= {sr[6:0], 1'b1};

  nes_controller dut (
      .clk(clk),
      .nes_data(nes_data),
      .nes_latch(nes_latch),
      .nes_clock(nes_clock),
      .btn(btn)
  );

  int errors = 0;

  task automatic check(input logic [7:0] pattern);
    pressed = pattern;
    @(posedge nes_latch);
    #200_000;
    if (btn === pattern) $display("PASS  pressed=%b  btn=%b", pattern, btn);
    else begin
      $display("FAIL  pressed=%b  btn=%b", pattern, btn);
      errors++;
    end
  endtask

  initial begin
    $dumpvars(0, nes_latch, nes_clock, nes_data, btn);

    check(8'b0000_0000);
    for (int i = 0; i < 8; i++) check(8'(8'd1 << i));
    check(8'b1111_1111);
    check(8'b1001_0101);
    check(8'b0000_0000);

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
