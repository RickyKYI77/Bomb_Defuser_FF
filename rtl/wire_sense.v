// wire_sense.v - reads the 10 real jumper wires.
// Each wire runs from a Pmod pin to GND. The pin has an internal pull-up (set in the XDC), so:
//     wire plugged in  -> pin pulled to GND -> raw = 0
//     wire pulled out  -> pull-up wins      -> raw = 1
// Every wire gets a 2-flip-flop synchroniser and a millisecond debounce, because a jumper
// wire leaving a socket makes contact "bounce" for a few milliseconds.
module wire_sense #(
    parameter integer N         = 10,
    parameter integer STABLE_MS = 8      // a wire must hold its new state this long
)(
    input  wire         clk,
    input  wire         rst,
    input  wire         ms_tick,         // 1 kHz enable from tick_gen
    input  wire [N-1:0] raw,             // raw pins, 1 = wire pulled out
    output reg  [N-1:0] level            // clean level, 1 = wire pulled out
);
    reg [N-1:0]   s0, s1;                // synchroniser
    reg [4*N-1:0] cnt;                   // one 4-bit stable-time counter per wire
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            s0    <= {N{1'b0}};
            s1    <= {N{1'b0}};
            level <= {N{1'b0}};
            cnt   <= {(4*N){1'b0}};
        end else begin
            s0 <= raw;
            s1 <= s0;
            for (i = 0; i < N; i = i + 1) begin
                if (s1[i] == level[i]) begin
                    cnt[4*i +: 4] <= 4'd0;                    // no change: restart the timer
                end else if (ms_tick) begin
                    if (cnt[4*i +: 4] == STABLE_MS - 1) begin
                        level[i]      <= s1[i];               // stable long enough: accept
                        cnt[4*i +: 4] <= 4'd0;
                    end else begin
                        cnt[4*i +: 4] <= cnt[4*i +: 4] + 4'd1;
                    end
                end
            end
        end
    end
endmodule
