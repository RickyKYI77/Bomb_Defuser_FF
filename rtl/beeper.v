// beeper.v - simple sound effects for the mono audio jack (headphones or a small speaker).
// tick: 1 kHz for 30 ms every second; strike: 400 Hz for 350 ms;
// boom: random noise for 1 s; win: 1.5 kHz for 400 ms.
// tone_on is turned into the open-drain AUD_PWM pin in bomb_top.
module beeper (
    input  wire clk,
    input  wire rst,
    input  wire ms_tick,
    input  wire tick_ev,      // one-cycle events
    input  wire strike_ev,
    input  wire boom_ev,
    input  wire win_ev,
    input  wire noise,        // a random bit (LFSR) for the explosion sound
    output wire tone_on
);
    reg [9:0]  ms_left;       // how long the current sound still plays
    reg [1:0]  kind;          // 0 tick, 1 strike, 2 boom, 3 win
    reg [16:0] cnt;
    reg [16:0] half;          // half period in clocks
    reg        sq;

    always @* begin
        case (kind)
            2'd0:    half = 17'd50000;    // 1 kHz
            2'd1:    half = 17'd125000;   // 400 Hz
            2'd2:    half = 17'd20000;    // noise changes at 2.5 kHz
            default: half = 17'd33333;    // 1.5 kHz
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            ms_left <= 10'd0;
            kind    <= 2'd0;
            cnt     <= 17'd0;
            sq      <= 1'b0;
        end else begin
            if (boom_ev) begin
                kind <= 2'd2;  ms_left <= 10'd1000;
            end else if (strike_ev) begin
                kind <= 2'd1;  ms_left <= 10'd350;
            end else if (win_ev) begin
                kind <= 2'd3;  ms_left <= 10'd400;
            end else if (tick_ev && ms_left == 10'd0) begin
                kind <= 2'd0;  ms_left <= 10'd30;
            end else if (ms_tick && ms_left != 10'd0) begin
                ms_left <= ms_left - 10'd1;
            end

            if (cnt >= half) begin
                cnt <= 17'd0;
                sq  <= (kind == 2'd2) ? noise : ~sq;
            end else begin
                cnt <= cnt + 17'd1;
            end
        end
    end

    assign tone_on = (ms_left != 10'd0) && sq;
endmodule
