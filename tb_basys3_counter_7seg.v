`timescale 1ns/1ps

module tb_basys3_counter_7seg_extended;
    // Shorten the automatic tick and switch filter only for this simulation.
    localparam integer AUTO_CLOCKS = 20;
    localparam integer DEBOUNCE_CLOCKS = 4;
    localparam integer SWITCH_SETTLE = DEBOUNCE_CLOCKS + 4;

    reg clk = 1'b0;
    reg btnC = 1'b1;
    reg sw_manual = 1'b0;
    reg sw_step = 1'b0;
    wire [3:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;
    integer step;

    basys3_counter_7seg #(
        .CLOCKS_PER_STEP(AUTO_CLOCKS),
        .DEBOUNCE_CLOCKS(DEBOUNCE_CLOCKS)
    ) dut (
        .clk(clk), .btnC(btnC), .sw_manual(sw_manual), .sw_step(sw_step),
        .led(led), .seg(seg), .an(an), .dp(dp)
    );

    always #5 clk = ~clk; // 100 MHz

    task check_led(input [3:0] expected);
        begin
            if (led !== expected) begin
                $display("FAIL at %0t: led=%b, expected=%b", $time, led, expected);
                $fatal(1, "Counter verification failed.");
            end
        end
    endtask

    task check_hold(input integer cycles, input [3:0] expected);
        begin
            repeat (cycles) begin
                @(negedge clk); // Sample after the rising-edge update.
                check_led(expected);
            end
        end
    endtask

    function [6:0] expected_segments(input integer digit);
        // Expected active-low cathodes in G F E D C B A order.
        case (digit)
            0: expected_segments = 7'h40;
            1: expected_segments = 7'h79;
            2: expected_segments = 7'h24;
            3: expected_segments = 7'h30;
            4: expected_segments = 7'h19;
            5: expected_segments = 7'h12;
            6: expected_segments = 7'h02;
            7: expected_segments = 7'h78;
            8: expected_segments = 7'h00;
            9: expected_segments = 7'h10;
            default: expected_segments = 7'h7f;
        endcase
    endfunction

    task check_display(input [3:0] expected);
        begin
            // By the next complete frame, the display has latched the new count.
            repeat (2) @(negedge an[0]);
            #1;
            if (an !== 4'b1110 || seg !== expected_segments(expected % 10) ||
                dp !== 1'b1) begin
                $display("FAIL at %0t: units of %0d, an=%b seg=%b dp=%b",
                         $time, expected, an, seg, dp);
                $fatal(1, "Counter verification failed.");
            end

            // Sample the center of the 1 ms tens slot, past the blanking interval.
            @(posedge an[0]);
            repeat (50_000) @(negedge clk);
            if (expected >= 10) begin
                if (an !== 4'b1101 || seg !== expected_segments(1) || dp !== 1'b1) begin
                    $display("FAIL at %0t: tens of %0d, an=%b seg=%b dp=%b",
                             $time, expected, an, seg, dp);
                    $fatal(1, "Counter verification failed.");
                end
            end else if (an !== 4'b1111) begin
                $display("FAIL at %0t: tens must be blank for %0d, an=%b",
                         $time, expected, an);
                $fatal(1, "Counter verification failed.");
            end
            check_led(expected);
            $display("PASS: display shows %0d, led=%b", expected, led);
        end
    endtask

    initial begin
        $timeformat(-6, 3, " us", 0);
        check_hold(SWITCH_SETTLE, 0);
        btnC = 1'b0;

        // Release passes through the two-stage reset synchronizer.
        check_hold(AUTO_CLOCKS + 1, 0);
        check_hold(1, 1);
        check_hold(AUTO_CLOCKS - 1, 1);
        check_hold(1, 2);
        $display("PASS: automatic mode");

        // Enter manual mode while SW0 is already high. The count must hold.
        sw_step = 1'b1;
        check_hold(SWITCH_SETTLE, 2);
        sw_manual = 1'b1;
        check_hold(SWITCH_SETTLE + AUTO_CLOCKS, 2);
        sw_step = 1'b0;
        check_hold(SWITCH_SETTLE, 2);

        // A pulse shorter than the debounce time must not create a step.
        sw_step = 1'b1;
        check_hold(DEBOUNCE_CLOCKS - 1, 2);
        sw_step = 1'b0;
        check_hold(SWITCH_SETTLE, 2);

        sw_step = 1'b1;
        repeat (SWITCH_SETTLE) @(negedge clk);
        check_hold(AUTO_CLOCKS, 3);
        $display("PASS: pause, one step per SW0 rising edge, and debounce");

        // Reset during manual mode with SW0 held high.
        btnC = 1'b1;
        repeat (3) @(negedge clk);
        check_led(0);
        btnC = 1'b0;
        check_hold(SWITCH_SETTLE, 0);
        check_display(0);

        // Check both displays for every count, including the 15 -> 0 wrap.
        for (step = 1; step <= 16; step = step + 1) begin
            sw_step = 1'b0;
            check_hold(SWITCH_SETTLE, step - 1);
            sw_step = 1'b1;
            repeat (SWITCH_SETTLE) @(negedge clk);
            check_led(step[3:0]);
            check_display(step[3:0]);
        end

        sw_manual = 1'b0;
        check_hold(AUTO_CLOCKS - 1, 0);
        repeat (SWITCH_SETTLE + 1) @(negedge clk);
        check_led(1);

        $display("PASS: return to automatic after wrap");

        // Exercise reset while the automatic counter is already nonzero.
        btnC = 1'b1;
        repeat (3) @(negedge clk);
        check_led(0);
        check_hold(AUTO_CLOCKS + 3, 0);
        btnC = 1'b0;
        check_hold(AUTO_CLOCKS + 1, 0);
        check_hold(1, 1);
        $display("PASS: active reset in automatic mode");

        // SW0 is still high. Entering manual must not create a step.
        sw_manual = 1'b1;
        check_hold(SWITCH_SETTLE + AUTO_CLOCKS, 1);
        for (step = 2; step <= 7; step = step + 1) begin
            sw_step = 1'b0;
            check_hold(SWITCH_SETTLE, step - 1);
            sw_step = 1'b1;
            repeat (SWITCH_SETTLE) @(negedge clk);
            check_led(step[3:0]);
            check_hold(AUTO_CLOCKS, step[3:0]);
        end

        // Resume from seven: preserve the value, then increment to eight.
        sw_manual = 1'b0;
        check_hold(AUTO_CLOCKS - 1, 7);
        repeat (SWITCH_SETTLE + 1) @(negedge clk);
        check_led(8);
        $display("PASS: automatic mode resumes from a nonzero count");

        // Finish with a stable value and a verified complete display frame.
        sw_manual = 1'b1;
        check_hold(SWITCH_SETTLE + AUTO_CLOCKS, 8);
        check_display(8);

        $display("PASS: all extended Basys 3 counter checks");
        $finish;
    end

    initial begin
        #120_000_000;
        $display("FAIL at %0t: simulation timeout", $time);
        $fatal(1, "Counter verification failed.");
    end
endmodule
