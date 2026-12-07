`timescale 1ns / 1ps
// tb_wire_sense.v - a bouncing wire is accepted only after it stays stable for 8 ms.
module tb_wire_sense;
    reg  clk = 0, rst = 1;
    reg  [6:0] div = 0;
    wire ms_tick = (div == 7'd99);
    reg  [9:0] raw = 10'd0;
    wire [9:0] level;
    integer errors = 0;

    wire_sense dut (.clk(clk), .rst(rst), .ms_tick(ms_tick), .raw(raw), .level(level));

    always #5 clk = ~clk;
    always @(posedge clk) div <= ms_tick ? 7'd0 : div + 7'd1;

    task wait_ms(input integer n); integer i; begin
        for (i = 0; i < n; i = i + 1) begin
            @(posedge clk); while (!ms_tick) @(posedge clk);
        end
    end endtask

    initial begin
        repeat (3) @(negedge clk); rst = 0;
        wait_ms(3);
        // bounce on wire 3: 4 quick flips, then it stays out
        repeat (4) begin raw[3] = ~raw[3]; wait_ms(2); end
        raw[3] = 1'b1;
        wait_ms(4);
        if (level[3] !== 1'b0) begin errors = errors + 1; $display("FAIL: accepted too early"); end
        wait_ms(8);
        if (level !== 10'b0000001000) begin errors = errors + 1; $display("FAIL: level = %b", level); end
        raw[3] = 1'b0; wait_ms(12);
        if (level !== 10'd0) begin errors = errors + 1; $display("FAIL: plug-in not seen"); end
        if (errors == 0) $display("PASS: tb_wire_sense");
        $finish;
    end
endmodule
