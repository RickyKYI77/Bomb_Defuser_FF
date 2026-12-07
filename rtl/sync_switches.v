// sync_switches.v - 2-flip-flop synchroniser for the 16 slide switches,
// plus a one-cycle "rise" pulse when a switch goes from down to up.
module sync_switches (
    input  wire        clk,
    input  wire        rst,
    input  wire [15:0] sw_in,     // raw switch pins
    output reg  [15:0] sw,        // synchronised levels
    output reg  [15:0] rise       // one-cycle pulse per switch going up
);
    reg [15:0] s0;

    always @(posedge clk) begin
        if (rst) begin
            s0   <= 16'd0;
            sw   <= 16'd0;
            rise <= 16'd0;
        end else begin
            s0   <= sw_in;
            sw   <= s0;
            rise <= s0 & ~sw;     // new level is 1, old level was 0
        end
    end
endmodule
