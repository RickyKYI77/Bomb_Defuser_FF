// lfsr24.v - free-running 24-bit linear feedback shift register (taps 24, 23, 22, 17).
// It changes every clock, so the value latched when the player presses BTNC is random.
// It never reaches 0 because it starts from a non-zero value.
module lfsr24 (
    input  wire        clk,
    input  wire        rst,
    output reg  [23:0] q
);
    wire fb = q[23] ^ q[22] ^ q[21] ^ q[16];

    always @(posedge clk) begin
        if (rst || q == 24'd0) q <= 24'hACE123;   // never allow the all-zero lock-up state
        else                   q <= {q[22:0], fb};
    end
endmodule
