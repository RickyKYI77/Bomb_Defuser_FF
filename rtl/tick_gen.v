// tick_gen.v - all timing enables, made from the one 100 MHz clock.
// No new clocks are created: every block runs on clk and uses these one-cycle enables.
module tick_gen #(
    parameter integer MS_DIV = 100_000      // clocks per millisecond (100 MHz board clock)
)(
    input  wire clk,
    input  wire rst,
    output reg  pix_en,     // 25 MHz: one pulse every 4 clocks (VGA pixel rate)
    output reg  ms_tick,    // 1 kHz
    output reg  sec_tick,   // 1 Hz
    output reg  blink       // square wave, toggles every 250 ms
);
    reg [1:0]  pcnt;
    reg [16:0] mcnt;        // counts 0 .. MS_DIV-1
    reg [9:0]  scnt;        // counts milliseconds 0 .. 999
    reg [7:0]  bcnt;        // counts milliseconds 0 .. 249

    always @(posedge clk) begin
        if (rst) begin
            pcnt     <= 2'd0;
            mcnt     <= 17'd0;
            scnt     <= 10'd0;
            bcnt     <= 8'd0;
            pix_en   <= 1'b0;
            ms_tick  <= 1'b0;
            sec_tick <= 1'b0;
            blink    <= 1'b0;
        end else begin
            pcnt     <= pcnt + 2'd1;
            pix_en   <= (pcnt == 2'd3);
            ms_tick  <= 1'b0;
            sec_tick <= 1'b0;

            if (mcnt == MS_DIV - 1) begin
                mcnt    <= 17'd0;
                ms_tick <= 1'b1;

                if (scnt == 10'd999) begin
                    scnt     <= 10'd0;
                    sec_tick <= 1'b1;
                end else begin
                    scnt <= scnt + 10'd1;
                end

                if (bcnt == 8'd249) begin
                    bcnt  <= 8'd0;
                    blink <= ~blink;
                end else begin
                    bcnt <= bcnt + 8'd1;
                end
            end else begin
                mcnt <= mcnt + 17'd1;
            end
        end
    end
endmodule
