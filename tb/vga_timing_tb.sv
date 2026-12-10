// Angel - self-checking testbench for rtl/video/vga_timing.sv
//
//   apio sim tb/vga_timing_tb.sv        (prints a PASS / FAIL report)
//
// Also works on EDA Playground: testbench.sv = this file, design.sv =
// rtl/video/vga_timing.sv, simulator Icarus Verilog 12.
//
// Two copies of vga_timing run side by side:
//   full : real 640x480 timing, checked every clock for 2 frames, NOT dumped
//          to the waveform (420,000 clocks per frame is too much to view).
//   mini : same design with tiny numbers (16x12 visible, 24 clocks per line,
//          17 lines per frame).  Same checks, and its signals are what the
//          waveform shows: every porch and sync pulse fits on one screen.
//
// Checked (full size):
//   line  = 640 visible + 16 front porch + 96 sync + 48 back porch = 800 clocks
//   frame = 480 visible + 10 front porch +  2 sync + 33 back porch = 525 lines
//   hsync / vsync active LOW, vsync changes only at the start of a line,
//   active only inside the picture, frame_start once per frame at (0, 480),
//   counters back to 0 on reset.
`timescale 1ns / 1ps

// ----------------------------------------------------------------------------
// Checker: watches one vga_timing instance and counts errors.
// It samples on the FALLING clock edge, half a cycle after the design changes
// on the rising edge, so there are no race conditions.
// ----------------------------------------------------------------------------
module timing_checker #(
    parameter string NAME = "dut",
    parameter int H_VISIBLE = 640, parameter int H_FRONT = 16,
    parameter int H_SYNC    = 96,  parameter int H_BACK  = 48,
    parameter int V_VISIBLE = 480, parameter int V_FRONT = 10,
    parameter int V_SYNC    = 2,   parameter int V_BACK  = 33
) (
    input logic       clk,
    input logic       rst,
    input logic [9:0] hcount,       // = vga_timing x
    input logic [9:0] vcount,       // = vga_timing y
    input logic       hsync,
    input logic       vsync,
    input logic       active,
    input logic       frame_start
);
    localparam int H_TOTAL = H_VISIBLE + H_FRONT + H_SYNC + H_BACK;
    localparam int V_TOTAL = V_VISIBLE + V_FRONT + V_SYNC + V_BACK;

    int errors = 0;
    int checks = 0;
    int frames_done = 0;

    task automatic check(input bit ok, input string what);
        checks++;
        if (!ok) begin
            errors++;
            if (errors <= 10)
                $display("  [%s] ERROR @ %0.3f ms (h=%0d v=%0d): %s",
                         NAME, $realtime / 1.0e6, hcount, vcount, what);
        end
    endtask

    logic prev_hsync = 1'b1, prev_vsync = 1'b1;
    int   clk_count          = 0;
    int   last_hs_fall       = -1;
    int   hs_fall_clk        = 0;
    int   last_vs_fall       = -1;
    int   vs_fall_clk        = 0;
    int   active_in_line     = 0;
    int   active_lines       = 0;
    int   frame_start_pulses = 0;
    bit   started            = 0;   // first wrap seen -> frame counts valid

    int   meas_line_len = -1, meas_hs_width = -1, meas_hs_start = -1;
    int   meas_frame_len = -1, meas_vs_width = -1, meas_vs_start = -1;
    int   meas_active_px = -1, meas_active_lines = -1;

    always @(negedge clk) begin
        if (!rst) begin
            clk_count++;

            check(hcount < H_TOTAL, "hcount out of range");
            check(vcount < V_TOTAL, "vcount out of range");
            check(active == ((hcount < H_VISIBLE) && (vcount < V_VISIBLE)),
                  "active does not match the visible area");
            check(hsync == !((hcount >= H_VISIBLE + H_FRONT) &&
                             (hcount <  H_VISIBLE + H_FRONT + H_SYNC)),
                  "hsync has the wrong value for this hcount");
            check(vsync == !((vcount >= V_VISIBLE + V_FRONT) &&
                             (vcount <  V_VISIBLE + V_FRONT + V_SYNC)),
                  "vsync has the wrong value for this vcount");

            if (frame_start) begin
                frame_start_pulses++;
                check(hcount == 0 && vcount == V_VISIBLE, "frame_start pulsed at the wrong place");
            end

            // hsync: where it starts, how wide, distance between pulses
            if (prev_hsync && !hsync) begin
                meas_hs_start = hcount;
                check(hcount == H_VISIBLE + H_FRONT, "hsync fell at the wrong hcount");
                if (last_hs_fall >= 0) begin
                    meas_line_len = clk_count - last_hs_fall;
                    check(meas_line_len == H_TOTAL, "wrong line length");
                end
                last_hs_fall = clk_count;
                hs_fall_clk  = clk_count;
            end
            if (!prev_hsync && hsync) begin
                meas_hs_width = clk_count - hs_fall_clk;
                check(meas_hs_width == H_SYNC, "wrong hsync pulse width");
            end

            // visible pixels per line
            if (active) active_in_line++;
            if (hcount == H_TOTAL - 1) begin
                if (active_in_line > 0) begin
                    meas_active_px = active_in_line;
                    check(active_in_line == H_VISIBLE, "wrong number of visible pixels in a line");
                    active_lines++;
                end
                active_in_line = 0;
            end

            // vsync: where it starts, how wide, distance between pulses
            if (prev_vsync && !vsync) begin
                meas_vs_start = vcount;
                check(vcount == V_VISIBLE + V_FRONT, "vsync fell at the wrong line");
                check(hcount == 0, "vsync did not change at the start of a line");
                if (last_vs_fall >= 0) begin
                    meas_frame_len = clk_count - last_vs_fall;
                    check(meas_frame_len == H_TOTAL * V_TOTAL, "wrong frame length");
                end
                last_vs_fall = clk_count;
                vs_fall_clk  = clk_count;
            end
            if (!prev_vsync && vsync) begin
                meas_vs_width = (clk_count - vs_fall_clk) / H_TOTAL;
                check(clk_count - vs_fall_clk == V_SYNC * H_TOTAL, "wrong vsync pulse width");
                check(hcount == 0, "vsync did not change at the start of a line");
            end

            // a frame ends when the counters are about to wrap to (0,0)
            if (hcount == H_TOTAL - 1 && vcount == V_TOTAL - 1) begin
                if (started) begin
                    meas_active_lines = active_lines;
                    check(active_lines == V_VISIBLE, "wrong number of visible lines");
                    check(frame_start_pulses == 1, "frame_start did not pulse exactly once");
                    frames_done++;
                end
                started            = 1;
                active_lines       = 0;
                frame_start_pulses = 0;
            end

            prev_hsync = hsync;
            prev_vsync = vsync;
        end
    end

    task report();
        $display("");
        $display("  [%s]  %0dx%0d", NAME, H_VISIBLE, V_VISIBLE);
        $display("  measured                    expected   got");
        $display("  line length (clocks)        %8d   %0d", H_TOTAL, meas_line_len);
        $display("  visible pixels per line     %8d   %0d", H_VISIBLE, meas_active_px);
        $display("  hsync starts at hcount      %8d   %0d", H_VISIBLE + H_FRONT, meas_hs_start);
        $display("  hsync width (clocks)        %8d   %0d", H_SYNC, meas_hs_width);
        $display("  frame length (clocks)       %8d   %0d", H_TOTAL * V_TOTAL, meas_frame_len);
        $display("  visible lines per frame     %8d   %0d", V_VISIBLE, meas_active_lines);
        $display("  vsync starts at vcount      %8d   %0d", V_VISIBLE + V_FRONT, meas_vs_start);
        $display("  vsync width (lines)         %8d   %0d", V_SYNC, meas_vs_width);
        $display("  frames checked: %0d, checks: %0d, errors: %0d", frames_done, checks, errors);
    endtask
endmodule

// ----------------------------------------------------------------------------
// Top-level testbench
// ----------------------------------------------------------------------------
module vga_timing_tb;

    logic clk = 1'b0;
    logic rst = 1'b1;

    // 25.125 MHz pixel clock (what the UPduino PLL makes) -> 39.8 ns period
    always #19.9 clk = ~clk;

    // ---------------- full-size 640x480 (checked, not in waveform) ----------
    logic [9:0] f_hcount, f_vcount;
    logic       f_hsync, f_vsync, f_active, f_frame_start;

    vga_timing full (
        .clk_pix(clk), .rst(rst), .x(f_hcount), .y(f_vcount),
        .hsync(f_hsync), .vsync(f_vsync), .active(f_active), .frame_start(f_frame_start)
    );
    timing_checker #(.NAME("full 640x480")) chk_full (
        .clk(clk), .rst(rst), .hcount(f_hcount), .vcount(f_vcount),
        .hsync(f_hsync), .vsync(f_vsync), .active(f_active), .frame_start(f_frame_start)
    );

    // ---------------- mini 16x12 (checked AND in the waveform) --------------
    // (hcount / vcount are the mini copy's x / y outputs)
    // line:  16 visible | 2 front porch | 4 sync | 2 back porch = 24 clocks
    // frame: 12 visible | 1 front porch | 2 sync | 2 back porch = 17 lines
    localparam int MH_VIS = 16, MH_FP = 2, MH_SYNC = 4, MH_BP = 2;
    localparam int MV_VIS = 12, MV_FP = 1, MV_SYNC = 2, MV_BP = 2;

    logic [9:0] hcount, vcount;
    logic       hsync, vsync, active, frame_start;

    vga_timing #(
        .H_VISIBLE(MH_VIS), .H_FRONT(MH_FP), .H_SYNC(MH_SYNC), .H_BACK(MH_BP),
        .V_VISIBLE(MV_VIS), .V_FRONT(MV_FP), .V_SYNC(MV_SYNC), .V_BACK(MV_BP)
    ) mini (
        .clk_pix(clk), .rst(rst), .x(hcount), .y(vcount),
        .hsync(hsync), .vsync(vsync), .active(active), .frame_start(frame_start)
    );
    timing_checker #(
        .NAME("mini 16x12"),
        .H_VISIBLE(MH_VIS), .H_FRONT(MH_FP), .H_SYNC(MH_SYNC), .H_BACK(MH_BP),
        .V_VISIBLE(MV_VIS), .V_FRONT(MV_FP), .V_SYNC(MV_SYNC), .V_BACK(MV_BP)
    ) chk_mini (
        .clk(clk), .rst(rst), .hcount(hcount), .vcount(vcount),
        .hsync(hsync), .vsync(vsync), .active(active), .frame_start(frame_start)
    );

    // ---------------- waveform: only the mini copy, ~3.5 frames -------------
    initial begin
        // apio sets the file name; elsewhere Icarus writes dump.vcd
        $dumpvars(1, vga_timing_tb.clk, vga_timing_tb.rst, vga_timing_tb.hcount,
                  vga_timing_tb.vcount, vga_timing_tb.hsync, vga_timing_tb.vsync,
                  vga_timing_tb.active, vga_timing_tb.frame_start);
        wait (chk_mini.frames_done == 3);
        @(posedge clk);
        $dumpoff;      // nothing more is written; the file stays small
    end

    // ---------------- stimulus ----------------
    initial begin
        $display("==== vga_timing_tb ====");
        repeat (5) @(posedge clk);
        #1;
        if (f_hcount != 0 || f_vcount != 0 || hcount != 0 || vcount != 0)
            $display("  ERROR: counters are not 0 during reset");
        @(negedge clk) rst = 1'b0;

        // full size needs 1 partial + 2 whole frames (~50 ms of sim time)
        wait (chk_full.frames_done == 2);
        repeat (10) @(posedge clk);

        chk_full.report();
        chk_mini.report();

        // reset in the middle of a frame must clear the counters
        wait (f_vcount == 100 && f_hcount == 300);
        @(negedge clk) rst = 1'b1;
        @(posedge clk); #1;
        chk_full.check(f_hcount == 0 && f_vcount == 0, "reset did not clear the counters");

        $display("");
        if (chk_full.errors == 0 && chk_mini.errors == 0)
            $display("  PASS: %0d checks, 0 errors", chk_full.checks + chk_mini.checks);
        else
            $display("  FAIL: %0d errors", chk_full.errors + chk_mini.errors);
        $display("==============================");
        $finish;
    end

    initial begin
        #100_000_000;  // 100 ms safety net
        $display("  FAIL: timeout - frames never completed (counters stuck?)");
        $finish;
    end
endmodule