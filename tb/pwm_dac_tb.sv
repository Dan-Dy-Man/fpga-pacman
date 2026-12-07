`timescale 1ns / 1ps
module pwm_dac_tb;
  logic clk = 0;
  always #10 clk = ~clk;

  logic [9:0] sample = '0;
  logic sample_tick, pwm_out;

  pwm_dac #(
      .W(10)
  ) dut (
      .clk(clk),
      .sample(sample),
      .sample_tick(sample_tick),
      .pwm_out(pwm_out)
  );

  int errors = 0;
  time t0, t1;

  task automatic check_period();
    @(posedge sample_tick);
    t0 = $time;
    @(posedge sample_tick);
    t1 = $time;
    if (t1 - t0 == 20480) $display("PASS  sample_tick every 1024 clocks");
    else begin
      $display("FAIL  sample_tick spacing is %0d ns, expected 20480", t1 - t0);
      errors++;
    end
  endtask

  task automatic check_duty(input int v);
    int high;
    sample = 10'(v);
    @(posedge sample_tick);
    high = 0;
    repeat (1024) begin
      @(negedge clk);
      if (pwm_out) high++;
    end
    if (high == v) $display("PASS  sample=%0d  pwm high for %0d of 1024 clocks", v, high);
    else begin
      $display("FAIL  sample=%0d  pwm high for %0d of 1024 clocks", v, high);
      errors++;
    end
  endtask

  initial begin
    $dumpvars(0, pwm_dac_tb);

    check_period();
    check_duty(0);
    check_duty(1);
    check_duty(256);
    check_duty(512);
    check_duty(768);
    check_duty(1000);
    check_duty(1023);

    if (errors == 0) $display("ALL TESTS PASSED");
    else $display("%0d TEST(S) FAILED", errors);
    $finish;
  end
endmodule
