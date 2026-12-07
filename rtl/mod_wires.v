// mod_wires.v - Module 1 (FUTURE VERSION): pull the two real wires named by the number.
// The screen shows a two-digit decimal number, for example "2 7".
// Each digit is a resistor colour code (0 black, 1 brown, 2 red, 3 orange, 4 yellow,
// 5 green, 6 blue, 7 violet, 8 grey, 9 white). The player pulls out BOTH real jumper wires
// of those colours. Wire k on the board is the wire whose colour code is k.
//   pulling a wire from the number  -> counts as a hit
//   pulling any other wire          -> one strike
//   both hits                       -> solved
// The two digits are always different, so there are always two wires to pull.
module mod_wires (
    input  wire        clk,
    input  wire        rst,        // global reset OR state == IDLE
    input  wire        en,         // 1 while state == WIRES
    input  wire [3:0]  a_sel,      // seed[23:20] : picks the first digit
    input  wire [3:0]  step_sel,   // seed[19:16] : picks the gap to the second digit
    input  wire [9:0]  pulled_in,  // debounced wire levels from wire_sense, 1 = pulled out
    output reg  [3:0]  d1,         // first digit shown on screen
    output reg  [3:0]  d2,         // second digit shown on screen
    output reg  [9:0]  pulled,     // 1 = this wire has been pulled during the level
    output reg  [1:0]  hits,       // how many correct wires pulled so far (0..2)
    output reg         solved,
    output reg         strike_p    // one-cycle strike pulse
);
    // digit 1 = a_sel reduced to 0..9
    wire [3:0] d1_c   = (a_sel >= 4'd10) ? (a_sel - 4'd10) : a_sel;
    // gap = 1..9 (never 0, so digit 2 can never equal digit 1)
    wire [3:0] gap_c  = ((step_sel >= 4'd9) ? (step_sel - 4'd9) : step_sel) + 4'd1;
    wire [4:0] sum_c  = {1'b0, d1_c} + {1'b0, gap_c};
    wire [3:0] d2_c   = (sum_c >= 5'd10) ? (sum_c[3:0] - 4'd10) : sum_c[3:0];

    reg [9:0] prev;
    wire [9:0] rise = pulled_in & ~prev;       // wire just came out
    reg       hit1, hit2;

    integer i;
    always @(posedge clk) begin
        d1 <= d1_c;                            // registered copies for the renderer
        d2 <= d2_c;

        if (rst) begin
            pulled   <= 10'd0;
            hit1     <= 1'b0;
            hit2     <= 1'b0;
            hits     <= 2'd0;
            solved   <= 1'b0;
            strike_p <= 1'b0;
            prev     <= pulled_in;             // follow the wires, so no false edge at start
        end else begin
            prev     <= pulled_in;
            strike_p <= 1'b0;
            if (en && !solved) begin
                for (i = 0; i < 10; i = i + 1) begin
                    if (rise[i] && !pulled[i]) begin
                        pulled[i] <= 1'b1;     // a pulled wire stays marked as pulled
                        if      (i == d1_c) begin hit1 <= 1'b1; hits <= hits + 2'd1; end
                        else if (i == d2_c) begin hit2 <= 1'b1; hits <= hits + 2'd1; end
                        else                strike_p <= 1'b1;
                    end
                end
                if (hit1 && hit2) solved <= 1'b1;
            end
        end
    end
endmodule
