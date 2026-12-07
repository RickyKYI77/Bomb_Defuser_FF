`timescale 1ns / 1ps
// tb_mod_colours.v - plays all 16 colour orders: a banned press must give a strike,
// pressing every never-blinked colour must pass each stage, and stage 3 must solve.
module tb_mod_colours;
    reg        clk = 0, rst = 1, en = 1;
    reg  [3:0] ord_sel = 0, btn_p = 0;
    wire [7:0] order;
    wire [1:0] stage, lit;
    wire [3:0] pressed, banned;
    wire       solved, strike_p;
    integer    s, k, o, strikes_seen, errors = 0;

    mod_colours dut (.clk(clk), .rst(rst), .en(en), .ord_sel(ord_sel), .btn_p(btn_p),
                     .order(order), .stage(stage), .pressed(pressed), .lit(lit),
                     .banned(banned), .solved(solved), .strike_p(strike_p));

    always #5 clk = ~clk;
    always @(posedge clk) if (strike_p) strikes_seen = strikes_seen + 1;

    task push; input [1:0] col; begin
        @(negedge clk) btn_p = (4'b0001 << col);
        @(negedge clk) btn_p = 4'b0000;
        @(negedge clk);
    end endtask

    initial begin
        for (o = 0; o < 16; o = o + 1) begin
            ord_sel = o;  rst = 1;  strikes_seen = 0;
            repeat (2) @(negedge clk);
            rst = 0;

            push(lit);                                   // pressing the blinking colour = strike
            if (strikes_seen !== 1) begin errors = errors + 1; $display("FAIL: order %0d no strike", o); end

            for (s = 0; s < 3; s = s + 1) begin
                if (stage !== s) begin errors = errors + 1; $display("FAIL: order %0d stage %0d", o, stage); end
                for (k = 0; k < 4; k = k + 1)
                    if (!banned[k] && !solved) push(k);
            end
            if (!solved || strikes_seen !== 1) begin errors = errors + 1; $display("FAIL: order %0d not solved", o); end
        end
        if (errors == 0) $display("PASS: tb_mod_colours");
        $finish;
    end
endmodule
