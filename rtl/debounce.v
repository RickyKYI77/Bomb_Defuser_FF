// debounce.v - cleans one push button and gives a one-cycle pulse per press.
// The button must stay in its new position for STABLE_MS milliseconds before it is accepted.
module debounce #(
    parameter integer STABLE_MS = 10
)(
    input  wire clk,
    input  wire rst,
    input  wire ms_tick,     // 1 kHz enable from tick_gen
    input  wire btn_in,      // raw button pin
    output reg  pressed      // one-cycle pulse when the button is pressed
);
    reg       s0, s1;        // 2-flip-flop synchroniser
    reg       state;         // debounced button level
    reg [4:0] cnt;           // stable-time counter (ms)

    always @(posedge clk) begin
        if (rst) begin
            s0      <= 1'b0;
            s1      <= 1'b0;
            state   <= 1'b0;
            cnt     <= 5'd0;
            pressed <= 1'b0;
        end else begin
            s0      <= btn_in;
            s1      <= s0;
            pressed <= 1'b0;

            if (s1 == state) begin
                cnt <= 5'd0;                     // no change: restart the timer
            end else if (ms_tick) begin
                if (cnt == STABLE_MS - 1) begin
                    state <= s1;                 // stable long enough: accept it
                    cnt   <= 5'd0;
                    if (s1) pressed <= 1'b1;     // pulse on press only
                end else begin
                    cnt <= cnt + 5'd1;
                end
            end
        end
    end
endmodule
