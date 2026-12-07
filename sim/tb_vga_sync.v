`timescale 1ns / 1ps
// tb_vga_sync.v - checks the 640x480 timing: line = 800 pixels with a 96-pixel hsync pulse,
// frame = 525 lines with a 2-line vsync pulse.
// pix_en is held at 1 here so one clock = one pixel and the test runs fast.
module tb_vga_sync;
    reg        clk = 0, rst = 1, pix_en = 1;
    wire [9:0] x, y;
    wire       hsync, vsync, video_on;
    integer    t, h_low, line_len, last_fall, frames_lines, errors = 0;
    reg        hs_d;

    vga_sync dut (.clk(clk), .rst(rst), .pix_en(pix_en), .x(x), .y(y),
                  .hsync(hsync), .vsync(vsync), .video_on(video_on));

    always #5 clk = ~clk;

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;
        h_low = 0;  last_fall = -1;  line_len = 0;  hs_d = 1;
        for (t = 0; t < 800 * 3; t = t + 1) begin
            @(negedge clk);
            if (!hsync && hs_d) begin
                if (last_fall >= 0) line_len = t - last_fall;
                last_fall = t;
            end
            if (!hsync && t < 800) h_low = h_low + 1;
            hs_d = hsync;
        end
        if (h_low !== 96)    begin errors = errors + 1; $display("FAIL: hsync low %0d, expected 96", h_low); end
        if (line_len !== 800) begin errors = errors + 1; $display("FAIL: line %0d, expected 800", line_len); end

        // jump through a whole frame and count vsync-low lines
        frames_lines = 0;
        for (t = 0; t < 800 * 525; t = t + 1) begin
            @(negedge clk);
            if (!vsync && x == 10'd0) frames_lines = frames_lines + 1;
        end
        if (frames_lines !== 2) begin errors = errors + 1; $display("FAIL: vsync low for %0d lines, expected 2", frames_lines); end

        if (errors == 0) $display("PASS: tb_vga_sync");
        $finish;
    end
endmodule
