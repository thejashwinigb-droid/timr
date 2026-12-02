/*module tb_ble_fine_timer;

    parameter integer CLK_FREQ_HZ = 24000000;

    reg clk_radio;
    reg rst_n;

    // Timestamp capture inputs
    reg packet_end;
    reg rx_anchor_sync;
    reg tx_start;

    // TX deadline inputs
    reg tx_deadline_load;
    reg tx_deadline_en;
    reg [31:0] tx_deadline;

    // RX open deadline inputs
    reg rx_open_deadline_load;
    reg rx_open_deadline_en;
    reg [31:0] rx_open_deadline;

    // RX close deadline inputs
    reg rx_close_deadline_load;
    reg rx_close_deadline_en;
    reg [31:0] rx_close_deadline;

    // Event deadline inputs
    reg event_deadline_load;
    reg event_deadline_en;
    reg [31:0] event_deadline;

    // DUT outputs
    wire us_tick;
    wire [31:0] now;

    wire [31:0] packet_end_ts;
    wire [31:0] rx_anchor_ts;
    wire [31:0] tx_start_ts;

    wire tx_deadline_match;
    wire rx_open_deadline_match;
    wire rx_close_deadline_match;
    wire event_deadline_match;

    integer pass_count;
    integer fail_count;


    // ------------------------------------------------
    // DUT instantiation
    // ------------------------------------------------

    ble_fine_timer #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) dut (

        .clk_radio(clk_radio),
        .rst_n(rst_n),

        .packet_end(packet_end),
        .rx_anchor_sync(rx_anchor_sync),
        .tx_start(tx_start),

        .tx_deadline_load(tx_deadline_load),
        .tx_deadline_en(tx_deadline_en),
        .tx_deadline(tx_deadline),

        .rx_open_deadline_load(rx_open_deadline_load),
        .rx_open_deadline_en(rx_open_deadline_en),
        .rx_open_deadline(rx_open_deadline),

        .rx_close_deadline_load(rx_close_deadline_load),
        .rx_close_deadline_en(rx_close_deadline_en),
        .rx_close_deadline(rx_close_deadline),

        .event_deadline_load(event_deadline_load),
        .event_deadline_en(event_deadline_en),
        .event_deadline(event_deadline),

        .us_tick(us_tick),
        .now(now),

        .packet_end_ts(packet_end_ts),
        .rx_anchor_ts(rx_anchor_ts),
        .tx_start_ts(tx_start_ts),

        .tx_deadline_match(tx_deadline_match),
        .rx_open_deadline_match(rx_open_deadline_match),
        .rx_close_deadline_match(rx_close_deadline_match),
        .event_deadline_match(event_deadline_match)
    );


    // ------------------------------------------------
    // 24 MHz clock
    // Period approximately 41.667 ns
    // ------------------------------------------------

    initial begin
        clk_radio = 1'b0;
        forever #20.833 clk_radio = ~clk_radio;
    end


    // ------------------------------------------------
    // Wait for timer to reach an expected value
    // ------------------------------------------------

    task wait_for_now;

        input [31:0] expected_time;

        integer timeout_count;

        begin

            timeout_count = 0;

            while ((now !== expected_time) &&
                   (timeout_count < 1000)) begin

                @(posedge clk_radio);
                #1;

                timeout_count = timeout_count + 1;

            end

            if (now !== expected_time) begin
                $display("ERROR: Timer timeout. Expected=%h Actual=%h",
                         expected_time, now);
                fail_count = fail_count + 1;
            end

        end

    endtask


    // ------------------------------------------------
    // Wait one radio clock cycle
    // ------------------------------------------------

    task wait_one_cycle;

        begin
            @(posedge clk_radio);
            #1;
        end

    endtask


    // ------------------------------------------------
    // Check 32-bit value
    // ------------------------------------------------

    task check_value;

        input [31:0] actual;
        input [31:0] expected;
        input [255:0] test_name;

        begin

            if (actual === expected) begin

                pass_count = pass_count + 1;
                $display("PASS: %0s", test_name);

            end
            else begin

                fail_count = fail_count + 1;

                $display("FAIL: %0s | Expected=%h Actual=%h",
                         test_name, expected, actual);

            end

        end

    endtask


    // ------------------------------------------------
    // Check single-bit value
    // ------------------------------------------------

    task check_bit;

        input actual;
        input expected;
        input [255:0] test_name;

        begin

            if (actual === expected) begin

                pass_count = pass_count + 1;
                $display("PASS: %0s", test_name);

            end
            else begin

                fail_count = fail_count + 1;

                $display("FAIL: %0s | Expected=%b Actual=%b",
                         test_name, expected, actual);

            end

        end

    endtask


    // ------------------------------------------------
    // Main test sequence
    // ------------------------------------------------

    initial begin

        pass_count = 0;
        fail_count = 0;

        // Initialize inputs
        rst_n = 1'b0;

        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        tx_deadline_load = 1'b0;
        tx_deadline_en = 1'b0;
        tx_deadline = 32'd0;

        rx_open_deadline_load = 1'b0;
        rx_open_deadline_en = 1'b0;
        rx_open_deadline = 32'd0;

        rx_close_deadline_load = 1'b0;
        rx_close_deadline_en = 1'b0;
        rx_close_deadline = 32'd0;

        event_deadline_load = 1'b0;
        event_deadline_en = 1'b0;
        event_deadline = 32'd0;


        // ============================================
        // TEST 1: Reset
        // ============================================

        repeat (5) wait_one_cycle;

        check_value(now, 32'd0, "Reset timer value");
        check_bit(us_tick, 1'b0, "Reset tick output");

        check_value(packet_end_ts, 32'd0,
                    "Reset packet timestamp");

        check_value(rx_anchor_ts, 32'd0,
                    "Reset anchor timestamp");

        check_value(tx_start_ts, 32'd0,
                    "Reset TX timestamp");


        // Release reset away from active clock edge
        @(negedge clk_radio);
        rst_n = 1'b1;


        // ============================================
        // TEST 2: Microsecond tick generation
        // ============================================

        wait_for_now(32'd1);

        check_bit(us_tick, 1'b1,
                  "Tick asserted at 1 us");

        // At 24 MHz, the next radio clock is not another us tick.
        wait_one_cycle;

        check_bit(us_tick, 1'b0,
                  "Tick deasserted after one radio cycle");

        check_value(now, 32'd1,
                    "Timer holds between microsecond ticks");

        wait_for_now(32'd2);

        check_bit(us_tick, 1'b1,
                  "Second microsecond tick");


        // ============================================
        // TEST 3: Timestamp capture
        // ============================================

        // Wait away from the next microsecond boundary.
        repeat (2) wait_one_cycle;

        @(negedge clk_radio);

        packet_end = 1'b1;
        rx_anchor_sync = 1'b1;
        tx_start = 1'b1;

        wait_one_cycle;

        @(negedge clk_radio);

        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        check_value(packet_end_ts, now,
                    "Packet end timestamp capture");

        check_value(rx_anchor_ts, now,
                    "RX anchor timestamp capture");

        check_value(tx_start_ts, now,
                    "TX start timestamp capture");


        // ============================================
        // TEST 4: TX deadline exact match
        // ============================================

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd3;

        wait_one_cycle;

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;

        wait_for_now(tx_deadline - 32'd1);

        check_bit(tx_deadline_match, 1'b0,
                  "TX deadline not matched early");

        wait_for_now(tx_deadline);

        check_bit(tx_deadline_match, 1'b1,
                  "TX deadline matches at target");

        wait_one_cycle;

        check_bit(tx_deadline_match, 1'b0,
                  "TX match is one-cycle pulse");


        // ============================================
        // TEST 5: RX opening deadline
        // ============================================

        @(negedge clk_radio);

        rx_open_deadline_en = 1'b1;
        rx_open_deadline_load = 1'b1;
        rx_open_deadline = now + 32'd3;

        wait_one_cycle;

        @(negedge clk_radio);
        rx_open_deadline_load = 1'b0;

        wait_for_now(rx_open_deadline - 32'd1);

        check_bit(rx_open_deadline_match, 1'b0,
                  "RX open not matched early");

        wait_for_now(rx_open_deadline);

        check_bit(rx_open_deadline_match, 1'b1,
                  "RX open matches at target");

        wait_one_cycle;

        check_bit(rx_open_deadline_match, 1'b0,
                  "RX open match is one-cycle pulse");


        // ============================================
        // TEST 6: RX closing deadline
        // ============================================

        @(negedge clk_radio);

        rx_close_deadline_en = 1'b1;
        rx_close_deadline_load = 1'b1;
        rx_close_deadline = now + 32'd3;

        wait_one_cycle;

        @(negedge clk_radio);
        rx_close_deadline_load = 1'b0;

        wait_for_now(rx_close_deadline - 32'd1);

        check_bit(rx_close_deadline_match, 1'b0,
                  "RX close not matched early");

        wait_for_now(rx_close_deadline);

        check_bit(rx_close_deadline_match, 1'b1,
                  "RX close matches at target");

        wait_one_cycle;

        check_bit(rx_close_deadline_match, 1'b0,
                  "RX close match is one-cycle pulse");


        // ============================================
        // TEST 7: Event / anchor deadline
        // ============================================

        @(negedge clk_radio);

        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = now + 32'd3;

        wait_one_cycle;

        @(negedge clk_radio);
        event_deadline_load = 1'b0;

        wait_for_now(event_deadline - 32'd1);

        check_bit(event_deadline_match, 1'b0,
                  "Event not matched early");

        wait_for_now(event_deadline);

        check_bit(event_deadline_match, 1'b1,
                  "Event deadline matches at target");

        wait_one_cycle;

        check_bit(event_deadline_match, 1'b0,
                  "Event match is one-cycle pulse");


        // ============================================
        // TEST 8: Deadline replacement
        // ============================================

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd10;

        wait_one_cycle;

        @(negedge clk_radio);

        // Replace the old pending deadline.
        tx_deadline = now + 32'd3;
        tx_deadline_load = 1'b1;

        wait_one_cycle;

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;

        wait_for_now(tx_deadline - 32'd1);

        check_bit(tx_deadline_match, 1'b0,
                  "Replacement deadline not matched early");

        wait_for_now(tx_deadline);

        check_bit(tx_deadline_match, 1'b1,
                  "Replacement deadline matches");


        // ============================================
        // TEST 9: Disable cancels pending deadline
        // ============================================

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd5;

        wait_one_cycle;

        @(negedge clk_radio);

        tx_deadline_load = 1'b0;
        tx_deadline_en = 1'b0;

        wait_for_now(now + 32'd6);

        check_bit(tx_deadline_match, 1'b0,
                  "Disabled TX deadline is cancelled");


        // ============================================
        // TEST 10: Load ignored when disabled
        // ============================================

        @(negedge clk_radio);

        tx_deadline_en = 1'b0;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd2;

        wait_one_cycle;

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;

        wait_for_now(now + 32'd3);

        check_bit(tx_deadline_match, 1'b0,
                  "Load ignored while channel disabled");


        // ============================================
        // TEST 11: Timer rollover
        // ============================================

        // Testbench-only hierarchical deposit.
        // Reset the accumulator phase to make the rollover
        // test deterministic.
        @(negedge clk_radio);

        dut.now = 32'hFFFFFFFE;
        dut.phase_accum = 64'd0;

        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = 32'h00000001;

        wait_one_cycle;

        @(negedge clk_radio);
        event_deadline_load = 1'b0;

        // Deadline is 1. Timer must pass through:
        // FFFFFFFF -> 00000000 -> 00000001
        wait_for_now(32'h00000000);

        check_bit(event_deadline_match, 1'b0,
                  "Rollover deadline not matched at zero");

        wait_for_now(32'h00000001);

        check_bit(event_deadline_match, 1'b1,
                  "Deadline matches after rollover");

        wait_one_cycle;

        check_bit(event_deadline_match, 1'b0,
                  "Rollover match is one-cycle pulse");


        // ============================================
        // TEST 12: Final result
        // ============================================

        $display("-----------------------------------------");
        $display("BLE FINE TIMER TEST SUMMARY");
        $display("PASS COUNT = %0d", pass_count);
        $display("FAIL COUNT = %0d", fail_count);
        $display("-----------------------------------------");

        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");

        $finish;

    end

endmodule */




