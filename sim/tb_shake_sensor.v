`timescale 1ns / 1ps
// tb_shake_sensor.v - checks: ignored before the arm delay, one strike per shake,
// lockout after a strike, quiet time after a button press, nothing when disabled.
// The ms tick is made fast (every 100 clocks) to keep the simulation short.
module tb_shake_sensor;
    reg  clk = 0, rst = 1, en = 0, quiet_p = 0, raw = 0;
    reg  [6:0] div = 0;
    wire ms_tick = (div == 7'd99);
    wire level, shake_p;
    integer strikes = 0, errors = 0;

    shake_sensor #(.ACTIVE_HIGH(1), .EDGES_NEEDED(1), .LOCKOUT_MS(50), .ARM_DELAY_MS(20), .QUIET_MS(10))
        dut (.clk(clk), .rst(rst), .ms_tick(ms_tick), .en(en), .quiet_p(quiet_p),
             .raw(raw), .level(level), .shake_p(shake_p));

    always #5 clk = ~clk;
    always @(posedge clk) begin
        div <= ms_tick ? 7'd0 : div + 7'd1;
        if (shake_p) strikes = strikes + 1;
    end

    task wait_ms(input integer n); integer i; begin
        for (i = 0; i < n; i = i + 1) begin
            @(posedge clk); while (!ms_tick) @(posedge clk);
        end
    end endtask

    task jolt; begin
        @(negedge clk) raw = 1; wait_ms(1);
        @(negedge clk) raw = 0; wait_ms(1);
    end endtask

    task check(input integer expect_n, input [255:0] what); begin
        if (strikes !== expect_n) begin errors = errors + 1; $display("FAIL: %0s (strikes = %0d, expected %0d)", what, strikes, expect_n); end
    end endtask

    initial begin
        repeat (3) @(negedge clk);
        rst = 0;
        jolt;                       check(0, "disabled sensor");
        en = 1;
        jolt;                       check(0, "inside arm delay");
        wait_ms(25);
        jolt;                       check(1, "first shake");
        jolt; jolt; jolt;           check(1, "lockout");
        wait_ms(55);
        @(negedge clk) quiet_p = 1; @(negedge clk) quiet_p = 0;
        jolt;                       check(1, "quiet after button");
        wait_ms(15);
        jolt;                       check(2, "second shake");
        if (errors == 0) $display("PASS: tb_shake_sensor");
        $finish;
    end
endmodule
