// UI alignment revision: compact wire hint, non-overlapping shake notice, inset HUD.
// renderer.v - decides the 12-bit colour of every VGA pixel from the game state.
// There is no frame buffer: for each (x, y) the colour is worked out on the fly.
//
// Pipeline (all registers run on the 100 MHz clock, so each stage has a full 10 ns):
//   pre-stage : registered octagonal distance for title / explosion
//   stage A : which text character / gate picture / shape covers this pixel
//   stage B : font and gate ROM look-up, final colour
//   output  : latched on pix_en together with hsync/vsync, so colour and sync stay aligned
// x and y stay the same for 4 clocks, so the three stages settle before the next pix_en.
module renderer (
    input  wire        clk,
    input  wire        pix_en,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    input  wire        video_on,
    input  wire        hsync_in,
    input  wire        vsync_in,
    // game state
    input  wire [2:0]  state,
    input  wire [1:0]  strikes,
    input  wire [15:0] serial,          // seed[15:0], shown as 4 hex digits
    input  wire [3:0]  t_min,
    input  wire [3:0]  t_sec_t,
    input  wire [3:0]  t_sec_o,
    input  wire        blink,
    input  wire        flash,           // red border after a strike
    input  wire [10:0] fx_ms,           // ms since the state last changed (explosion)
    input  wire        boom_by_strikes,
    input  wire [15:0] sw,              // synchronised switches
    // module 1: wires (real jumper wires)
    input  wire [3:0]  w_d1,            // first digit to pull
    input  wire [3:0]  w_d2,            // second digit to pull
    input  wire [9:0]  w_pulled,        // 1 = that wire has been pulled
    input  wire [1:0]  w_hits,          // correct wires pulled so far
    input  wire        wires_plugged,   // all 10 wires plugged in (title screen check)
    // shake sensor
    input  wire        shake_flash,     // "SHAKE STRIKE!" message
    input  wire        shake_armed,     // shake sensor is live (levels 2-4)
    // module 2: binary
    input  wire [3:0]  b_number,
    // module 3: logic
    input  wire [2:0]  l_g1,
    input  wire [2:0]  l_g2,
    input  wire        l_target,
    // module 4: colours
    input  wire [1:0]  c_lit,
    input  wire [1:0]  c_stage,
    input  wire [3:0]  c_pressed,
    input  wire        c_solved,
    // VGA pins
    output reg  [3:0]  vga_r,
    output reg  [3:0]  vga_g,
    output reg  [3:0]  vga_b,
    output reg         vga_hs,
    output reg         vga_vs
);
    // ------------------------------------------------------------------ constants
    localparam IDLE = 3'd0, WIRES = 3'd1, BINARY = 3'd2, LOGIC = 3'd3,
               COLOURS = 3'd4, DEFUSED = 3'd5, BOOM = 3'd6;

    localparam [11:0] C_BLACK  = 12'h000,
                      C_BG     = 12'h112,   // screen background
                      C_BAR    = 12'h113,   // top bar
                      C_BOX    = 12'h223,   // module box fill
                      C_BORDER = 12'h456,   // module box border
                      C_ACTIVE = 12'hFC3,   // active module border / title
                      C_TEXT   = 12'hDDD,
                      C_DIM    = 12'h789,
                      C_RED    = 12'hF33,
                      C_GREEN  = 12'h4F5,
                      C_YELLOW = 12'hFD3,
                      C_BLUE   = 12'h9CF,
                      C_LEDOFF = 12'h411,
                      C_LINE   = 12'hCCC;

    // ------------------------------------------------------------------ helpers
    // inside a rectangle?
    function inr;
        input [10:0] px, py, x0, y0, w, h;
        begin
            inr = (px >= x0) && (px < x0 + w) && (py >= y0) && (py < y0 + h);
        end
    endfunction

    // text position: a string of n characters at (x0, y0), scale 1 << k (k = 0..3).
    // returns {hit, char index[4:0], column in char[2:0], row in char[2:0]}
    function [11:0] tp;
        input [9:0] px, py, x0, y0;
        input [1:0] k;
        input [4:0] n;
        reg   [10:0] dx, dy, ci;
        begin
            dx = {1'b0, px} - {1'b0, x0};
            dy = {1'b0, py} - {1'b0, y0};
            ci = dx >> (3 + k);
            tp[11]   = (px >= x0) && (py >= y0) && (dy < (11'd8 << k)) && (ci < n);
            tp[10:6] = ci[4:0];
            tp[5:3]  = (dx >> k);
            tp[2:0]  = (dy >> k);
        end
    endfunction

    // character i (0 = first) of an n-character string literal
    function [7:0] sch;
        input [8*24-1:0] s;
        input [4:0]      n;
        input [4:0]      i;
        begin
            sch = s[8*(n - 1 - i) +: 8];
        end
    endfunction

    function [7:0] dch;          // decimal digit -> ASCII
        input [3:0] d;
        begin
            dch = 8'd48 + d;
        end
    endfunction

    function [7:0] hch;          // hex digit -> ASCII
        input [3:0] d;
        begin
            hch = (d < 4'd10) ? (8'd48 + d) : (8'd55 + d);
        end
    endfunction

    function [11:0] wcol;        // resistor colour code -> 12-bit colour
        input [3:0] code;
        begin
            case (code)
                4'd0:    wcol = 12'h222;  // black (drawn with a grey outline)
                4'd1:    wcol = 12'h841;  // brown
                4'd2:    wcol = 12'hF22;  // red
                4'd3:    wcol = 12'hF81;  // orange
                4'd4:    wcol = 12'hFD2;  // yellow
                4'd5:    wcol = 12'h2C4;  // green
                4'd6:    wcol = 12'h28F;  // blue
                4'd7:    wcol = 12'hA5F;  // violet
                4'd8:    wcol = 12'h888;  // grey
                default: wcol = 12'hEEE;  // white
            endcase
        end
    endfunction

    function [11:0] scol;        // colours module square: {bright, dim}
        input [1:0] c;
        input       bright;
        begin
            case (c)
                2'd0:    scol = bright ? 12'hF33 : 12'h511;   // red
                2'd1:    scol = bright ? 12'h39F : 12'h124;   // blue
                2'd2:    scol = bright ? 12'h3E5 : 12'h132;   // green
                default: scol = bright ? 12'hFD3 : 12'h541;   // yellow
            endcase
        end
    endfunction

    // ------------------------------------------------------------------ screen / module status
    wire on_title = (state == IDLE);
    wire on_win   = (state == DEFUSED);
    wire on_boom  = (state == BOOM);
    wire on_bomb  = !on_title && !on_win && !on_boom;

    wire act_w = (state == WIRES);
    wire act_b = (state == BINARY);
    wire act_l = (state == LOGIC);
    wire act_c = (state == COLOURS);
    wire done_w = (state >= BINARY)  && (state <= DEFUSED);
    wire done_b = (state >= LOGIC)   && (state <= DEFUSED);
    wire done_l = (state >= COLOURS) && (state <= DEFUSED);
    wire done_c = (state == DEFUSED);
    wire show_w = act_w | done_w;
    wire show_b = act_b | done_b;
    wire show_l = act_l | done_l;
    wire show_c = act_c | done_c;

    wire any_sw_up = (sw[14:0] != 15'd0);

    // ------------------------------------------------------------------ stage A: text layer
    reg        t_hit;
    reg  [7:0] t_ch;
    reg  [2:0] t_px, t_py;
    reg [11:0] t_col;
    reg [11:0] r;
    integer    i;

    always @* begin
        t_hit = 1'b0;  t_ch = 8'd32;  t_px = 3'd0;  t_py = 3'd0;  t_col = C_TEXT;
        r = 12'd0;

        if (on_title) begin
            r = tp(x, y, 10'd128, 10'd100, 2'd2, 5'd12);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("BOMB DEFUSER", 5'd12, r[10:6]); t_col = C_YELLOW; end

            r = tp(x, y, 10'd184, 10'd300, 2'd1, 5'd17);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("SET SW0-SW14 DOWN", 5'd17, r[10:6]); t_col = C_DIM; end

            r = tp(x, y, 10'd184, 10'd340, 2'd1, 5'd17);
            if (!t_hit && r[11] && blink) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("PRESS BTNC TO ARM", 5'd17, r[10:6]); t_col = C_GREEN; end

            r = tp(x, y, 10'd240, 10'd385, 2'd1, 5'd10);
            if (!t_hit && r[11] && any_sw_up) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("SWITCH UP!", 5'd10, r[10:6]); t_col = C_RED; end

            r = tp(x, y, 10'd184, 10'd410, 2'd1, 5'd17);
            if (!t_hit && r[11] && !wires_plugged) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("PLUG ALL 10 WIRES", 5'd17, r[10:6]); t_col = C_RED; end

            r = tp(x, y, 10'd240, 10'd440, 2'd0, 5'd20);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("SW15 = SOUND  CPE222", 5'd20, r[10:6]); t_col = C_DIM; end
        end

        if (on_win) begin
            r = tp(x, y, 10'd128, 10'd160, 2'd2, 5'd12);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("BOMB DEFUSED", 5'd12, r[10:6]); t_col = C_GREEN; end

            r = tp(x, y, 10'd208, 10'd240, 2'd1, 5'd14);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_TEXT;
                case (r[10:6])
                    5'd10:   t_ch = dch(t_min);
                    5'd11:   t_ch = ":";
                    5'd12:   t_ch = dch(t_sec_t);
                    5'd13:   t_ch = dch(t_sec_o);
                    default: t_ch = sch("TIME LEFT ", 5'd10, r[10:6]);
                endcase
            end

            r = tp(x, y, 10'd240, 10'd330, 2'd1, 5'd10);
            if (!t_hit && r[11] && blink) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("PRESS BTNC", 5'd10, r[10:6]); t_col = C_YELLOW; end
        end

        if (on_boom && fx_ms >= 11'd1200) begin
            r = tp(x, y, 10'd192, 10'd150, 2'd3, 5'd4);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("BOOM", 5'd4, r[10:6]); t_col = C_RED; end

            if (boom_by_strikes) begin
                r = tp(x, y, 10'd248, 10'd250, 2'd1, 5'd9);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("3 STRIKES", 5'd9, r[10:6]); t_col = 12'hFAA; end
            end else begin
                r = tp(x, y, 10'd224, 10'd250, 2'd1, 5'd12);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("TIME RAN OUT", 5'd12, r[10:6]); t_col = 12'hFAA; end
            end

            r = tp(x, y, 10'd240, 10'd330, 2'd1, 5'd10);
            if (!t_hit && r[11] && blink) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("PRESS BTNC", 5'd10, r[10:6]); t_col = C_YELLOW; end
        end

        if (on_bomb) begin
            // ---- top bar: serial number, timer, strike X's
            r = tp(x, y, 10'd24, 10'd32, 2'd1, 5'd7);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_BLUE;
                case (r[10:6])
                    5'd3:    t_ch = hch(serial[15:12]);
                    5'd4:    t_ch = hch(serial[11:8]);
                    5'd5:    t_ch = hch(serial[7:4]);
                    5'd6:    t_ch = hch(serial[3:0]);
                    default: t_ch = sch("SN ", 5'd3, r[10:6]);
                endcase
            end

            r = tp(x, y, 10'd256, 10'd24, 2'd2, 5'd4);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_col = (t_min == 4'd0 && t_sec_t < 4'd3 && blink) ? 12'hFFF : C_RED;
                case (r[10:6])
                    5'd0:    t_ch = dch(t_min);
                    5'd1:    t_ch = ":";
                    5'd2:    t_ch = dch(t_sec_t);
                    default: t_ch = dch(t_sec_o);
                endcase
            end

            for (i = 0; i < 3; i = i + 1) begin
                r = tp(x, y, 540 + 32*i, 10'd32, 2'd1, 5'd1);
                if (!t_hit && r[11] && (strikes > i)) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = "X"; t_col = C_RED; end
            end

            // ---- shake sensor messages (top bar)
            r = tp(x, y, 10'd400, 10'd36, 2'd0, 5'd13);
            if (!t_hit && r[11] && shake_flash) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("SHAKE STRIKE!", 5'd13, r[10:6]); t_col = C_RED; end
            r = tp(x, y, 10'd408, 10'd36, 2'd0, 5'd11);
            if (!t_hit && r[11] && shake_armed && !shake_flash) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("NO SHAKING!", 5'd11, r[10:6]); t_col = C_DIM; end

            // ---- module titles
            r = tp(x, y, 10'd25, 10'd66, 2'd1, 5'd5);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("WIRES", 5'd5, r[10:6]); t_col = act_w ? C_ACTIVE : C_DIM; end
            r = tp(x, y, 10'd339, 10'd66, 2'd1, 5'd6);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("BINARY", 5'd6, r[10:6]); t_col = act_b ? C_ACTIVE : C_DIM; end
            r = tp(x, y, 10'd25, 10'd284, 2'd1, 5'd5);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("LOGIC", 5'd5, r[10:6]); t_col = act_l ? C_ACTIVE : C_DIM; end
            r = tp(x, y, 10'd339, 10'd284, 2'd1, 5'd7);
            if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("COLOURS", 5'd7, r[10:6]); t_col = act_c ? C_ACTIVE : C_DIM; end

            // ---- "LOCKED" on modules not reached yet
            r = tp(x, y, 10'd115, 10'd148, 2'd1, 5'd6);
            if (!t_hit && r[11] && !show_w) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("LOCKED", 5'd6, r[10:6]); t_col = 12'h567; end
            r = tp(x, y, 10'd429, 10'd148, 2'd1, 5'd6);
            if (!t_hit && r[11] && !show_b) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("LOCKED", 5'd6, r[10:6]); t_col = 12'h567; end
            r = tp(x, y, 10'd115, 10'd366, 2'd1, 5'd6);
            if (!t_hit && r[11] && !show_l) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("LOCKED", 5'd6, r[10:6]); t_col = 12'h567; end
            r = tp(x, y, 10'd429, 10'd366, 2'd1, 5'd6);
            if (!t_hit && r[11] && !show_c) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                t_ch = sch("LOCKED", 5'd6, r[10:6]); t_col = 12'h567; end

            // ---- wires: the two-digit number, progress
            if (show_w) begin
                r = tp(x, y, 10'd176, 10'd70, 2'd0, 5'd12);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("PULL THESE 2", 5'd12, r[10:6]); t_col = C_DIM; end

                r = tp(x, y, 10'd67, 10'd96, 2'd3, 5'd3);          // big "2 7"
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_GREEN;
                    case (r[10:6])
                        5'd0:    t_ch = dch(w_d1);
                        5'd2:    t_ch = dch(w_d2);
                        default: t_ch = 8'd32;
                    endcase
                end

                r = tp(x, y, 10'd123, 10'd176, 2'd0, 5'd10);       // "PULLED n/2"
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_col = (w_hits == 2'd2) ? C_GREEN : C_TEXT;
                    case (r[10:6])
                        5'd7:    t_ch = dch({2'b00, w_hits});
                        5'd8:    t_ch = "/";
                        5'd9:    t_ch = "2";
                        default: t_ch = sch("PULLED ", 5'd7, r[10:6]);
                    endcase
                end

                r = tp(x, y, 10'd119, 10'd226, 2'd0, 5'd11);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("WIRE STATUS", 5'd11, r[10:6]); t_col = C_DIM; end
            end

            // ---- binary: number, live entry, hints
            if (show_b) begin
                r = tp(x, y, 10'd445, 10'd111, 2'd2, 5'd2);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_GREEN;
                    if (r[10:6] == 5'd0) t_ch = (b_number >= 4'd10) ? "1" : " ";
                    else                 t_ch = dch((b_number >= 4'd10) ? (b_number - 4'd10) : b_number);
                end
                r = tp(x, y, 10'd445, 10'd166, 2'd0, 5'd8);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("SW11-SW8", 5'd8, r[10:6]); t_col = C_DIM; end
                r = tp(x, y, 10'd413, 10'd178, 2'd2, 5'd4);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_YELLOW;
                    t_ch = sw[11 - r[10:6]] ? "1" : "0"; end
                r = tp(x, y, 10'd433, 10'd226, 2'd0, 5'd11);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("BTNC=SUBMIT", 5'd11, r[10:6]); t_col = C_DIM; end
            end

            // ---- logic: target, input values, hidden output
            if (show_l) begin
                r = tp(x, y, 10'd83, 10'd306, 2'd1, 5'd10);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_YELLOW;
                    t_ch = (r[10:6] == 5'd9) ? (l_target ? "1" : "0") : sch("MAKE OUT=", 5'd9, r[10:6]); end
                r = tp(x, y, 10'd30, 10'd346, 2'd0, 5'd3);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = sw[7] ? C_GREEN : C_DIM;
                    t_ch = (r[10:6] == 5'd2) ? (sw[7] ? "1" : "0") : sch("A=", 5'd2, r[10:6]); end
                r = tp(x, y, 10'd30, 10'd366, 2'd0, 5'd3);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = sw[6] ? C_GREEN : C_DIM;
                    t_ch = (r[10:6] == 5'd2) ? (sw[6] ? "1" : "0") : sch("B=", 5'd2, r[10:6]); end
                r = tp(x, y, 10'd30, 10'd406, 2'd0, 5'd3);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = sw[5] ? C_GREEN : C_DIM;
                    t_ch = (r[10:6] == 5'd2) ? (sw[5] ? "1" : "0") : sch("C=", 5'd2, r[10:6]); end
                r = tp(x, y, 10'd288, 10'd392, 2'd1, 5'd1);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = "?"; t_col = C_YELLOW; end
                r = tp(x, y, 10'd91, 10'd448, 2'd0, 5'd18);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0];
                    t_ch = sch("SW7 SW6 SW5 + BTNC", 5'd18, r[10:6]); t_col = C_DIM; end
            end

            // ---- colours: stage number
            if (show_c) begin
                r = tp(x, y, 10'd339, 10'd446, 2'd0, 5'd9);
                if (!t_hit && r[11]) begin t_hit = 1'b1; {t_px, t_py} = r[5:0]; t_col = C_DIM;
                    t_ch = (r[10:6] == 5'd6) ? (c_solved ? "3" : dch({2'b00, c_stage} + 4'd1))
                                             : sch("STAGE 1/3", 5'd9, r[10:6]); end
            end
        end
    end

    // ------------------------------------------------------------------ stage A: gate pictures
    reg        s_hit;
    reg  [2:0] s_gate;
    reg  [5:0] s_row, s_col;
    reg [10:0] sx, sy;

    always @* begin
        s_hit = 1'b0;  s_gate = 3'd0;  s_row = 6'd0;  s_col = 6'd0;
        sx = 11'd0;  sy = 11'd0;
        if (on_bomb && show_l) begin
            if (inr(x, y, 93, 340, 64, 40)) begin
                sx = x - 11'd93;  sy = y - 11'd340;
                s_hit = 1'b1;  s_gate = l_g1;  s_row = sy[5:0];  s_col = sx[5:0];
            end else if (inr(x, y, 197, 380, 64, 40)) begin
                sx = x - 11'd197;  sy = y - 11'd380;
                s_hit = 1'b1;  s_gate = l_g2;  s_row = sy[5:0];  s_col = sx[5:0];
            end
        end
    end

    // ------------------------------------------------------------------ stage A: shapes
    reg  [11:0] g_col;
    reg  [9:0]  dxa, dya;
    wire [10:0] approx_dist_next;
    reg  [10:0] approx_dist;  // registered pre-stage: breaks critical path
    reg  [8:0]  rad;
    integer     bw, yc, j;
    reg  [3:0]  code;

    // Pre-stage: calculate octagonal distance one 100 MHz clock earlier.
    // x/y update only once every four clocks, leaving enough cycles for
    // pre-stage -> shape register -> ROM register -> VGA output.
    // Other shape/text layers still use x/y directly and settle before pix_en.
    always @* begin
        dxa = (x >= 10'd320) ? (x - 10'd320) : (10'd320 - x);
        if (on_title) dya = (y >= 10'd220) ? (y - 10'd220) : (10'd220 - y);
        else          dya = (y >= 10'd240) ? (y - 10'd240) : (10'd240 - y);
    end

    assign approx_dist_next = (dxa >= dya)
        ? ({1'b0, dxa} + ({1'b0, dya} >> 1))
        : ({1'b0, dya} + ({1'b0, dxa} >> 1));

    always @(posedge clk) begin
        approx_dist <= approx_dist_next;
    end

    always @* begin
        rad  = fx_ms[10:2];
        bw   = 1;
        yc   = 0;
        code = 4'd0;

        g_col = C_BG;

        if (on_title) begin
            g_col = C_BLACK;
            if (approx_dist < 11'd48)                                    g_col = 12'h333;  // bomb body
            else if (inr(x, y, 308, 160, 24, 14))                 g_col = 12'h555;  // cap
            else if (inr(x, y, 330, 144, 4, 16))                  g_col = 12'hA85;  // fuse
            else if (blink && inr(x, y, 327, 135, 10, 10))        g_col = 12'hFA2;  // spark
        end else if (on_win) begin
            g_col = 12'h031;
        end else if (on_boom) begin
            if (fx_ms < 11'd1200) begin
                if (approx_dist < ({2'b00, rad} >> 1))                   g_col = 12'hFE4;  // yellow core
                else if (approx_dist < {2'b00, rad})                       g_col = 12'hF70;  // orange ring
                else                                              g_col = fx_ms[6] ? 12'hFFF : 12'hF60;
            end else begin
                g_col = 12'h200;
            end
        end else begin
            // ================= bomb screen
            if (y < 10'd58) begin
                g_col = C_BAR;
                for (j = 0; j < 3; j = j + 1)
                    if (inr(x, y, 536 + 32*j, 28, 24, 24) && !inr(x, y, 538 + 32*j, 30, 20, 20))
                        g_col = 12'h744;                                            // strike box
            end

            // ---- box 1: wires (13, 58)
            if (inr(x, y, 13, 58, 300, 190)) begin
                bw = act_w ? 3 : 1;
                if (!inr(x, y, 13 + bw, 58 + bw, 300 - 2*bw, 190 - 2*bw)) g_col = act_w ? C_ACTIVE : C_BORDER;
                else if (inr(x, y, 285, 68, 14, 14))                      g_col = done_w ? C_GREEN : C_LEDOFF;
                else begin
                    g_col = C_BOX;
                    if (show_w) begin
                        if (inr(x, y, 59, 90, 208, 76)) g_col = 12'h031;          // number panel
                        for (j = 0; j < 10; j = j + 1) begin                       // 10 wire-status chips
                            if (inr(x, y, 23 + 28*j, 204, 24, 16)) begin
                                if (w_pulled[j]) g_col = inr(x, y, 25 + 28*j, 206, 20, 12) ? C_BOX : C_RED;
                                else             g_col = 12'h4A5;
                            end
                        end
                    end
                end
            end

            // ---- box 2: binary (327, 58)
            if (inr(x, y, 327, 58, 300, 190)) begin
                bw = act_b ? 3 : 1;
                if (!inr(x, y, 327 + bw, 58 + bw, 300 - 2*bw, 190 - 2*bw)) g_col = act_b ? C_ACTIVE : C_BORDER;
                else if (inr(x, y, 599, 68, 14, 14))                       g_col = done_b ? C_GREEN : C_LEDOFF;
                else begin
                    g_col = C_BOX;
                    if (show_b && inr(x, y, 397, 98, 160, 58))
                        g_col = inr(x, y, 399, 100, 156, 54) ? 12'h020 : 12'h3A4;  // number display
                end
            end

            // ---- box 3: logic (13, 276)
            if (inr(x, y, 13, 276, 300, 190)) begin
                bw = act_l ? 3 : 1;
                if (!inr(x, y, 13 + bw, 276 + bw, 300 - 2*bw, 190 - 2*bw)) g_col = act_l ? C_ACTIVE : C_BORDER;
                else if (inr(x, y, 285, 286, 14, 14))                       g_col = done_l ? C_GREEN : C_LEDOFF;
                else begin
                    g_col = C_BOX;
                    if (show_l) begin
                        if (inr(x, y, 62, 349, 31, 2)  ||    // A -> gate 1
                            inr(x, y, 62, 369, 31, 2)  ||    // B -> gate 1
                            inr(x, y, 62, 409, 135, 2) ||    // C -> gate 2
                            inr(x, y, 157, 359, 24, 2) ||    // gate 1 output
                            inr(x, y, 179, 359, 2, 33) ||    // down
                            inr(x, y, 179, 389, 18, 2) ||    // -> gate 2
                            inr(x, y, 261, 399, 22, 2))      // gate 2 output
                            g_col = C_LINE;
                    end
                end
            end

            // ---- box 4: colours (327, 276)
            if (inr(x, y, 327, 276, 300, 190)) begin
                bw = act_c ? 3 : 1;
                if (!inr(x, y, 327 + bw, 276 + bw, 300 - 2*bw, 190 - 2*bw)) g_col = act_c ? C_ACTIVE : C_BORDER;
                else if (inr(x, y, 599, 286, 14, 14))                        g_col = done_c ? C_GREEN : C_LEDOFF;
                else begin
                    g_col = C_BOX;
                    if (show_c) begin
                        // squares: red up (457,316), blue left (395,364), green right (519,364), yellow down (457,412)
                        if (inr(x, y, 457, 316, 40, 40))      g_col = scol(2'd0, act_c && blink && c_lit == 2'd0);
                        else if (inr(x, y, 395, 364, 40, 40)) g_col = scol(2'd1, act_c && blink && c_lit == 2'd1);
                        else if (inr(x, y, 519, 364, 40, 40)) g_col = scol(2'd2, act_c && blink && c_lit == 2'd2);
                        else if (inr(x, y, 457, 412, 40, 40)) g_col = scol(2'd3, act_c && blink && c_lit == 2'd3);
                        else if ((c_pressed[0] && inr(x, y, 454, 313, 46, 46)) ||
                                 (c_pressed[1] && inr(x, y, 392, 361, 46, 46)) ||
                                 (c_pressed[2] && inr(x, y, 516, 361, 46, 46)) ||
                                 (c_pressed[3] && inr(x, y, 454, 409, 46, 46)))
                            g_col = 12'hFFF;                                          // pressed: white frame
                    end
                end
            end
        end
    end

    // strike flash: red frame round the whole screen
    wire flash_px = flash && on_bomb && (x < 10'd8 || x >= 10'd632 || y < 10'd8 || y >= 10'd472);

    // ------------------------------------------------------------------ stage A registers
    reg        a_hit, a_s_hit, a_flash;
    reg  [7:0] a_ch;
    reg  [2:0] a_px, a_py, a_gate;
    reg  [5:0] a_row, a_col;
    reg [11:0] a_tcol, a_gcol;

    always @(posedge clk) begin
        a_hit   <= t_hit;   a_ch  <= t_ch;  a_px  <= t_px;  a_py  <= t_py;  a_tcol <= t_col;
        a_s_hit <= s_hit;   a_gate <= s_gate;  a_row <= s_row;  a_col <= s_col;
        a_gcol  <= g_col;
        a_flash <= flash_px;
    end

    // ------------------------------------------------------------------ stage B: ROM look-ups
    wire [7:0]  font_bits;
    wire [63:0] gate_bits;

    font_rom u_font (.ch(a_ch),   .row(a_py),  .bits(font_bits));
    gate_rom u_gate (.gate(a_gate), .row(a_row), .bits(gate_bits));

    wire text_on = a_hit   && font_bits[3'd7 - a_px];
    wire gate_on = a_s_hit && gate_bits[6'd63 - a_col];

    reg [11:0] b_col;
    always @(posedge clk) begin
        if (a_flash)      b_col <= C_RED;
        else if (text_on) b_col <= a_tcol;
        else if (gate_on) b_col <= C_LINE;
        else              b_col <= a_gcol;
    end

    // ------------------------------------------------------------------ outputs (on pix_en)
    always @(posedge clk) begin
        if (pix_en) begin
            if (video_on) {vga_r, vga_g, vga_b} <= b_col;
            else          {vga_r, vga_g, vga_b} <= 12'h000;   // must be black outside 640x480
            vga_hs <= hsync_in;
            vga_vs <= vsync_in;
        end
    end
endmodule