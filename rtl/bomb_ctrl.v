// bomb_ctrl.v - the top game FSM.
// IDLE -> WIRES -> BINARY -> LOGIC -> COLOURS -> DEFUSED, and BOOM on 3 strikes or 0:00.
module bomb_ctrl (
    input  wire        clk,
    input  wire        rst,
    input  wire        btnc_p,           // one-cycle BTNC pulse
    input  wire        switches_down,    // SW14..SW0 all down (SW15 = sound, ignored)
    input  wire        wires_solved,
    input  wire        binary_solved,
    input  wire        logic_solved,
    input  wire        colours_solved,
    input  wire        strike_p,         // OR of all module strike pulses
    input  wire        time_up,
    input  wire [23:0] lfsr,
    output reg  [2:0]  state,
    output reg  [1:0]  strikes,
    output reg  [23:0] seed,             // random value latched when the bomb is armed
    output reg         boom_by_strikes   // 1 = exploded by strikes, 0 = by time
);
    localparam IDLE    = 3'd0,
               WIRES   = 3'd1,
               BINARY  = 3'd2,
               LOGIC   = 3'd3,
               COLOURS = 3'd4,
               DEFUSED = 3'd5,
               BOOM    = 3'd6;

    always @(posedge clk) begin
        if (rst) begin
            state           <= IDLE;
            strikes         <= 2'd0;
            seed            <= 24'd0;
            boom_by_strikes <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    if (btnc_p && switches_down) begin
                        seed            <= lfsr;      // new random bomb
                        strikes         <= 2'd0;
                        boom_by_strikes <= 1'b0;
                        state           <= WIRES;
                    end
                end

                DEFUSED, BOOM: begin
                    if (btnc_p) state <= IDLE;
                end

                WIRES, BINARY, LOGIC, COLOURS: begin   // armed states
                    if (strike_p) begin
                        if (strikes == 2'd2) begin
                            strikes         <= 2'd3;
                            boom_by_strikes <= 1'b1;
                            state           <= BOOM;
                        end else begin
                            strikes <= strikes + 2'd1;
                        end
                    end else if (time_up) begin
                        state <= BOOM;
                    end else begin
                        case (state)
                            WIRES:   if (wires_solved)   state <= BINARY;
                            BINARY:  if (binary_solved)  state <= LOGIC;
                            LOGIC:   if (logic_solved)   state <= COLOURS;
                            default: if (colours_solved) state <= DEFUSED;
                        endcase
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
