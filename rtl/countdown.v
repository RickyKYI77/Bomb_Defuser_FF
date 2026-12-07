// countdown.v - 3:00 countdown timer in BCD (one digit per 4-bit value).
module countdown (
    input  wire       clk,
    input  wire       rst,
    input  wire       load,       // 1 while state == IDLE: hold the timer at 3:00
    input  wire       run,        // 1 while the bomb is armed
    input  wire       sec_tick,   // 1 Hz enable
    output reg  [3:0] min,        // minutes 0..3
    output reg  [3:0] sec_t,      // tens of seconds 0..5
    output reg  [3:0] sec_o,      // ones of seconds 0..9
    output wire       time_up     // 1 at 0:00
);
    assign time_up = (min == 4'd0) && (sec_t == 4'd0) && (sec_o == 4'd0);

    always @(posedge clk) begin
        if (rst || load) begin
            min   <= 4'd3;
            sec_t <= 4'd0;
            sec_o <= 4'd0;
        end else if (run && sec_tick && !time_up) begin
            if (sec_o != 4'd0) begin
                sec_o <= sec_o - 4'd1;
            end else begin
                sec_o <= 4'd9;
                if (sec_t != 4'd0) begin
                    sec_t <= sec_t - 4'd1;
                end else begin
                    sec_t <= 4'd5;
                    min   <= min - 4'd1;
                end
            end
        end
    end
endmodule
