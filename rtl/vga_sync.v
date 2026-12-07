// vga_sync.v - 640x480 @ 60 Hz VGA timing.
// Horizontal: 640 visible + 16 front porch + 96 sync + 48 back porch = 800 pixels.
// Vertical:   480 visible + 10 front porch +  2 sync + 33 back porch = 525 lines.
// Both sync pulses are active low.
module vga_sync (
    input  wire       clk,
    input  wire       rst,
    input  wire       pix_en,     // 25 MHz enable
    output reg  [9:0] x,          // 0..799
    output reg  [9:0] y,          // 0..524
    output wire       hsync,
    output wire       vsync,
    output wire       video_on    // 1 inside the visible 640x480 area
);
    always @(posedge clk) begin
        if (rst) begin
            x <= 10'd0;
            y <= 10'd0;
        end else if (pix_en) begin
            if (x == 10'd799) begin
                x <= 10'd0;
                if (y == 10'd524) y <= 10'd0;
                else              y <= y + 10'd1;
            end else begin
                x <= x + 10'd1;
            end
        end
    end

    assign hsync    = ~((x >= 10'd656) && (x < 10'd752));
    assign vsync    = ~((y >= 10'd490) && (y < 10'd492));
    assign video_on = (x < 10'd640) && (y < 10'd480);
endmodule