/*module tb_ble_fine_timer;

    parameter integer CLK_FREQ_HZ = 24000000;
    parameter integer RANDOM_TEST_CYCLES = 5000;

    // ------------------------------------------------------------
    // DUT inputs
    // ------------------------------------------------------------

    reg clk_radio;
    reg rst_n;

    reg packet_end;
    reg rx_anchor_sync;
    reg tx_start;

    reg tx_deadline_load;
    reg tx_deadline_en;
    reg [31:0] tx_deadline;

    reg rx_open_deadline_load;
    reg rx_open_deadline_en;
    reg [31:0] rx_open_deadline;

    reg rx_close_deadline_load;
    reg rx_close_deadline_en;
    reg [31:0] rx_close_deadline;

    reg event_deadline_load;
    reg event_deadline_en;
    reg [31:0] event_deadline;

    // ------------------------------------------------------------
    // DUT outputs
    // ------------------------------------------------------------

    wire us_tick;
    wire [31:0] now;

    wire [31:0] packet_end_ts;
    wire [31:0] rx_anchor_ts;
    wire [31:0] tx_start_ts;

    wire tx_deadline_match;
    wire rx_open_deadline_match;
    wire rx_close_deadline_match;
    wire event_deadline_match;

    // ------------------------------------------------------------
    // DUT instance
    // ------------------------------------------------------------

    ble_fine_timer #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) dut (
        .clk_radio(clk_radio),
        .rst_n(rst_n),

        .packet_end(packet_end),
        .rx_anchor_sync(rx_anchor_sync),
        .tx_start(tx_start),

        .tx_deadline_load(tx_deadline_load),
        .tx_deadline_en(tx_deadline_en),
        .tx_deadline(tx_deadline),

        .rx_open_deadline_load(rx_open_deadline_load),
        .rx_open_deadline_en(rx_open_deadline_en),
        .rx_open_deadline(rx_open_deadline),

        .rx_close_deadline_load(rx_close_deadline_load),
        .rx_close_deadline_en(rx_close_deadline_en),
        .rx_close_deadline(rx_close_deadline),

        .event_deadline_load(event_deadline_load),
        .event_deadline_en(event_deadline_en),
        .event_deadline(event_deadline),

        .us_tick(us_tick),
        .now(now),

        .packet_end_ts(packet_end_ts),
        .rx_anchor_ts(rx_anchor_ts),
        .tx_start_ts(tx_start_ts),

        .tx_deadline_match(tx_deadline_match),
        .rx_open_deadline_match(rx_open_deadline_match),
        .rx_close_deadline_match(rx_close_deadline_match),
        .event_deadline_match(event_deadline_match)
    );

    // ------------------------------------------------------------
    // Clock generation
    // 24 MHz example: period approximately 41.667 ns
    // ------------------------------------------------------------

    initial begin
        clk_radio = 1'b0;
        forever #20.833 clk_radio = ~clk_radio;
    end

    // ------------------------------------------------------------
    // Reference model
    // ------------------------------------------------------------

    localparam [63:0] CLK_FREQ = CLK_FREQ_HZ;
    localparam [63:0] TICK_INCREMENT = 64'd1000000;

    reg [63:0] model_phase;
    reg [31:0] model_now;

    reg model_us_tick;

    reg [31:0] model_packet_end_ts;
    reg [31:0] model_rx_anchor_ts;
    reg [31:0] model_tx_start_ts;

    reg [31:0] model_tx_deadline;
    reg [31:0] model_rx_open_deadline;
    reg [31:0] model_rx_close_deadline;
    reg [31:0] model_event_deadline;

    reg model_tx_pending;
    reg model_rx_open_pending;
    reg model_rx_close_pending;
    reg model_event_pending;

    reg model_tx_match;
    reg model_rx_open_match;
    reg model_rx_close_match;
    reg model_event_match;

    reg model_tick_next;
    reg [31:0] model_timestamp_now;

    integer checked_cycles;
    integer error_count;

    integer random_seed;

    // ------------------------------------------------------------
    // Deadline comparison function
    // ------------------------------------------------------------

    function deadline_reached;
        input [31:0] current_time;
        input [31:0] target_time;

        reg signed [31:0] difference;

        begin
            difference = $signed(current_time - target_time);
            deadline_reached = (difference >= 0);
        end
    endfunction

    // ------------------------------------------------------------
    // Reference model updates on every clock edge
    // ------------------------------------------------------------

    always @(posedge clk_radio or negedge rst_n) begin

        if (!rst_n) begin

            model_phase = 64'd0;
            model_now = 32'd0;
            model_us_tick = 1'b0;

            model_packet_end_ts = 32'd0;
            model_rx_anchor_ts = 32'd0;
            model_tx_start_ts = 32'd0;

            model_tx_deadline = 32'd0;
            model_rx_open_deadline = 32'd0;
            model_rx_close_deadline = 32'd0;
            model_event_deadline = 32'd0;

            model_tx_pending = 1'b0;
            model_rx_open_pending = 1'b0;
            model_rx_close_pending = 1'b0;
            model_event_pending = 1'b0;

            model_tx_match = 1'b0;
            model_rx_open_match = 1'b0;
            model_rx_close_match = 1'b0;
            model_event_match = 1'b0;

            model_timestamp_now = 32'd0;
            model_tick_next = 1'b0;

        end else begin

            // Default one-cycle pulse outputs
            model_us_tick = 1'b0;

            model_tx_match = 1'b0;
            model_rx_open_match = 1'b0;
            model_rx_close_match = 1'b0;
            model_event_match = 1'b0;

            // Determine whether a 1 us tick occurs on this edge
            model_tick_next =
                (model_phase >= (CLK_FREQ - TICK_INCREMENT));

            // Calculate timestamp including current tick
            if (model_tick_next)
                model_timestamp_now = model_now + 1'b1;
            else
                model_timestamp_now = model_now;

            // Update timebase
            if (model_tick_next) begin
                model_phase =
                    model_phase + TICK_INCREMENT - CLK_FREQ;

                model_now = model_now + 1'b1;
                model_us_tick = 1'b1;
            end else begin
                model_phase = model_phase + TICK_INCREMENT;
            end

            // Timestamp capture
            if (packet_end)
                model_packet_end_ts = model_timestamp_now;

            if (rx_anchor_sync)
                model_rx_anchor_ts = model_timestamp_now;

            if (tx_start)
                model_tx_start_ts = model_timestamp_now;

            // TX deadline channel: disable > load > compare
            if (!tx_deadline_en) begin
                model_tx_pending = 1'b0;
            end else if (tx_deadline_load) begin
                model_tx_deadline = tx_deadline;
                model_tx_pending = 1'b1;
            end else if (model_tx_pending &&
                deadline_reached(model_timestamp_now,
                                 model_tx_deadline)) begin

                model_tx_match = 1'b1;
                model_tx_pending = 1'b0;
            end

            // RX open deadline channel
            if (!rx_open_deadline_en) begin
                model_rx_open_pending = 1'b0;
            end else if (rx_open_deadline_load) begin
                model_rx_open_deadline = rx_open_deadline;
                model_rx_open_pending = 1'b1;
            end else if (model_rx_open_pending &&
                deadline_reached(model_timestamp_now,
                                 model_rx_open_deadline)) begin

                model_rx_open_match = 1'b1;
                model_rx_open_pending = 1'b0;
            end

            // RX close deadline channel
            if (!rx_close_deadline_en) begin
                model_rx_close_pending = 1'b0;
            end else if (rx_close_deadline_load) begin
                model_rx_close_deadline = rx_close_deadline;
                model_rx_close_pending = 1'b1;
            end else if (model_rx_close_pending &&
                deadline_reached(model_timestamp_now,
                                 model_rx_close_deadline)) begin

                model_rx_close_match = 1'b1;
                model_rx_close_pending = 1'b0;
            end

            // Event deadline channel
            if (!event_deadline_en) begin
                model_event_pending = 1'b0;
            end else if (event_deadline_load) begin
                model_event_deadline = event_deadline;
                model_event_pending = 1'b1;
            end else if (model_event_pending &&
                deadline_reached(model_timestamp_now,
                                 model_event_deadline)) begin

                model_event_match = 1'b1;
                model_event_pending = 1'b0;
            end

            // Allow DUT nonblocking assignments to settle
            #1;

            checked_cycles = checked_cycles + 1;

            // Compare timebase
            if (now !== model_now) begin
                $display("ERROR: now mismatch at cycle %0d: DUT=%0d MODEL=%0d",
                         checked_cycles, now, model_now);
                error_count = error_count + 1;
            end

            if (us_tick !== model_us_tick) begin
                $display("ERROR: us_tick mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            // Compare timestamp capture outputs
            if (packet_end_ts !== model_packet_end_ts) begin
                $display("ERROR: packet_end_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_anchor_ts !== model_rx_anchor_ts) begin
                $display("ERROR: rx_anchor_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (tx_start_ts !== model_tx_start_ts) begin
                $display("ERROR: tx_start_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            // Compare deadline match outputs
            if (tx_deadline_match !== model_tx_match) begin
                $display("ERROR: TX deadline match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_open_deadline_match !== model_rx_open_match) begin
                $display("ERROR: RX open match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_close_deadline_match !== model_rx_close_match) begin
                $display("ERROR: RX close match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (event_deadline_match !== model_event_match) begin
                $display("ERROR: event deadline match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

        end
    end

    // ------------------------------------------------------------
    // Initialize all inputs
    // ------------------------------------------------------------

    task initialize_inputs;
        begin
            packet_end = 1'b0;
            rx_anchor_sync = 1'b0;
            tx_start = 1'b0;

            tx_deadline_load = 1'b0;
            tx_deadline_en = 1'b0;
            tx_deadline = 32'd0;

            rx_open_deadline_load = 1'b0;
            rx_open_deadline_en = 1'b0;
            rx_open_deadline = 32'd0;

            rx_close_deadline_load = 1'b0;
            rx_close_deadline_en = 1'b0;
            rx_close_deadline = 32'd0;

            event_deadline_load = 1'b0;
            event_deadline_en = 1'b0;
            event_deadline = 32'd0;
        end
    endtask

    // ------------------------------------------------------------
    // Wait for a number of radio clock cycles
    // ------------------------------------------------------------

    task wait_cycles;
        input integer count;
        integer i;
        begin
            for (i = 0; i < count; i = i + 1) begin
                @(posedge clk_radio);
                #2;
            end
        end
    endtask

    // ------------------------------------------------------------
    // Directed test helper
    // Drive inputs away from active clock edge
    // ------------------------------------------------------------

    task next_cycle;
        begin
            @(posedge clk_radio);
            #2;
        end
    endtask

    // ------------------------------------------------------------
    // Directed tests
    // ------------------------------------------------------------

    initial begin

        checked_cycles = 0;
        error_count = 0;
        random_seed = 32'h13572468;

        initialize_inputs();

        $display("---------------------------------------------");
        $display("BLE FINE TIMER TEST STARTED");
        $display("---------------------------------------------");

        // --------------------------------------------------------
        // TEST 1: Reset
        // --------------------------------------------------------

        $display("\nTEST 1: Reset");

        rst_n = 1'b0;
        wait_cycles(5);

        if (now !== 32'd0)
            error_count = error_count + 1;

        if (us_tick !== 1'b0)
            error_count = error_count + 1;

        rst_n = 1'b1;
        wait_cycles(2);

        // --------------------------------------------------------
        // TEST 2: Check first microsecond tick
        // --------------------------------------------------------

        $display("\nTEST 2: Microsecond tick generation");

        wait_cycles(30);

        // --------------------------------------------------------
        // TEST 3: Capture timestamp strobes
        // --------------------------------------------------------

        $display("\nTEST 3: Timestamp capture");

        @(negedge clk_radio);
        packet_end = 1'b1;
        rx_anchor_sync = 1'b1;
        tx_start = 1'b1;

        next_cycle();

        @(negedge clk_radio);
        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        wait_cycles(5);

        // --------------------------------------------------------
        // TEST 4: TX deadline in the future
        // --------------------------------------------------------

        $display("\nTEST 4: TX deadline");

        @(negedge clk_radio);
        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd5;

        next_cycle();

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;

        wait_cycles(150);

        // --------------------------------------------------------
        // TEST 5: RX open deadline
        // --------------------------------------------------------

        $display("\nTEST 5: RX open deadline");

        @(negedge clk_radio);
        rx_open_deadline_en = 1'b1;
        rx_open_deadline_load = 1'b1;
        rx_open_deadline = now + 32'd4;

        next_cycle();

        @(negedge clk_radio);
        rx_open_deadline_load = 1'b0;

        wait_cycles(120);

        // --------------------------------------------------------
        // TEST 6: RX close deadline
        // --------------------------------------------------------

        $display("\nTEST 6: RX close deadline");

        @(negedge clk_radio);
        rx_close_deadline_en = 1'b1;
        rx_close_deadline_load = 1'b1;
        rx_close_deadline = now + 32'd3;

        next_cycle();

        @(negedge clk_radio);
        rx_close_deadline_load = 1'b0;

        wait_cycles(100);

        // --------------------------------------------------------
        // TEST 7: Event deadline
        // --------------------------------------------------------

        $display("\nTEST 7: Event deadline");

        @(negedge clk_radio);
        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = now + 32'd6;

        next_cycle();

        @(negedge clk_radio);
        event_deadline_load = 1'b0;

        wait_cycles(150);

        // --------------------------------------------------------
        // TEST 8: Load has priority over compare
        // --------------------------------------------------------

        $display("\nTEST 8: Load priority");

        @(negedge clk_radio);
        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now;

        next_cycle();

        // Load a replacement deadline on the next cycle.
        @(negedge clk_radio);
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd4;

        next_cycle();

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;

        wait_cycles(100);

        // --------------------------------------------------------
        // TEST 9: Disable cancels pending deadline
        // --------------------------------------------------------

        $display("\nTEST 9: Disable cancels pending deadline");

        @(negedge clk_radio);
        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd20;

        next_cycle();

        @(negedge clk_radio);
        tx_deadline_load = 1'b0;
        tx_deadline_en = 1'b0;

        next_cycle();

        wait_cycles(100);

        // --------------------------------------------------------
        // TEST 10: Load ignored when disabled
        // --------------------------------------------------------

        $display("\nTEST 10: Load ignored when disabled");

        @(negedge clk_radio);
        rx_open_deadline_en = 1'b0;
        rx_open_deadline_load = 1'b1;
        rx_open_deadline = now;

        next_cycle();

        @(negedge clk_radio);
        rx_open_deadline_load = 1'b0;

        wait_cycles(10);

        // --------------------------------------------------------
        // TEST 11: Timer rollover
        // --------------------------------------------------------

        $display("\nTEST 11: Timer rollover");

        @(negedge clk_radio);

        // Testbench-only initialization of DUT and reference model.
        // This is not synthesizable RTL logic.
        dut.now = 32'hFFFF_FFFE;
        dut.phase_accum = 64'd0;

        model_now = 32'hFFFF_FFFE;
        model_phase = 64'd0;

        @(negedge clk_radio);
        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = 32'd1;

        next_cycle();

        @(negedge clk_radio);
        event_deadline_load = 1'b0;

        wait_cycles(100);

        // --------------------------------------------------------
        // TEST 12: Simultaneous timestamp capture
        // --------------------------------------------------------

        $display("\nTEST 12: Simultaneous timestamp capture");

        @(negedge clk_radio);
        packet_end = 1'b1;
        rx_anchor_sync = 1'b1;
        tx_start = 1'b1;

        next_cycle();

        @(negedge clk_radio);
        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        wait_cycles(5);

        // --------------------------------------------------------
        // TEST 13: Randomized stress testing
        // --------------------------------------------------------

        $display("\nTEST 13: Randomized stress test");

        repeat (RANDOM_TEST_CYCLES) begin

            @(negedge clk_radio);

            // Random timestamp capture requests
            packet_end = (($random(random_seed) & 32'h7) == 0);
            rx_anchor_sync = (($random(random_seed) & 32'hF) == 0);
            tx_start = (($random(random_seed) & 32'h7) == 0);

            // Random TX deadline operations
            tx_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            tx_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                tx_deadline = now +
                              ($random(random_seed) & 32'h1F);
            else
                tx_deadline = now -
                              ($random(random_seed) & 32'h1F);

            // Random RX open deadline operations
            rx_open_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            rx_open_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                rx_open_deadline = now +
                                   ($random(random_seed) & 32'h1F);
            else
                rx_open_deadline = now -
                                   ($random(random_seed) & 32'h1F);

            // Random RX close deadline operations
            rx_close_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            rx_close_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                rx_close_deadline = now +
                                    ($random(random_seed) & 32'h1F);
            else
                rx_close_deadline = now -
                                    ($random(random_seed) & 32'h1F);

            // Random event deadline operations
            event_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            event_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                event_deadline = now +
                                 ($random(random_seed) & 32'h1F);
            else
                event_deadline = now -
                                 ($random(random_seed) & 32'h1F);

        end

        // Stop random inputs
        @(negedge clk_radio);
        initialize_inputs();

        wait_cycles(10);

        // --------------------------------------------------------
        // Final result
        // --------------------------------------------------------

        $display("\n---------------------------------------------");
        $display("BLE FINE TIMER TEST COMPLETED");
        $display("Cycles checked : %0d", checked_cycles);
        $display("Errors         : %0d", error_count);

        if (error_count == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("---------------------------------------------");

        $finish;
    end

endmodule */




