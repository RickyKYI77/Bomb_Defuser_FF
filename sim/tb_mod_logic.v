`timescale 1ns / 1ps
// tb_mod_logic.v - checks all 16 puzzles x 8 input settings against a reference model,
// and that every puzzle has at least one correct setting.
module tb_mod_logic;
    reg        clk = 0, rst = 1, en = 1, btnc_p = 0;
    reg  [3:0] puz_sel = 0;
    reg        a = 0, b = 0, c = 0;
    wire [2:0] g1, g2;
    wire       target, out, solved, strike_p;
    integer    p, k, n_ok, errors = 0;

    mod_logic dut (.clk(clk), .rst(rst), .en(en), .puz_sel(puz_sel), .a(a), .b(b), .c(c),
                   .btnc_p(btnc_p), .g1(g1), .g2(g2), .target(target), .out(out),
                   .solved(solved), .strike_p(strike_p));

    always #5 clk = ~clk;

    function ref_gate;
        input [2:0] g; input p0, q0;
        begin
            case (g)
                3'd0: ref_gate = p0 & q0;
                3'd1: ref_gate = p0 | q0;
                3'd2: ref_gate = p0 ^ q0;
                3'd3: ref_gate = !(p0 & q0);
                default: ref_gate = !(p0 | q0);
            endcase
        end
    endfunction

    initial begin
        for (p = 0; p < 16; p = p + 1) begin
            puz_sel = p;
            n_ok = 0;
            for (k = 0; k < 8; k = k + 1) begin
                {a, b, c} = k;
                #1;
                if (out !== ref_gate(g2, ref_gate(g1, a, b), c)) begin
                    errors = errors + 1;
                    $display("FAIL: puzzle %0d inputs %b%b%b", p, a, b, c);
                end
                if (out === target) n_ok = n_ok + 1;
            end
            if (n_ok < 1 || n_ok > 4) begin
                errors = errors + 1;
                $display("FAIL: puzzle %0d has %0d solutions", p, n_ok);
            end
        end
        if (errors == 0) $display("PASS: tb_mod_logic");
        $finish;
    end
endmodule
