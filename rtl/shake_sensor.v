// shake_sensor.v - one strike every time the player shakes the board during levels 2-4.
// Works with a digital vibration module (for example SW-420): its DO pin goes to one Pmod pin.
// POWER THE MODULE FROM 3.3 V ONLY (Pmod VCC pin). 5 V on the module output can damage the FPGA.
//
// How a shake is decided (all numbers are parameters):
//   - the sensor must give EDGES_NEEDED active edges inside WINDOW_MS  -> one shake
//   - the sensor is ignored for ARM_DELAY_MS after levels 2-4 start
//   - the sensor is ignored for QUIET_MS after any button press or switch flip,
//     because pushing a button also jolts the board
//   - after a strike the sensor is ignored for LOCKOUT_MS, so one long shake = one strike
module shake_sensor #(
    parameter        ACTIVE_HIGH   = 1,      // 1: module output goes HIGH on vibration, 0: goes LOW
    parameter integer EDGES_NEEDED = 1,      // 1 = most sensitive, raise it to need a harder shake
    parameter integer WINDOW_MS    = 300,
    parameter integer LOCKOUT_MS   = 1500,
    parameter integer ARM_DELAY_MS = 600,
    parameter integer QUIET_MS     = 150
)(
    input  wire clk,
    input  wire rst,
    input  wire ms_tick,
    input  wire en,          // 1 during BINARY, LOGIC and COLOURS
    input  wire quiet_p,     // 1 for a clock when a button or switch has just been used
    input  wire raw,         // sensor pin
    output reg  level,       // synchronised, polarity-corrected sensor level (1 = vibrating)
    output reg  shake_p      // one-cycle pulse = shake strike
);
    reg        s0, s1;
    reg [11:0] ignore_ms;
    reg [11:0] win_ms;
    reg [3:0]  edge_cnt;

    wire act      = ACTIVE_HIGH ? s1 : ~s1;
    wire act_edge = act & ~level;

    always @(posedge clk) begin
        if (rst) begin
            s0        <= 1'b0;
            s1        <= 1'b0;
            level     <= 1'b0;
            shake_p   <= 1'b0;
            ignore_ms <= ARM_DELAY_MS;
            win_ms    <= 12'd0;
            edge_cnt  <= 4'd0;
        end else begin
            s0      <= raw;
            s1      <= s0;
            level   <= act;
            shake_p <= 1'b0;

            if (!en) begin
                edge_cnt  <= 4'd0;
                win_ms    <= 12'd0;
                ignore_ms <= ARM_DELAY_MS;           // every new bomb starts with a short pause
            end else begin
                if (ms_tick) begin
                    if (ignore_ms != 12'd0) ignore_ms <= ignore_ms - 12'd1;
                    if (win_ms != 12'd0) begin
                        win_ms <= win_ms - 12'd1;
                        if (win_ms == 12'd1) edge_cnt <= 4'd0;   // window ended: forget the edges
                    end
                end

                if (quiet_p && ignore_ms < QUIET_MS) ignore_ms <= QUIET_MS;

                if (act_edge && ignore_ms == 12'd0 && !quiet_p) begin
                    if (edge_cnt >= EDGES_NEEDED - 1) begin
                        shake_p   <= 1'b1;
                        edge_cnt  <= 4'd0;
                        win_ms    <= 12'd0;
                        ignore_ms <= LOCKOUT_MS;
                    end else begin
                        edge_cnt <= edge_cnt + 4'd1;
                        win_ms   <= WINDOW_MS;
                    end
                end
            end
        end
    end
endmodule
