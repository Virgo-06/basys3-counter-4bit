`timescale 1ns/1ps

module basys3_counter_7seg #(
    parameter integer CLOCKS_PER_STEP = 100_000_000,
    parameter integer DEBOUNCE_CLOCKS = 1_000_000
) (
    input  wire       clk,
    input  wire       btnC,
    input  wire       sw_manual, // SW15: 0 = automatic, 1 = manual
    input  wire       sw_step,   // SW0: each rising transition adds one in manual mode
    output reg  [3:0] led,
    output reg  [6:0] seg = 7'b1111111,
    output reg  [3:0] an  = 4'b1111,
    output wire       dp
);

    localparam integer TIMER_WIDTH = (CLOCKS_PER_STEP > 1) ? $clog2(CLOCKS_PER_STEP) : 1;
    localparam [TIMER_WIDTH-1:0] LAST_TICK = CLOCKS_PER_STEP - 1;

    (* ASYNC_REG = "TRUE" *) reg [1:0] reset_sync = 2'b11;
    reg [TIMER_WIDTH-1:0] auto_timer;
    wire manual_mode;
    wire step_level;
    reg manual_previous = 1'b0;
    reg step_previous   = 1'b0;

    basys3_counter_switch #(.STABLE_CYCLES(DEBOUNCE_CLOCKS)) mode_filter (
        .clk(clk), .switch_in(sw_manual), .switch_out(manual_mode)
    );

    basys3_counter_switch #(.STABLE_CYCLES(DEBOUNCE_CLOCKS)) step_filter (
        .clk(clk), .switch_in(sw_step), .switch_out(step_level)
    );

    always @(posedge clk) begin
        reset_sync      <= {reset_sync[0], btnC};
        manual_previous <= manual_mode;
        step_previous   <= step_level;

        if (reset_sync[1]) begin
            led        <= 4'd0;
            auto_timer <= 0;
        end else if (manual_mode) begin
            auto_timer <= 0;
            // Require a fresh SW0 rising edge while already in manual mode.
            if (manual_previous && step_level && !step_previous)
                led <= led + 4'd1;
        end else if (auto_timer == LAST_TICK) begin
            led        <= led + 4'd1;
            auto_timer <= 0;
        end else begin
            auto_timer <= auto_timer + 1'b1;
        end
    end

    // Each digit gets a 1 ms slot at 100 MHz. Blank between the slots
    // so the cathodes can change before the next digit is enabled.
    reg [16:0] scan_timer = 17'd0;
    reg scan_tens = 1'b0;
    reg [3:0] display_value = 4'd0;
    wire has_tens = (display_value >= 4'd10);
    wire [3:0] ones = has_tens ? (display_value - 4'd10) : display_value;

    assign dp = 1'b1; // Active-low decimal point stays off.

    always @(posedge clk) begin
        if (scan_timer == 17'd99_999) begin
            scan_timer <= 17'd0;
            scan_tens  <= ~scan_tens;
            an         <= 4'b1111;

            // Capture once per full display refresh to keep both digits in sync.
            if (scan_tens)
                display_value <= led;
        end else begin
            scan_timer <= scan_timer + 1'b1;
            if (scan_timer == 17'd128)
                seg <= digit_pattern(scan_tens ? 4'd1 : ones);
            if (scan_timer == 17'd256) begin
                if (!scan_tens)
                    an <= 4'b1110; // AN0, rightmost digit
                else if (has_tens)
                    an <= 4'b1101; // AN1, tens digit
            end
        end
    end

    // Active-low segments in bit order G F E D C B A.
    function [6:0] digit_pattern(input [3:0] digit);
        case (digit)
            4'd0: digit_pattern = 7'b1000000;
            4'd1: digit_pattern = 7'b1111001;
            4'd2: digit_pattern = 7'b0100100;
            4'd3: digit_pattern = 7'b0110000;
            4'd4: digit_pattern = 7'b0011001;
            4'd5: digit_pattern = 7'b0010010;
            4'd6: digit_pattern = 7'b0000010;
            4'd7: digit_pattern = 7'b1111000;
            4'd8: digit_pattern = 7'b0000000;
            4'd9: digit_pattern = 7'b0010000;
            default: digit_pattern = 7'b1111111;
        endcase
    endfunction

endmodule

module basys3_counter_switch #(
    parameter integer STABLE_CYCLES = 1_000_000
) (
    input  wire clk,
    input  wire switch_in,
    output reg  switch_out = 1'b0
);

    localparam integer TIMER_WIDTH = (STABLE_CYCLES > 1) ? $clog2(STABLE_CYCLES) : 1;
    localparam [TIMER_WIDTH-1:0] LAST_TICK = STABLE_CYCLES - 1;

    (* ASYNC_REG = "TRUE" *) reg [1:0] switch_sync = 2'b00;
    reg [TIMER_WIDTH-1:0] stable_timer = 0;

    always @(posedge clk) begin
        switch_sync <= {switch_sync[0], switch_in};
        if (switch_sync[1] == switch_out) begin
            stable_timer <= 0;
        end else if (stable_timer == LAST_TICK) begin
            switch_out   <= switch_sync[1];
            stable_timer <= 0;
        end else begin
            stable_timer <= stable_timer + 1'b1;
        end
    end

endmodule
