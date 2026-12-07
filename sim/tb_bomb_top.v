`timescale 1ns / 1ps
// tb_bomb_top.v - whole-game check of the future implementation (real wires + shake sensor).
// The millisecond tick is made 1000x faster so the test runs quickly.
module tb_bomb_top;
    reg         clk = 0, resetn = 0;
    reg         btnc = 0;
    reg  [15:0] sw = 16'd0;
    reg  [9:0]  wire_pin = 10'd0;      // 1 = pulled out
    reg         shake = 0;
    wire [15:0] led;
    wire [3:0]  vr, vg, vb;
    wire        hs, vs, cA, cB, cC, cD, cE, cF, cG, dpx, pwm, sd;
    wire [7:0]  an;
    integer     errors = 0;

    bomb_top dut (
        .CLK100MHZ(clk), .CPU_RESETN(resetn), .BTNC(btnc), .BTNU(1'b0), .BTNL(1'b0),
        .BTNR(1'b0), .BTND(1'b0), .SW(sw), .WIRE(wire_pin), .SHAKE(shake), .LED(led),
        .CA(cA), .CB(cB), .CC(cC), .CD(cD), .CE(cE), .CF(cF), .CG(cG), .DP(dpx), .AN(an),
        .VGA_R(vr), .VGA_G(vg), .VGA_B(vb), .VGA_HS(hs), .VGA_VS(vs), .AUD_PWM(pwm), .AUD_SD(sd)
    );
    defparam dut.u_tick.MS_DIV = 100;          // 1 "ms" = 100 clocks

    always #5 clk = ~clk;

    task wait_ms(input integer n); begin repeat (n * 100) @(posedge clk); end endtask
    task press_btnc; begin btnc = 1; wait_ms(15); btnc = 0; wait_ms(15); end endtask
    task jolt; begin shake = 1; wait_ms(2); shake = 0; wait_ms(2); end endtask
    task check(input cond, input [255:0] what); begin
        if (!cond) begin errors = errors + 1; $display("FAIL: %0s", what); end
    end endtask

    reg [3:0] a, b, wrong;
    integer n;

    initial begin
        wait_ms(5); resetn = 1; wait_ms(5);
        check(dut.state == 3'd0, "starts in IDLE");

        // 1. a wire unplugged -> cannot arm
        wire_pin[4] = 1; wait_ms(15);
        press_btnc;
        check(dut.state == 3'd0, "must not arm with a wire out");
        wire_pin[4] = 0; wait_ms(15);

        // 2. arm
        press_btnc;
        check(dut.state == 3'd1, "armed into WIRES");
        wait_ms(3);
        a = dut.w_d1; b = dut.w_d2;
        $display("number on screen: %0d %0d", a, b);
        check(a != b && a <= 9 && b <= 9, "two different digits");

        // 3. a wrong wire = 1 strike
        wrong = 4'd0; while (wrong == a || wrong == b) wrong = wrong + 1;
        wire_pin[wrong] = 1; wait_ms(15);
        check(dut.strikes == 2'd1 && dut.state == 3'd1, "wrong wire gives one strike");

        // 4. both right wires -> BINARY
        wire_pin[a] = 1; wait_ms(15);
        check(dut.state == 3'd1, "still WIRES after first right wire");
        wire_pin[b] = 1; wait_ms(15);
        check(dut.state == 3'd2, "moved to BINARY");

        // 5. shake sensor: ignored during the start delay, then one strike per shake
        jolt;
        check(dut.strikes == 2'd1, "shake ignored during arm delay");
        wait_ms(700);
        jolt;
        check(dut.strikes == 2'd2, "shake gives a strike in level 2");
        jolt; jolt;
        check(dut.strikes == 2'd2, "lockout: one shake = one strike");
        wait_ms(1600);
        jolt;
        check(dut.state == 3'd6 && dut.boom_by_strikes, "third strike = BOOM");

        if (errors == 0) $display("PASS: tb_bomb_top");
        $finish;
    end
endmodule
