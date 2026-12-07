`timescale 1ns / 1ps
// tb_bomb_ctrl.v - whole-round tests of the game FSM:
//   1) arm, solve all four modules -> DEFUSED
//   2) arm, 3 strikes -> BOOM (by strikes)
//   3) arm, time runs out -> BOOM (by time)
module tb_bomb_ctrl;
    reg         clk = 0, rst = 1;
    reg         btnc_p = 0, switches_down = 1;
    reg         ws = 0, bs = 0, ls = 0, cs = 0, strike_p = 0, time_up = 0;
    reg  [23:0] lfsr = 24'h123456;
    wire [2:0]  state;
    wire [1:0]  strikes;
    wire [23:0] seed;
    wire        boom_by_strikes;
    integer     errors = 0;

    localparam IDLE = 3'd0, WIRES = 3'd1, BINARY = 3'd2, LOGIC = 3'd3,
               COLOURS = 3'd4, DEFUSED = 3'd5, BOOM = 3'd6;

    bomb_ctrl dut (.clk(clk), .rst(rst), .btnc_p(btnc_p), .switches_down(switches_down),
                   .wires_solved(ws), .binary_solved(bs), .logic_solved(ls), .colours_solved(cs),
                   .strike_p(strike_p), .time_up(time_up), .lfsr(lfsr),
                   .state(state), .strikes(strikes), .seed(seed), .boom_by_strikes(boom_by_strikes));

    always #5 clk = ~clk;

    task pulse_btnc;   begin @(negedge clk) btnc_p = 1;   @(negedge clk) btnc_p = 0;   end endtask
    task pulse_strike; begin @(negedge clk) strike_p = 1; @(negedge clk) strike_p = 0; end endtask
    task check_state; input [2:0] s; input [8*8-1:0] name; begin
        @(negedge clk);
        if (state !== s) begin errors = errors + 1; $display("FAIL: state %0d, expected %s", state, name); end
    end endtask
    task back_to_idle; begin
        ws = 0; bs = 0; ls = 0; cs = 0; time_up = 0;
        pulse_btnc; check_state(IDLE, "IDLE");
    end endtask

    initial begin
        repeat (2) @(negedge clk);
        rst = 0;

        // 1) win
        switches_down = 0; pulse_btnc; check_state(IDLE, "IDLE");      // switches up: must not arm
        switches_down = 1; pulse_btnc; check_state(WIRES, "WIRES");
        if (seed !== 24'h123456) begin errors = errors + 1; $display("FAIL: seed not latched"); end
        ws = 1; check_state(BINARY, "BINARY");
        bs = 1; check_state(LOGIC, "LOGIC");
        ls = 1; check_state(COLOURS, "COLOURS");
        cs = 1; check_state(DEFUSED, "DEFUSED");
        back_to_idle;

        // 2) three strikes
        pulse_btnc; check_state(WIRES, "WIRES");
        pulse_strike; pulse_strike;
        if (strikes !== 2'd2) begin errors = errors + 1; $display("FAIL: strikes %0d", strikes); end
        pulse_strike; check_state(BOOM, "BOOM");
        if (!boom_by_strikes) begin errors = errors + 1; $display("FAIL: reason should be strikes"); end
        back_to_idle;

        // 3) time up
        pulse_btnc; check_state(WIRES, "WIRES");
        if (strikes !== 2'd0) begin errors = errors + 1; $display("FAIL: strikes not cleared"); end
        time_up = 1; check_state(BOOM, "BOOM");
        if (boom_by_strikes) begin errors = errors + 1; $display("FAIL: reason should be time"); end

        if (errors == 0) $display("PASS: tb_bomb_ctrl");
        $finish;
    end
endmodule
