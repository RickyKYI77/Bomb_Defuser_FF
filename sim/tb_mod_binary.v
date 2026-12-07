`timescale 1ns / 1ps
// tb_mod_binary.v - checks: wrong entry gives one strike pulse, right entry solves.
module tb_mod_binary;
    reg        clk = 0, rst = 1, en = 0, btnc_p = 0;
    reg  [3:0] seed4 = 4'd11, sw_bits = 4'd0;
    wire [3:0] number;
    wire       solved, strike_p;
    integer    strikes_seen = 0, errors = 0;

    mod_binary dut (.clk(clk), .rst(rst), .en(en), .seed4(seed4), .sw_bits(sw_bits),
                    .btnc_p(btnc_p), .number(number), .solved(solved), .strike_p(strike_p));

    always #5 clk = ~clk;                       // 100 MHz
    always @(posedge clk) if (strike_p) strikes_seen = strikes_seen + 1;

    task press; begin
        @(negedge clk) btnc_p = 1;
        @(negedge clk) btnc_p = 0;
        @(negedge clk);
    end endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 0; en = 1;
        if (number !== 4'd11) begin errors = errors + 1; $display("FAIL: number = %0d, expected 11", number); end

        sw_bits = 4'b1010; press;               // 10: wrong
        if (strikes_seen !== 1 || solved) begin errors = errors + 1; $display("FAIL: wrong entry"); end

        sw_bits = 4'b1011; press;               // 11: right
        if (!solved || strikes_seen !== 1) begin errors = errors + 1; $display("FAIL: right entry"); end

        seed4 = 4'd0; #1;                       // seed 0 must not show 0
        if (number === 4'd0) begin errors = errors + 1; $display("FAIL: number is 0"); end

        if (errors == 0) $display("PASS: tb_mod_binary");
        $finish;
    end
endmodule
