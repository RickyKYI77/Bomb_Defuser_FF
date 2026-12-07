`timescale 1ns / 1ps
// tb_mod_wires.v - checks the real-wire level:
//   two different digits, a wrong wire gives one strike, both right wires solve the level.
module tb_mod_wires;
    reg        clk = 0, rst = 1, en = 0;
    reg  [3:0] a_sel = 4'd2, step_sel = 4'd4;      // digit1 = 2, gap = 5 -> digit2 = 7
    reg  [9:0] pulled_in = 10'd0;
    wire [3:0] d1, d2;
    wire [9:0] pulled;
    wire [1:0] hits;
    wire       solved, strike_p;
    integer    strikes_seen = 0, errors = 0, k;

    mod_wires dut (.clk(clk), .rst(rst), .en(en), .a_sel(a_sel), .step_sel(step_sel),
                   .pulled_in(pulled_in), .d1(d1), .d2(d2), .pulled(pulled), .hits(hits),
                   .solved(solved), .strike_p(strike_p));

    always #5 clk = ~clk;
    always @(posedge clk) if (strike_p) strikes_seen = strikes_seen + 1;

    task pull(input integer n); begin
        @(negedge clk) pulled_in[n] = 1'b1;
        repeat (4) @(negedge clk);
    end endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 0; en = 1;
        repeat (3) @(negedge clk);
        if (d1 !== 4'd2 || d2 !== 4'd7) begin errors = errors + 1; $display("FAIL: digits %0d %0d, expected 2 7", d1, d2); end

        pull(5);                                     // wrong wire (green)
        if (strikes_seen !== 1 || solved || hits !== 2'd0) begin errors = errors + 1; $display("FAIL: wrong wire"); end

        pull(2);                                     // first right wire (red)
        if (solved || hits !== 2'd1 || strikes_seen !== 1) begin errors = errors + 1; $display("FAIL: first right wire"); end

        pull(7);                                     // second right wire (violet)
        if (!solved || hits !== 2'd2 || strikes_seen !== 1) begin errors = errors + 1; $display("FAIL: second right wire"); end
        if (pulled !== 10'b0010100100) begin errors = errors + 1; $display("FAIL: pulled mask %b", pulled); end

        // digits must always differ, for every seed value
        for (k = 0; k < 256; k = k + 1) begin
            a_sel = k[7:4]; step_sel = k[3:0]; repeat (2) @(negedge clk);
            if (d1 === d2 || d1 > 4'd9 || d2 > 4'd9) begin errors = errors + 1; $display("FAIL: seed %0d gives %0d %0d", k, d1, d2); end
        end

        if (errors == 0) $display("PASS: tb_mod_wires");
        $finish;
    end
endmodule
