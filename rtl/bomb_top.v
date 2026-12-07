// bomb_top.v - Bomb Defuser, CPE222 final project, Nexys A7-100T.
// Top level: connects every module to the board pins.
// Port names match the Digilent Nexys-A7-100T master XDC file.
module bomb_top (
    input  wire        CLK100MHZ,
    input  wire        CPU_RESETN,     // reset button, active low
    input  wire        BTNC,
    input  wire        BTNU,
    input  wire        BTNL,
    input  wire        BTNR,
    input  wire        BTND,
    input  wire [15:0] SW,
    input  wire [9:0]  WIRE,           // 10 real jumper wires: 1 = pulled out (Pmod JA + JB[1..2])
    input  wire        SHAKE,          // vibration sensor output (Pmod JC[1])
    output wire [15:0] LED,
    output wire        CA, CB, CC, CD, CE, CF, CG, DP,
    output wire [7:0]  AN,
    output wire [3:0]  VGA_R,
    output wire [3:0]  VGA_G,
    output wire [3:0]  VGA_B,
    output wire        VGA_HS,
    output wire        VGA_VS,
    output wire        AUD_PWM,
    output wire        AUD_SD
);
    localparam IDLE = 3'd0, WIRES = 3'd1, BINARY = 3'd2, LOGIC = 3'd3,
               COLOURS = 3'd4, DEFUSED = 3'd5, BOOM = 3'd6;

    wire clk = CLK100MHZ;

    // ---------------------------------------------------------------- reset (synchronised)
    reg [1:0] rst_ff = 2'b11;          // starts in reset when the board is programmed
    always @(posedge clk) rst_ff <= {rst_ff[0], ~CPU_RESETN};
    wire rst = rst_ff[1];

    // ---------------------------------------------------------------- timing enables
    wire pix_en, ms_tick, sec_tick, blink;
    tick_gen u_tick (
        .clk(clk), .rst(rst),
        .pix_en(pix_en), .ms_tick(ms_tick), .sec_tick(sec_tick), .blink(blink)
    );

    // ---------------------------------------------------------------- inputs
    wire btnc_p, btnu_p, btnl_p, btnr_p, btnd_p;
    debounce u_db_c (.clk(clk), .rst(rst), .ms_tick(ms_tick), .btn_in(BTNC), .pressed(btnc_p));
    debounce u_db_u (.clk(clk), .rst(rst), .ms_tick(ms_tick), .btn_in(BTNU), .pressed(btnu_p));
    debounce u_db_l (.clk(clk), .rst(rst), .ms_tick(ms_tick), .btn_in(BTNL), .pressed(btnl_p));
    debounce u_db_r (.clk(clk), .rst(rst), .ms_tick(ms_tick), .btn_in(BTNR), .pressed(btnr_p));
    debounce u_db_d (.clk(clk), .rst(rst), .ms_tick(ms_tick), .btn_in(BTND), .pressed(btnd_p));

    wire [15:0] sw, sw_rise;
    sync_switches u_sw (.clk(clk), .rst(rst), .sw_in(SW), .sw(sw), .rise(sw_rise));

    wire [23:0] lfsr;
    lfsr24 u_lfsr (.clk(clk), .rst(rst), .q(lfsr));

    // real wires: debounced, 1 = pulled out. The bomb can only be armed when all 10 are plugged in.
    wire [9:0] wire_level;
    wire_sense u_wsense (.clk(clk), .rst(rst), .ms_tick(ms_tick), .raw(WIRE), .level(wire_level));
    wire wires_plugged = (wire_level == 10'd0);

    // any button press or switch flip jolts the board: tell the shake sensor to ignore it briefly
    reg [15:0] sw_prev;
    always @(posedge clk) sw_prev <= sw;
    wire quiet_p = btnc_p | btnu_p | btnl_p | btnr_p | btnd_p | (sw != sw_prev);

    // ---------------------------------------------------------------- game controller
    wire [2:0]  state;
    wire [1:0]  strikes;
    wire [23:0] seed;
    wire        boom_by_strikes;
    wire        wires_solved, binary_solved, logic_solved, colours_solved;
    wire        w_strike, b_strike, l_strike, c_strike, shake_strike;
    wire        strike_any = w_strike | b_strike | l_strike | c_strike | shake_strike;
    wire        time_up;

    bomb_ctrl u_ctrl (
        .clk(clk), .rst(rst),
        .btnc_p(btnc_p),
        .switches_down((sw[14:0] == 15'd0) && wires_plugged),
        .wires_solved(wires_solved), .binary_solved(binary_solved),
        .logic_solved(logic_solved), .colours_solved(colours_solved),
        .strike_p(strike_any), .time_up(time_up), .lfsr(lfsr),
        .state(state), .strikes(strikes), .seed(seed), .boom_by_strikes(boom_by_strikes)
    );

    wire armed   = (state == WIRES) || (state == BINARY) || (state == LOGIC) || (state == COLOURS);
    wire mod_rst = rst || (state == IDLE);      // puzzles start fresh for every new bomb

    // ---------------------------------------------------------------- timer
    wire [3:0] t_min, t_sec_t, t_sec_o;
    countdown u_timer (
        .clk(clk), .rst(rst), .load(state == IDLE), .run(armed), .sec_tick(sec_tick),
        .min(t_min), .sec_t(t_sec_t), .sec_o(t_sec_o), .time_up(time_up)
    );

    // ---------------------------------------------------------------- puzzle modules
    wire [3:0] w_d1, w_d2;
    wire [9:0] w_pulled;
    wire [1:0] w_hits;
    mod_wires u_wires (
        .clk(clk), .rst(mod_rst), .en(state == WIRES),
        .a_sel(seed[23:20]), .step_sel(seed[19:16]), .pulled_in(wire_level),
        .d1(w_d1), .d2(w_d2), .pulled(w_pulled), .hits(w_hits),
        .solved(wires_solved), .strike_p(w_strike)
    );

    wire [3:0] b_number;
    mod_binary u_binary (
        .clk(clk), .rst(mod_rst), .en(state == BINARY),
        .seed4(seed[3:0]), .sw_bits(sw[11:8]), .btnc_p(btnc_p),
        .number(b_number), .solved(binary_solved), .strike_p(b_strike)
    );

    wire [2:0] l_g1, l_g2;
    wire       l_target, l_out;
    mod_logic u_logic (
        .clk(clk), .rst(mod_rst), .en(state == LOGIC),
        .puz_sel(seed[14:11]), .a(sw[7]), .b(sw[6]), .c(sw[5]), .btnc_p(btnc_p),
        .g1(l_g1), .g2(l_g2), .target(l_target), .out(l_out),
        .solved(logic_solved), .strike_p(l_strike)
    );

    wire [7:0] c_order;
    wire [1:0] c_stage, c_lit;
    wire [3:0] c_pressed, c_banned;
    mod_colours u_colours (
        .clk(clk), .rst(mod_rst), .en(state == COLOURS),
        .ord_sel(seed[18:15]), .btn_p({btnd_p, btnr_p, btnl_p, btnu_p}),
        .order(c_order), .stage(c_stage), .pressed(c_pressed), .lit(c_lit), .banned(c_banned),
        .solved(colours_solved), .strike_p(c_strike)
    );

    // ---------------------------------------------------------------- shake sensor (levels 2-4)
    wire shake_en = (state == BINARY) || (state == LOGIC) || (state == COLOURS);
    wire shake_level;
    shake_sensor #(
        .ACTIVE_HIGH(1),        // set to 0 if your module output goes LOW when it vibrates
        .EDGES_NEEDED(1)        // 1 = very sensitive; use 2 or 3 if it triggers too easily
    ) u_shake (
        .clk(clk), .rst(rst), .ms_tick(ms_tick), .en(shake_en), .quiet_p(quiet_p),
        .raw(SHAKE), .level(shake_level), .shake_p(shake_strike)
    );

    // ---------------------------------------------------------------- effects timers
    reg [2:0]  prev_state;
    reg [10:0] fx_ms;          // ms since the state changed (explosion animation)
    reg [8:0]  flash_ms;       // red strike frame, 300 ms
    reg [9:0]  shake_ms;       // "SHAKE STRIKE!" message, 800 ms
    always @(posedge clk) begin
        if (rst) begin
            prev_state <= IDLE;
            fx_ms      <= 11'd0;
            flash_ms   <= 9'd0;
            shake_ms   <= 10'd0;
        end else begin
            prev_state <= state;
            if (state != prev_state)                  fx_ms <= 11'd0;
            else if (ms_tick && fx_ms != 11'd2047)    fx_ms <= fx_ms + 11'd1;

            if (strike_any)                           flash_ms <= 9'd300;
            else if (ms_tick && flash_ms != 9'd0)     flash_ms <= flash_ms - 9'd1;

            if (shake_strike)                         shake_ms <= 10'd800;
            else if (ms_tick && shake_ms != 10'd0)    shake_ms <= shake_ms - 10'd1;
        end
    end

    // ---------------------------------------------------------------- VGA
    wire [9:0] x, y;
    wire       hsync, vsync, video_on;
    vga_sync u_vga (
        .clk(clk), .rst(rst), .pix_en(pix_en),
        .x(x), .y(y), .hsync(hsync), .vsync(vsync), .video_on(video_on)
    );

    renderer u_render (
        .clk(clk), .pix_en(pix_en), .x(x), .y(y),
        .video_on(video_on), .hsync_in(hsync), .vsync_in(vsync),
        .state(state), .strikes(strikes), .serial(seed[15:0]),
        .t_min(t_min), .t_sec_t(t_sec_t), .t_sec_o(t_sec_o),
        .blink(blink), .flash(flash_ms != 9'd0), .fx_ms(fx_ms),
        .boom_by_strikes(boom_by_strikes), .sw(sw),
        .w_d1(w_d1), .w_d2(w_d2), .w_pulled(w_pulled), .w_hits(w_hits),
        .wires_plugged(wires_plugged), .shake_flash(shake_ms != 10'd0), .shake_armed(shake_en),
        .b_number(b_number),
        .l_g1(l_g1), .l_g2(l_g2), .l_target(l_target),
        .c_lit(c_lit), .c_stage(c_stage), .c_pressed(c_pressed), .c_solved(colours_solved),
        .vga_r(VGA_R), .vga_g(VGA_G), .vga_b(VGA_B), .vga_hs(VGA_HS), .vga_vs(VGA_VS)
    );

    // ---------------------------------------------------------------- 7-segment display
    wire [6:0] seg;
    sevenseg u_seg (
        .clk(clk), .rst(rst), .state(state), .strikes(strikes),
        .t_min(t_min), .t_sec_t(t_sec_t), .t_sec_o(t_sec_o), .blink(blink),
        .an(AN), .seg(seg), .dp(DP)
    );
    assign {CG, CF, CE, CD, CC, CB, CA} = seg;

    // ---------------------------------------------------------------- LEDs
    // IDLE: LEDs show the switches. Armed: LED15..12 = solved modules, LED3 = shake sensor, LED2..0 = strikes.
    assign LED = (state == IDLE) ? sw :
                 { (state >= BINARY)  && (state <= DEFUSED),
                   (state >= LOGIC)   && (state <= DEFUSED),
                   (state >= COLOURS) && (state <= DEFUSED),
                   (state == DEFUSED),
                   8'd0, shake_level,          // LED3 = live shake sensor (use it to tune the module)
                   (strikes >= 2'd3), (strikes >= 2'd2), (strikes >= 2'd1) };

    // ---------------------------------------------------------------- sound (SW15 = on/off)
    wire tone_on;
    beeper u_beep (
        .clk(clk), .rst(rst), .ms_tick(ms_tick),
        .tick_ev(sec_tick && armed),
        .strike_ev(strike_any),
        .boom_ev(state == BOOM && prev_state != BOOM),
        .win_ev(state == DEFUSED && prev_state != DEFUSED),
        .noise(lfsr[0]),
        .tone_on(tone_on)
    );
    // AUD_PWM must only be pulled low or left floating (high-impedance) on the Nexys A7.
    assign AUD_PWM = (sw[15] && tone_on) ? 1'bz : 1'b0;
    assign AUD_SD  = sw[15];
endmodule