module tb_ble_fine_timer;

    parameter integer CLK_FREQ_HZ = 24000000;
    parameter integer RANDOM_TEST_CYCLES = 5000;

    // ============================================================
    // DUT INPUTS
    // ============================================================

    reg clk_radio;
    reg rst_n;

    reg packet_end;
    reg rx_anchor_sync;
    reg tx_start;

    reg tx_deadline_load;
    reg tx_deadline_en;
    reg [31:0] tx_deadline;

    reg rx_open_deadline_load;
    reg rx_open_deadline_en;
    reg [31:0] rx_open_deadline;

    reg rx_close_deadline_load;
    reg rx_close_deadline_en;
    reg [31:0] rx_close_deadline;

    reg event_deadline_load;
    reg event_deadline_en;
    reg [31:0] event_deadline;

    // ============================================================
    // DUT OUTPUTS
    // ============================================================

    wire us_tick;
    wire [31:0] now;

    wire [31:0] packet_end_ts;
    wire [31:0] rx_anchor_ts;
    wire [31:0] tx_start_ts;

    wire tx_deadline_match;
    wire rx_open_deadline_match;
    wire rx_close_deadline_match;
    wire event_deadline_match;

    // ============================================================
    // DUT INSTANCE
    // ============================================================

    ble_fine_timer #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ)
    ) dut (
        .clk_radio(clk_radio),
        .rst_n(rst_n),

        .packet_end(packet_end),
        .rx_anchor_sync(rx_anchor_sync),
        .tx_start(tx_start),

        .tx_deadline_load(tx_deadline_load),
        .tx_deadline_en(tx_deadline_en),
        .tx_deadline(tx_deadline),

        .rx_open_deadline_load(rx_open_deadline_load),
        .rx_open_deadline_en(rx_open_deadline_en),
        .rx_open_deadline(rx_open_deadline),

        .rx_close_deadline_load(rx_close_deadline_load),
        .rx_close_deadline_en(rx_close_deadline_en),
        .rx_close_deadline(rx_close_deadline),

        .event_deadline_load(event_deadline_load),
        .event_deadline_en(event_deadline_en),
        .event_deadline(event_deadline),

        .us_tick(us_tick),
        .now(now),

        .packet_end_ts(packet_end_ts),
        .rx_anchor_ts(rx_anchor_ts),
        .tx_start_ts(tx_start_ts),

        .tx_deadline_match(tx_deadline_match),
        .rx_open_deadline_match(rx_open_deadline_match),
        .rx_close_deadline_match(rx_close_deadline_match),
        .event_deadline_match(event_deadline_match)
    );

    // ============================================================
    // CLOCK GENERATION
    // Supports 24 MHz, 25.5 MHz, etc.
    // ============================================================

    initial begin
        clk_radio = 1'b0;
        forever #(500000000.0 / CLK_FREQ_HZ)
            clk_radio = ~clk_radio;
    end

    // ============================================================
    // REFERENCE MODEL
    // ============================================================

    localparam [63:0] CLK_FREQ = CLK_FREQ_HZ;
    localparam [63:0] TICK_INCREMENT = 64'd1000000;

    reg [63:0] model_phase;
    reg [31:0] model_now;

    reg model_us_tick;

    reg [31:0] model_packet_end_ts;
    reg [31:0] model_rx_anchor_ts;
    reg [31:0] model_tx_start_ts;

    reg [31:0] model_tx_deadline;
    reg [31:0] model_rx_open_deadline;
    reg [31:0] model_rx_close_deadline;
    reg [31:0] model_event_deadline;

    reg model_tx_pending;
    reg model_rx_open_pending;
    reg model_rx_close_pending;
    reg model_event_pending;

    reg model_tx_match;
    reg model_rx_open_match;
    reg model_rx_close_match;
    reg model_event_match;

    reg model_tick_next;
    reg [31:0] model_timestamp_now;

    integer checked_cycles;
    integer error_count;
    integer random_seed;

    // ============================================================
    // DEADLINE COMPARISON FUNCTION
    // ============================================================

    function deadline_reached;
        input [31:0] current_time;
        input [31:0] target_time;

        reg signed [31:0] difference;

        begin
            difference = $signed(current_time - target_time);
            deadline_reached = (difference >= 0);
        end
    endfunction

    // ============================================================
    // REFERENCE MODEL UPDATE
    // ============================================================

    always @(posedge clk_radio or negedge rst_n) begin

        if (!rst_n) begin

            model_phase = 64'd0;
            model_now = 32'd0;
            model_us_tick = 1'b0;

            model_packet_end_ts = 32'd0;
            model_rx_anchor_ts = 32'd0;
            model_tx_start_ts = 32'd0;

            model_tx_deadline = 32'd0;
            model_rx_open_deadline = 32'd0;
            model_rx_close_deadline = 32'd0;
            model_event_deadline = 32'd0;

            model_tx_pending = 1'b0;
            model_rx_open_pending = 1'b0;
            model_rx_close_pending = 1'b0;
            model_event_pending = 1'b0;

            model_tx_match = 1'b0;
            model_rx_open_match = 1'b0;
            model_rx_close_match = 1'b0;
            model_event_match = 1'b0;

            model_timestamp_now = 32'd0;
            model_tick_next = 1'b0;

        end else begin

            // Default pulse outputs
            model_us_tick = 1'b0;

            model_tx_match = 1'b0;
            model_rx_open_match = 1'b0;
            model_rx_close_match = 1'b0;
            model_event_match = 1'b0;

            // Calculate next tick
            model_tick_next =
                (model_phase >= (CLK_FREQ - TICK_INCREMENT));

            // Calculate timestamp including current tick
            if (model_tick_next)
                model_timestamp_now = model_now + 1'b1;
            else
                model_timestamp_now = model_now;

            // Update timebase
            if (model_tick_next) begin

                model_phase =
                    model_phase + TICK_INCREMENT - CLK_FREQ;

                model_now = model_now + 1'b1;
                model_us_tick = 1'b1;

            end else begin

                model_phase = model_phase + TICK_INCREMENT;

            end

            // Timestamp capture
            if (packet_end)
                model_packet_end_ts = model_timestamp_now;

            if (rx_anchor_sync)
                model_rx_anchor_ts = model_timestamp_now;

            if (tx_start)
                model_tx_start_ts = model_timestamp_now;

            // ----------------------------------------------------
            // TX DEADLINE
            // Priority: disable > load > compare
            // ----------------------------------------------------

            if (!tx_deadline_en) begin

                model_tx_pending = 1'b0;

            end else if (tx_deadline_load) begin

                model_tx_deadline = tx_deadline;
                model_tx_pending = 1'b1;

            end else if (model_tx_pending &&
                deadline_reached(model_timestamp_now,
                                 model_tx_deadline)) begin

                model_tx_match = 1'b1;
                model_tx_pending = 1'b0;

            end

            // ----------------------------------------------------
            // RX OPEN DEADLINE
            // ----------------------------------------------------

            if (!rx_open_deadline_en) begin

                model_rx_open_pending = 1'b0;

            end else if (rx_open_deadline_load) begin

                model_rx_open_deadline = rx_open_deadline;
                model_rx_open_pending = 1'b1;

            end else if (model_rx_open_pending &&
                deadline_reached(model_timestamp_now,
                                 model_rx_open_deadline)) begin

                model_rx_open_match = 1'b1;
                model_rx_open_pending = 1'b0;

            end

            // ----------------------------------------------------
            // RX CLOSE DEADLINE
            // ----------------------------------------------------

            if (!rx_close_deadline_en) begin

                model_rx_close_pending = 1'b0;

            end else if (rx_close_deadline_load) begin

                model_rx_close_deadline = rx_close_deadline;
                model_rx_close_pending = 1'b1;

            end else if (model_rx_close_pending &&
                deadline_reached(model_timestamp_now,
                                 model_rx_close_deadline)) begin

                model_rx_close_match = 1'b1;
                model_rx_close_pending = 1'b0;

            end

            // ----------------------------------------------------
            // EVENT DEADLINE
            // ----------------------------------------------------

            if (!event_deadline_en) begin

                model_event_pending = 1'b0;

            end else if (event_deadline_load) begin

                model_event_deadline = event_deadline;
                model_event_pending = 1'b1;

            end else if (model_event_pending &&
                deadline_reached(model_timestamp_now,
                                 model_event_deadline)) begin

                model_event_match = 1'b1;
                model_event_pending = 1'b0;

            end

            // Allow DUT nonblocking assignments to settle
            #1;

            checked_cycles = checked_cycles + 1;

            // ----------------------------------------------------
            // CHECK TIMEBASE
            // ----------------------------------------------------

            if (now !== model_now) begin
                $display("ERROR: now mismatch at cycle %0d: DUT=%0d MODEL=%0d",
                         checked_cycles, now, model_now);
                error_count = error_count + 1;
            end

            if (us_tick !== model_us_tick) begin
                $display("ERROR: us_tick mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            // ----------------------------------------------------
            // CHECK TIMESTAMP OUTPUTS
            // ----------------------------------------------------

            if (packet_end_ts !== model_packet_end_ts) begin
                $display("ERROR: packet_end_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_anchor_ts !== model_rx_anchor_ts) begin
                $display("ERROR: rx_anchor_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (tx_start_ts !== model_tx_start_ts) begin
                $display("ERROR: tx_start_ts mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            // ----------------------------------------------------
            // CHECK DEADLINE MATCH OUTPUTS
            // ----------------------------------------------------

            if (tx_deadline_match !== model_tx_match) begin
                $display("ERROR: TX deadline match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_open_deadline_match !== model_rx_open_match) begin
                $display("ERROR: RX open match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (rx_close_deadline_match !== model_rx_close_match) begin
                $display("ERROR: RX close match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

            if (event_deadline_match !== model_event_match) begin
                $display("ERROR: event deadline match mismatch at cycle %0d",
                         checked_cycles);
                error_count = error_count + 1;
            end

        end
    end

    // ============================================================
    // MATCH PULSE WIDTH MONITOR
    // Every match output must be high for one clock cycle only.
    // ============================================================

    reg prev_tx_match;
    reg prev_rx_open_match;
    reg prev_rx_close_match;
    reg prev_event_match;

    always @(posedge clk_radio or negedge rst_n) begin

        if (!rst_n) begin

            prev_tx_match       <= 1'b0;
            prev_rx_open_match  <= 1'b0;
            prev_rx_close_match <= 1'b0;
            prev_event_match    <= 1'b0;

        end else begin

            #2;

            if (tx_deadline_match && prev_tx_match) begin
                $display("ERROR: TX match pulse wider than one cycle");
                error_count = error_count + 1;
            end

            if (rx_open_deadline_match && prev_rx_open_match) begin
                $display("ERROR: RX open match pulse wider than one cycle");
                error_count = error_count + 1;
            end

            if (rx_close_deadline_match && prev_rx_close_match) begin
                $display("ERROR: RX close match pulse wider than one cycle");
                error_count = error_count + 1;
            end

            if (event_deadline_match && prev_event_match) begin
                $display("ERROR: Event match pulse wider than one cycle");
                error_count = error_count + 1;
            end

            prev_tx_match       = tx_deadline_match;
            prev_rx_open_match  = rx_open_deadline_match;
            prev_rx_close_match = rx_close_deadline_match;
            prev_event_match    = event_deadline_match;

        end
    end

    // ============================================================
    // INITIALIZE INPUTS
    // ============================================================

    task initialize_inputs;
        begin

            packet_end = 1'b0;
            rx_anchor_sync = 1'b0;
            tx_start = 1'b0;

            tx_deadline_load = 1'b0;
            tx_deadline_en = 1'b0;
            tx_deadline = 32'd0;

            rx_open_deadline_load = 1'b0;
            rx_open_deadline_en = 1'b0;
            rx_open_deadline = 32'd0;

            rx_close_deadline_load = 1'b0;
            rx_close_deadline_en = 1'b0;
            rx_close_deadline = 32'd0;

            event_deadline_load = 1'b0;
            event_deadline_en = 1'b0;
            event_deadline = 32'd0;

        end
    endtask

    // ============================================================
    // WAIT TASK
    // ============================================================

    task wait_cycles;
        input integer count;

        integer i;

        begin
            for (i = 0; i < count; i = i + 1) begin
                @(posedge clk_radio);
                #3;
            end
        end
    endtask

    task next_cycle;
        begin
            @(posedge clk_radio);
            #3;
        end
    endtask

    // ============================================================
    // TEST VARIABLES
    // ============================================================

    integer fractional_cycle_count;
    integer fractional_tick_count;
    integer cycle_index;
    integer last_tick_cycle;
    integer tick_gap;

    integer min_tick_cycles;

    reg [31:0] time_before_fractional_test;

    // ============================================================
    // MAIN TEST SEQUENCE
    // ============================================================

    initial begin

        checked_cycles = 0;
        error_count = 0;
        random_seed = 32'h13572468;

        rst_n = 1'b0;

        initialize_inputs();

        $display("--------------------------------------------------");
        $display("BLE FINE TIMER TEST STARTED");
        $display("Clock frequency: %0d Hz", CLK_FREQ_HZ);
        $display("--------------------------------------------------");

        // ========================================================
        // TEST 1: RESET
        // ========================================================

        $display("\nTEST 1: Reset");

        wait_cycles(5);

        if (now !== 32'd0) begin
            $display("ERROR: Timer not reset");
            error_count = error_count + 1;
        end

        if (us_tick !== 1'b0) begin
            $display("ERROR: us_tick not reset");
            error_count = error_count + 1;
        end

        rst_n = 1'b1;

        wait_cycles(2);

        // ========================================================
        // TEST 2: MICROSECOND TICK GENERATION
        // ========================================================

        $display("\nTEST 2: Microsecond tick generation");

        wait_cycles(30);

        // ========================================================
        // TEST 2A: FRACTIONAL TICK ACCURACY
        // ========================================================

        $display("\nTEST 2A: Fractional tick accuracy");

        fractional_cycle_count = 0;
        fractional_tick_count = 0;
        cycle_index = 0;
        last_tick_cycle = -1;
        tick_gap = 0;

        min_tick_cycles = CLK_FREQ_HZ / 1000000;

        time_before_fractional_test = now;

        repeat (CLK_FREQ_HZ / 1000) begin

            @(posedge clk_radio);
            #3;

            cycle_index = cycle_index + 1;
            fractional_cycle_count = fractional_cycle_count + 1;

            if (us_tick) begin

                fractional_tick_count = fractional_tick_count + 1;

                if (last_tick_cycle >= 0) begin

                    tick_gap = cycle_index - last_tick_cycle;

                    if ((tick_gap < min_tick_cycles) ||
                        (tick_gap > (min_tick_cycles + 1))) begin

                        $display("ERROR: Invalid tick interval: %0d cycles",
                                 tick_gap);

                        error_count = error_count + 1;

                    end

                end

                last_tick_cycle = cycle_index;

            end

        end

        if (fractional_tick_count != 1000) begin

            $display("ERROR: Expected 1000 ticks, received %0d",
                     fractional_tick_count);

            error_count = error_count + 1;

        end

        if (now !== (time_before_fractional_test + 32'd1000)) begin

            $display("ERROR: Incorrect elapsed time after fractional test");
            $display("Before=%0d After=%0d",
                     time_before_fractional_test, now);

            error_count = error_count + 1;

        end

        $display("Clock frequency       : %0d Hz", CLK_FREQ_HZ);
        $display("Clock cycles checked  : %0d", fractional_cycle_count);
        $display("Microsecond ticks     : %0d", fractional_tick_count);
        $display("Minimum tick interval : %0d cycles", min_tick_cycles);

        // ========================================================
        // TEST 3: TIMESTAMP CAPTURE
        // ========================================================

        $display("\nTEST 3: Timestamp capture");

        @(negedge clk_radio);

        packet_end = 1'b1;
        rx_anchor_sync = 1'b1;
        tx_start = 1'b1;

        next_cycle();

        @(negedge clk_radio);

        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        wait_cycles(5);

        // ========================================================
        // TEST 4: TX DEADLINE
        // ========================================================

        $display("\nTEST 4: TX deadline");

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd5;

        next_cycle();

        @(negedge clk_radio);

        tx_deadline_load = 1'b0;

        wait_cycles(150);

        // ========================================================
        // TEST 5: RX OPEN DEADLINE
        // ========================================================

        $display("\nTEST 5: RX open deadline");

        @(negedge clk_radio);

        rx_open_deadline_en = 1'b1;
        rx_open_deadline_load = 1'b1;
        rx_open_deadline = now + 32'd4;

        next_cycle();

        @(negedge clk_radio);

        rx_open_deadline_load = 1'b0;

        wait_cycles(120);

        // ========================================================
        // TEST 6: RX CLOSE DEADLINE
        // ========================================================

        $display("\nTEST 6: RX close deadline");

        @(negedge clk_radio);

        rx_close_deadline_en = 1'b1;
        rx_close_deadline_load = 1'b1;
        rx_close_deadline = now + 32'd3;

        next_cycle();

        @(negedge clk_radio);

        rx_close_deadline_load = 1'b0;

        wait_cycles(100);

        // ========================================================
        // TEST 7: EVENT DEADLINE
        // ========================================================

        $display("\nTEST 7: Event deadline");

        @(negedge clk_radio);

        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = now + 32'd6;

        next_cycle();

        @(negedge clk_radio);

        event_deadline_load = 1'b0;

        wait_cycles(150);

        // ========================================================
        // TEST 8: LOAD PRIORITY AND DEADLINE REPLACEMENT
        // ========================================================

        $display("\nTEST 8: Load priority");

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now;

        next_cycle();

        // Load a replacement deadline.
        // Load must win over compare.

        @(negedge clk_radio);

        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd4;

        next_cycle();

        @(negedge clk_radio);

        tx_deadline_load = 1'b0;

        wait_cycles(100);

        // ========================================================
        // TEST 9: DISABLE CANCELS PENDING DEADLINE
        // ========================================================

        $display("\nTEST 9: Disable cancels pending deadline");

        @(negedge clk_radio);

        tx_deadline_en = 1'b1;
        tx_deadline_load = 1'b1;
        tx_deadline = now + 32'd20;

        next_cycle();

        @(negedge clk_radio);

        tx_deadline_load = 1'b0;
        tx_deadline_en = 1'b0;

        next_cycle();

        wait_cycles(100);

        // ========================================================
        // TEST 10: LOAD IGNORED WHEN DISABLED
        // ========================================================

        $display("\nTEST 10: Load ignored when disabled");

        @(negedge clk_radio);

        rx_open_deadline_en = 1'b0;
        rx_open_deadline_load = 1'b1;
        rx_open_deadline = now;

        next_cycle();

        @(negedge clk_radio);

        rx_open_deadline_load = 1'b0;

        wait_cycles(10);

        // ========================================================
        // TEST 10A: SIMULTANEOUS LOAD AND DISABLE
        // ========================================================

        $display("\nTEST 10A: Simultaneous load and disable");

        @(negedge clk_radio);

        tx_deadline_en = 1'b0;
        tx_deadline_load = 1'b1;
        tx_deadline = now;

        next_cycle();

        @(negedge clk_radio);

        tx_deadline_load = 1'b0;
        tx_deadline_en = 1'b1;

        wait_cycles(10);

        if (tx_deadline_match !== 1'b0) begin

            $display("ERROR: TX deadline loaded while disabled");
            error_count = error_count + 1;

        end else begin

            $display("PASS: Disable correctly has priority over load");

        end

        // ========================================================
        // TEST 11: TIMER ROLLOVER
        // ========================================================

        $display("\nTEST 11: Timer rollover");

        @(negedge clk_radio);

        // Testbench-only hierarchical initialization.
        // This does not add logic to synthesizable RTL.

        dut.now = 32'hFFFF_FFFE;
        dut.phase_accum = 64'd0;

        model_now = 32'hFFFF_FFFE;
        model_phase = 64'd0;

        @(negedge clk_radio);

        event_deadline_en = 1'b1;
        event_deadline_load = 1'b1;
        event_deadline = 32'd1;

        next_cycle();

        @(negedge clk_radio);

        event_deadline_load = 1'b0;

        wait_cycles(100);

        // ========================================================
        // TEST 12: SIMULTANEOUS TIMESTAMP CAPTURE
        // ========================================================

        $display("\nTEST 12: Simultaneous timestamp capture");

        @(negedge clk_radio);

        packet_end = 1'b1;
        rx_anchor_sync = 1'b1;
        tx_start = 1'b1;

        next_cycle();

        @(negedge clk_radio);

        packet_end = 1'b0;
        rx_anchor_sync = 1'b0;
        tx_start = 1'b0;

        wait_cycles(5);

        // ========================================================
        // TEST 13: RANDOMIZED STRESS TEST
        // ========================================================

        $display("\nTEST 13: Randomized stress test");

        repeat (RANDOM_TEST_CYCLES) begin

            @(negedge clk_radio);

            // Random timestamp capture requests

            packet_end =
                (($random(random_seed) & 32'h7) == 0);

            rx_anchor_sync =
                (($random(random_seed) & 32'hF) == 0);

            tx_start =
                (($random(random_seed) & 32'h7) == 0);

            // ----------------------------------------------------
            // Random TX deadline
            // ----------------------------------------------------

            tx_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            tx_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                tx_deadline =
                    now + ($random(random_seed) & 32'h1F);
            else
                tx_deadline =
                    now - ($random(random_seed) & 32'h1F);

            // ----------------------------------------------------
            // Random RX open deadline
            // ----------------------------------------------------

            rx_open_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            rx_open_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                rx_open_deadline =
                    now + ($random(random_seed) & 32'h1F);
            else
                rx_open_deadline =
                    now - ($random(random_seed) & 32'h1F);

            // ----------------------------------------------------
            // Random RX close deadline
            // ----------------------------------------------------

            rx_close_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            rx_close_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                rx_close_deadline =
                    now + ($random(random_seed) & 32'h1F);
            else
                rx_close_deadline =
                    now - ($random(random_seed) & 32'h1F);

            // ----------------------------------------------------
            // Random event deadline
            // ----------------------------------------------------

            event_deadline_en =
                (($random(random_seed) & 32'hF) != 0);

            event_deadline_load =
                (($random(random_seed) & 32'h7) == 0);

            if (($random(random_seed) & 32'h1) == 0)
                event_deadline =
                    now + ($random(random_seed) & 32'h1F);
            else
                event_deadline =
                    now - ($random(random_seed) & 32'h1F);

        end

        // Stop random inputs

        @(negedge clk_radio);

        initialize_inputs();

        wait_cycles(10);

        // ========================================================
        // FINAL RESULT
        // ========================================================

        $display("\n--------------------------------------------------");
        $display("BLE FINE TIMER TEST COMPLETED");
        $display("Clock frequency : %0d Hz", CLK_FREQ_HZ);
        $display("Cycles checked : %0d", checked_cycles);
        $display("Errors         : %0d", error_count);

        if (error_count == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("--------------------------------------------------");

        $finish;

    end

endmodule



