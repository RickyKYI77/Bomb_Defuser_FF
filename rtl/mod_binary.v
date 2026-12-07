// mod_binary.v - Module 2: the screen shows a decimal number 1..15.
// The player sets it in binary on SW11..SW8 (SW11 = 8, SW8 = 1) and presses BTNC.
module mod_binary (
    input  wire       clk,
    input  wire       rst,       // global reset OR state == IDLE
    input  wire       en,        // 1 while state == BINARY
    input  wire [3:0] seed4,     // seed[3:0]
    input  wire [3:0] sw_bits,   // SW[11:8], synchronised
    input  wire       btnc_p,    // one-cycle BTNC pulse
    output wire [3:0] number,    // shown on screen, 1..15
    output reg        solved,
    output reg        strike_p   // one-cycle strike pulse
);
    assign number = (seed4 == 4'd0) ? 4'd7 : seed4;   // never 0

    always @(posedge clk) begin
        if (rst) begin
            solved   <= 1'b0;
            strike_p <= 1'b0;
        end else begin
            strike_p <= 1'b0;
            if (en && btnc_p && !solved) begin
                if (sw_bits == number) solved   <= 1'b1;
                else                   strike_p <= 1'b1;
            end
        end
    end
endmodule
