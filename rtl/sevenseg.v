// sevenseg.v - drives the 8-digit 7-segment display (digits and segments are active low).
// Armed:   S <strikes>  _ _  M M.S S      (example: "S1  02.59")
// IDLE:    - - - -      0 3.0 0
// DEFUSED: d o n E      time left
// BOOM:    all 8s flashing
module sevenseg (
    input  wire       clk,
    input  wire       rst,
    input  wire [2:0] state,
    input  wire [1:0] strikes,
    input  wire [3:0] t_min,
    input  wire [3:0] t_sec_t,
    input  wire [3:0] t_sec_o,
    input  wire       blink,
    output reg  [7:0] an,       // AN7..AN0, active low
    output reg  [6:0] seg,      // {CG, CF, CE, CD, CC, CB, CA}, active low
    output reg        dp        // decimal point, active low
);
    localparam IDLE = 3'd0, DEFUSED = 3'd5, BOOM = 3'd6;

    // symbol codes
    localparam S_BLANK = 5'd10, S_DASH = 5'd11, S_S = 5'd12, S_D = 5'd13,
               S_O = 5'd14, S_N = 5'd15, S_E = 5'd16, S_8 = 5'd8;

    reg [19:0] cnt;                  // refresh counter: each digit about 1.3 ms
    wire [2:0] d = cnt[19:17];       // digit being shown, 0 = rightmost

    reg [4:0] sym;
    reg       dot;

    always @* begin
        sym = S_BLANK;
        dot = 1'b0;
        if (state == BOOM) begin
            sym = blink ? S_8 : S_BLANK;
            dot = blink;
        end else begin
            case (d)
                3'd0: sym = {1'b0, t_sec_o};
                3'd1: sym = {1'b0, t_sec_t};
                3'd2: begin sym = {1'b0, t_min}; dot = 1'b1; end
                3'd3: sym = 5'd0;
                3'd4: sym = (state == IDLE) ? S_DASH : (state == DEFUSED) ? S_E : S_BLANK;
                3'd5: sym = (state == IDLE) ? S_DASH : (state == DEFUSED) ? S_N : S_BLANK;
                3'd6: sym = (state == IDLE) ? S_DASH : (state == DEFUSED) ? S_O : {3'b000, strikes};
                3'd7: sym = (state == IDLE) ? S_DASH : (state == DEFUSED) ? S_D : S_S;
            endcase
        end
    end

    // segment pattern, active high, bit order {g, f, e, d, c, b, a}
    reg [6:0] pat;
    always @* begin
        case (sym)
            5'd0:    pat = 7'h3F;
            5'd1:    pat = 7'h06;
            5'd2:    pat = 7'h5B;
            5'd3:    pat = 7'h4F;
            5'd4:    pat = 7'h66;
            5'd5:    pat = 7'h6D;
            5'd6:    pat = 7'h7D;
            5'd7:    pat = 7'h07;
            5'd8:    pat = 7'h7F;
            5'd9:    pat = 7'h6F;
            S_DASH:  pat = 7'h40;
            S_S:     pat = 7'h6D;
            S_D:     pat = 7'h5E;
            S_O:     pat = 7'h5C;
            S_N:     pat = 7'h54;
            S_E:     pat = 7'h79;
            default: pat = 7'h00;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            cnt <= 20'd0;
            an  <= 8'hFF;
            seg <= 7'h7F;
            dp  <= 1'b1;
        end else begin
            cnt <= cnt + 20'd1;
            an  <= ~(8'b0000_0001 << d);
            seg <= ~pat;
            dp  <= ~dot;
        end
    end
endmodule
