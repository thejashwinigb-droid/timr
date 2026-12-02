
/*module tb_tim_anchor_tracker;

    reg clk;
    reg rst_n;

    reg role_central;
    reg [31:0] now;

    reg rx_anchor_sync;
    reg [31:0] rx_anchor_timestamp;

    reg tx_start;
    reg [31:0] tx_start_timestamp;

    reg [31:0] conn_interval;

    reg new_anchor_valid;
    reg [31:0] new_anchor_time;

    reg event_slot_tick;

    wire [31:0] anchor_time;
    wire [31:0] last_sync_time;
    wire [31:0] next_anchor_time;
    wire [31:0] elapsed_since_sync;
    wire anchor_valid;

    integer errors;
    integer tests;
    integer i;
    integer random_value;

    reg [31:0] expected_anchor;
    reg [31:0] expected_sync;
    reg expected_valid;

    tim_anchor_tracker dut (
        .clk(clk),
        .rst_n(rst_n),

        .role_central(role_central),
        .now(now),

        .rx_anchor_sync(rx_anchor_sync),
        .rx_anchor_timestamp(rx_anchor_timestamp),

        .tx_start(tx_start),
        .tx_start_timestamp(tx_start_timestamp),

        .conn_interval(conn_interval),

        .new_anchor_valid(new_anchor_valid),
        .new_anchor_time(new_anchor_time),

        .event_slot_tick(event_slot_tick),

        .anchor_time(anchor_time),
        .last_sync_time(last_sync_time),
        .next_anchor_time(next_anchor_time),
        .elapsed_since_sync(elapsed_since_sync),
        .anchor_valid(anchor_valid)
    );

    // 100 MHz test clock
    always #5 clk = ~clk;

    // --------------------------------------------------------
    // CHECK TASKS
    // --------------------------------------------------------

    task check_value;
        input [31:0] actual;
        input [31:0] expected;
        input [255:0] message;
        begin
            tests = tests + 1;

            if (actual !== expected) begin
                errors = errors + 1;
                $display("FAIL: %0s", message);
                $display("      Expected = %0d (0x%08h)",
                         expected, expected);
                $display("      Actual   = %0d (0x%08h)",
                         actual, actual);
            end
            else begin
                $display("PASS: %0s", message);
            end
        end
    endtask

    task check_bit;
        input actual;
        input expected;
        input [255:0] message;
        begin
            tests = tests + 1;

            if (actual !== expected) begin
                errors = errors + 1;
                $display("FAIL: %0s", message);
                $display("      Expected = %b Actual = %b",
                         expected, actual);
            end
            else begin
                $display("PASS: %0s", message);
            end
        end
    endtask

    // --------------------------------------------------------
    // CLOCKED INPUT TASKS
    // --------------------------------------------------------

    task wait_cycles;
        input integer count;
        integer k;
        begin
            for (k = 0; k < count; k = k + 1) begin
                @(posedge clk);
                #1;
            end
        end
    endtask

    task pulse_event;
        begin
            @(negedge clk);
            event_slot_tick = 1'b1;

            @(negedge clk);
            event_slot_tick = 1'b0;

            #1;
        end
    endtask

    task pulse_rx_sync;
        input [31:0] timestamp;
        begin
            @(negedge clk);
            rx_anchor_timestamp = timestamp;
            rx_anchor_sync = 1'b1;

            @(negedge clk);
            rx_anchor_sync = 1'b0;

            #1;
        end
    endtask

    task pulse_tx;
        input [31:0] timestamp;
        begin
            @(negedge clk);
            tx_start_timestamp = timestamp;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

            #1;
        end
    endtask

    task load_new_anchor;
        input [31:0] timestamp;
        begin
            @(negedge clk);
            new_anchor_time = timestamp;
            new_anchor_valid = 1'b1;

            @(negedge clk);
            new_anchor_valid = 1'b0;

            #1;
        end
    endtask

    // --------------------------------------------------------
    // TEST INITIALIZATION
    // --------------------------------------------------------

    initial begin

        clk = 1'b0;
        rst_n = 1'b0;

        role_central = 1'b0;
        now = 32'd0;

        rx_anchor_sync = 1'b0;
        rx_anchor_timestamp = 32'd0;

        tx_start = 1'b0;
        tx_start_timestamp = 32'd0;

        conn_interval = 32'd30000;

        new_anchor_valid = 1'b0;
        new_anchor_time = 32'd0;

        event_slot_tick = 1'b0;

        errors = 0;
        tests = 0;

        expected_anchor = 32'd0;
        expected_sync = 32'd0;
        expected_valid = 1'b0;

        $display("");
        $display("----------------------------------------");
        $display("M3 TIM ANCHOR TRACKER TESTBENCH");
        $display("----------------------------------------");

        // ----------------------------------------------------
        // TEST 1: RESET
        // ----------------------------------------------------

        $display("");
        $display("TEST 1: Reset");

        wait_cycles(2);

        rst_n = 1'b1;
        wait_cycles(2);

        check_value(anchor_time, 32'd0,
                    "Reset anchor time");

        check_value(last_sync_time, 32'd0,
                    "Reset last sync time");

        check_bit(anchor_valid, 1'b0,
                  "Anchor invalid after reset");

        // ----------------------------------------------------
        // TEST 2: PERIPHERAL INITIAL SYNCHRONIZATION
        // ----------------------------------------------------

        $display("");
        $display("TEST 2: Peripheral initial synchronization");

        role_central = 1'b0;

        pulse_rx_sync(32'd15000);

        check_value(anchor_time, 32'd15000,
                    "Peripheral captures RX anchor");

        check_value(last_sync_time, 32'd15000,
                    "Peripheral updates last sync");

        check_bit(anchor_valid, 1'b1,
                  "Peripheral anchor becomes valid");

        check_value(next_anchor_time, 32'd45000,
                    "Next anchor calculation");

        // ----------------------------------------------------
        // TEST 3: PERIPHERAL NEXT EVENT
        // ----------------------------------------------------

        $display("");
        $display("TEST 3: Peripheral predicted anchor");

        pulse_event();

        check_value(anchor_time, 32'd45000,
                    "Anchor advances by connection interval");

        check_value(last_sync_time, 32'd15000,
                    "Last sync unchanged before RX");

        // ----------------------------------------------------
        // TEST 4: PERIPHERAL RESYNCHRONIZATION
        // ----------------------------------------------------

        $display("");
        $display("TEST 4: Peripheral resynchronization");

        pulse_rx_sync(32'd45020);

        check_value(anchor_time, 32'd45020,
                    "Anchor corrected from received packet");

        check_value(last_sync_time, 32'd45020,
                    "Last sync updated from received packet");

        check_value(next_anchor_time, 32'd75020,
                    "Next anchor uses corrected anchor");

        // ----------------------------------------------------
        // TEST 5: MISSED PERIPHERAL EVENT
        // ----------------------------------------------------

        $display("");
        $display("TEST 5: Missed Peripheral event");

        pulse_event();

        check_value(anchor_time, 32'd75020,
                    "Predicted anchor advances after missed event");

        check_value(last_sync_time, 32'd45020,
                    "Last sync unchanged after missed event");

        check_value(elapsed_since_sync, 32'd0,
                    "Elapsed time when now equals last sync");

        // ----------------------------------------------------
        // TEST 6: MULTIPLE MISSED EVENTS
        // ----------------------------------------------------

        $display("");
        $display("TEST 6: Multiple missed events");

        pulse_event();
        pulse_event();

        check_value(anchor_time, 32'd135020,
                    "Two more missed events advance anchor");

        check_value(last_sync_time, 32'd45020,
                    "Last sync remains unchanged");

        // ----------------------------------------------------
        // TEST 7: ONLY FIRST RX SYNC PER EVENT
        // ----------------------------------------------------

        $display("");
        $display("TEST 7: First RX synchronization wins");

        pulse_rx_sync(32'd135030);

        check_value(anchor_time, 32'd135030,
                    "First RX sync updates anchor");

        check_value(last_sync_time, 32'd135030,
                    "First RX sync updates last sync");

        pulse_rx_sync(32'd135050);

        check_value(anchor_time, 32'd135030,
                    "Second RX sync ignored in same event");

        check_value(last_sync_time, 32'd135030,
                    "Second RX sync does not change last sync");

        // ----------------------------------------------------
        // TEST 8: SIMULTANEOUS EVENT AND RX SYNC
        // ----------------------------------------------------

        $display("");
        $display("TEST 8: Simultaneous event and RX sync");

        @(negedge clk);
        event_slot_tick = 1'b1;
        rx_anchor_sync = 1'b1;
        rx_anchor_timestamp = 32'd165040;

        @(negedge clk);
        event_slot_tick = 1'b0;
        rx_anchor_sync = 1'b0;

        #1;

        check_value(anchor_time, 32'd165040,
                    "RX timestamp wins over nominal prediction");

        check_value(last_sync_time, 32'd165040,
                    "Simultaneous RX sync updates last sync");

        // ----------------------------------------------------
        // TEST 9: NEW ANCHOR FROM M10/M11
        // ----------------------------------------------------

        $display("");
        $display("TEST 9: New anchor load");

        load_new_anchor(32'd200000);

        check_value(anchor_time, 32'd200000,
                    "New anchor loaded");

        check_value(last_sync_time, 32'd165040,
                    "New anchor alone does not fake RX sync");

        check_value(next_anchor_time, 32'd230000,
                    "Next anchor after new anchor");

        // ----------------------------------------------------
        // TEST 10: CENTRAL FIRST TRANSMISSION
        // ----------------------------------------------------

        $display("");
        $display("TEST 10: Central first transmission");

        // Reset and configure Central role
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b1;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        load_new_anchor(32'd100000);

        pulse_event();

        check_value(anchor_time, 32'd130000,
                    "Central predicted anchor advances");

        pulse_tx(32'd130010);

        check_value(anchor_time, 32'd130010,
                    "Central anchor uses first TX timestamp");

        // ----------------------------------------------------
        // TEST 11: CENTRAL DUPLICATE TX
        // ----------------------------------------------------

        $display("");
        $display("TEST 11: Central duplicate transmission");

        pulse_tx(32'd130100);

        check_value(anchor_time, 32'd130010,
                    "Second TX ignored in same event");

        // ----------------------------------------------------
        // TEST 12: CENTRAL NEXT EVENT
        // ----------------------------------------------------

        $display("");
        $display("TEST 12: Central next event");

        pulse_event();

        check_value(anchor_time, 32'd160010,
                    "Central next predicted anchor");

        pulse_tx(32'd160015);

        check_value(anchor_time, 32'd160015,
                    "Central first TX corrects predicted anchor");

        // ----------------------------------------------------
        // TEST 13: CENTRAL TX AT EVENT TICK
        // ----------------------------------------------------

        $display("");
        $display("TEST 13: Simultaneous event tick and TX");

        @(negedge clk);
        event_slot_tick = 1'b1;
        tx_start = 1'b1;
        tx_start_timestamp = 32'd190025;

        @(negedge clk);
        event_slot_tick = 1'b0;
        tx_start = 1'b0;

        #1;

        check_value(anchor_time, 32'd190025,
                    "TX timestamp wins over nominal prediction");

        // ----------------------------------------------------
        // TEST 14: TIMER ROLLOVER
        // ----------------------------------------------------

        $display("");
        $display("TEST 14: 32-bit timer rollover");

        // Reinitialize Peripheral
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b0;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        load_new_anchor(32'hFFFFFFF0);

        pulse_rx_sync(32'hFFFFFFF0);

        now = 32'h00000010;

        #1;

        check_value(elapsed_since_sync, 32'd32,
                    "Elapsed time supports timer rollover");

        pulse_event();

        check_value(anchor_time, 32'h00007430,
                    "Anchor addition wraps at 32 bits");

        // ----------------------------------------------------
        // TEST 15: RANDOMIZED PERIPHERAL STRESS
        // ----------------------------------------------------

        $display("");
        $display("TEST 15: Randomized Peripheral stress");

        // Use a fresh deterministic starting point
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b0;
        conn_interval = 32'd30000;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        load_new_anchor(32'd100000);

        expected_anchor = 32'd100000;
        expected_sync = 32'd0;
        expected_valid = 1'b1;

        // The new anchor is a prediction, not an RX sync.
        // last_sync_time remains zero until qualified RX.

        for (i = 0; i < 100; i = i + 1) begin

            random_value = $random;

            // Start a new event slot
            pulse_event();

            expected_anchor =
                expected_anchor + conn_interval;

            // Randomly decide whether a qualified packet arrives.
            if ((random_value & 32'h00000003) != 0) begin

                random_value = $random;

                // Apply small positive or negative timing error
                // to the predicted anchor.
                if (random_value & 32'h00000001)
                    expected_anchor =
                        expected_anchor + 32'd3;
                else
                    expected_anchor =
                        expected_anchor - 32'd2;

                pulse_rx_sync(expected_anchor);

                expected_sync = expected_anchor;

            end

            check_value(anchor_time, expected_anchor,
                        "Random Peripheral anchor");

            check_value(last_sync_time, expected_sync,
                        "Random Peripheral last sync");

            check_value(next_anchor_time,
                        expected_anchor + conn_interval,
                        "Random next anchor");
        end

        // ----------------------------------------------------
        // TEST SUMMARY
        // ----------------------------------------------------

        $display("");
        $display("----------------------------------------");
        $display("M3 TIM ANCHOR TRACKER TEST COMPLETED");
        $display("Tests checked : %0d", tests);
        $display("Errors        : %0d", errors);

        if (errors == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("----------------------------------------");

        $finish;

    end

endmodule */




/*module tb_tim_anchor_tracker;

    // ============================================================
    // TESTBENCH PARAMETERS
    // ============================================================

    parameter integer RANDOM_EVENTS = 100;

    // ============================================================
    // INPUT SIGNALS
    // ============================================================

    reg clk;
    reg rst_n;

    reg role_central;
    reg [31:0] now;

    reg rx_anchor_sync;
    reg [31:0] rx_anchor_timestamp;

    reg tx_start;
    reg [31:0] tx_start_timestamp;

    reg [31:0] conn_interval;

    reg new_anchor_valid;
    reg [31:0] new_anchor_time;

    reg event_slot_tick;

    // ============================================================
    // OUTPUT SIGNALS
    // ============================================================

    wire [31:0] anchor_time;
    wire [31:0] last_sync_time;
    wire [31:0] next_anchor_time;
    wire [31:0] elapsed_since_sync;
    wire anchor_valid;

    // ============================================================
    // TEST VARIABLES
    // ============================================================

    integer errors;
    integer tests;
    integer i;
    integer random_value;

    reg [31:0] expected_anchor;
    reg [31:0] expected_sync;

    // ============================================================
    // DUT INSTANTIATION
    // ============================================================

    tim_anchor_tracker dut (
        .clk(clk),
        .rst_n(rst_n),

        .role_central(role_central),
        .now(now),

        .rx_anchor_sync(rx_anchor_sync),
        .rx_anchor_timestamp(rx_anchor_timestamp),

        .tx_start(tx_start),
        .tx_start_timestamp(tx_start_timestamp),

        .conn_interval(conn_interval),

        .new_anchor_valid(new_anchor_valid),
        .new_anchor_time(new_anchor_time),

        .event_slot_tick(event_slot_tick),

        .anchor_time(anchor_time),
        .last_sync_time(last_sync_time),
        .next_anchor_time(next_anchor_time),
        .elapsed_since_sync(elapsed_since_sync),
        .anchor_valid(anchor_valid)
    );

    // ============================================================
    // CLOCK GENERATION
    // ============================================================

    always #5 clk = ~clk;

    // ============================================================
    // CHECK VALUE TASK
    // ============================================================

    task check_value;

        input [31:0] actual;
        input [31:0] expected;
        input [255:0] message;

        begin

            tests = tests + 1;

            if (actual !== expected) begin

                errors = errors + 1;

                $display("FAIL: %0s", message);

                $display("      Expected = %0d (0x%08h)",
                         expected, expected);

                $display("      Actual   = %0d (0x%08h)",
                         actual, actual);

            end

            else begin

                $display("PASS: %0s", message);

            end

        end

    endtask

    // ============================================================
    // CHECK BIT TASK
    // ============================================================

    task check_bit;

        input actual;
        input expected;
        input [255:0] message;

        begin

            tests = tests + 1;

            if (actual !== expected) begin

                errors = errors + 1;

                $display("FAIL: %0s", message);

                $display("      Expected = %b Actual = %b",
                         expected, actual);

            end

            else begin

                $display("PASS: %0s", message);

            end

        end

    endtask

    // ============================================================
    // WAIT TASK
    // ============================================================

    task wait_cycles;

        input integer count;

        integer k;

        begin

            for (k = 0; k < count; k = k + 1) begin

                @(posedge clk);
                #1;

            end

        end

    endtask

    // ============================================================
    // EVENT SLOT PULSE
    // ============================================================

    task pulse_event;

        begin

            @(negedge clk);
            event_slot_tick = 1'b1;

            @(negedge clk);
            event_slot_tick = 1'b0;

            #1;

        end

    endtask

    // ============================================================
    // RX SYNCHRONIZATION PULSE
    // ============================================================

    task pulse_rx_sync;

        input [31:0] timestamp;

        begin

            @(negedge clk);

            rx_anchor_timestamp = timestamp;
            rx_anchor_sync = 1'b1;

            @(negedge clk);

            rx_anchor_sync = 1'b0;

            #1;

        end

    endtask

    // ============================================================
    // CENTRAL TX PULSE
    // ============================================================

    task pulse_tx;

        input [31:0] timestamp;

        begin

            @(negedge clk);

            tx_start_timestamp = timestamp;
            tx_start = 1'b1;

            @(negedge clk);

            tx_start = 1'b0;

            #1;

        end

    endtask

    // ============================================================
    // NEW ANCHOR LOAD
    // ============================================================

    task load_new_anchor;

        input [31:0] timestamp;

        begin

            @(negedge clk);

            new_anchor_time = timestamp;
            new_anchor_valid = 1'b1;

            @(negedge clk);

            new_anchor_valid = 1'b0;

            #1;

        end

    endtask

    // ============================================================
    // INITIALIZATION TASK
    // ============================================================

    task initialize_inputs;

        begin

            role_central = 1'b0;
            now = 32'd0;

            rx_anchor_sync = 1'b0;
            rx_anchor_timestamp = 32'd0;

            tx_start = 1'b0;
            tx_start_timestamp = 32'd0;

            conn_interval = 32'd30000;

            new_anchor_valid = 1'b0;
            new_anchor_time = 32'd0;

            event_slot_tick = 1'b0;

        end

    endtask

    // ============================================================
    // MAIN TEST SEQUENCE
    // ============================================================

    initial begin

        clk = 1'b0;
        rst_n = 1'b0;

        errors = 0;
        tests = 0;

        expected_anchor = 32'd0;
        expected_sync = 32'd0;

        initialize_inputs();

        $display("");
        $display("================================================");
        $display("       M3 TIM ANCHOR TRACKER TESTBENCH");
        $display("================================================");

        // ========================================================
        // TEST 1: RESET
        // ========================================================

        $display("");
        $display("TEST 1: Reset");

        wait_cycles(3);

        check_value(anchor_time, 32'd0,
                    "Reset anchor time");

        check_value(last_sync_time, 32'd0,
                    "Reset last sync time");

        check_bit(anchor_valid, 1'b0,
                  "Anchor invalid after reset");

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        // ========================================================
        // TEST 2: PERIPHERAL INITIAL SYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 2: Peripheral initial synchronization");

        role_central = 1'b0;

        pulse_rx_sync(32'd15000);

        check_value(anchor_time, 32'd15000,
                    "Peripheral captures RX anchor");

        check_value(last_sync_time, 32'd15000,
                    "Peripheral updates last sync");

        check_bit(anchor_valid, 1'b1,
                  "Peripheral anchor becomes valid");

        check_value(next_anchor_time, 32'd45000,
                    "Next anchor calculation");

        // ========================================================
        // TEST 3: PERIPHERAL NEXT EVENT
        // ========================================================

        $display("");
        $display("TEST 3: Peripheral predicted anchor");

        pulse_event();

        check_value(anchor_time, 32'd45000,
                    "Anchor advances by connection interval");

        check_value(last_sync_time, 32'd15000,
                    "Last sync unchanged before RX");

        // ========================================================
        // TEST 4: PERIPHERAL RESYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 4: Peripheral resynchronization");

        pulse_rx_sync(32'd45020);

        check_value(anchor_time, 32'd45020,
                    "Anchor corrected from received packet");

        check_value(last_sync_time, 32'd45020,
                    "Last sync updated from received packet");

        check_value(next_anchor_time, 32'd75020,
                    "Next anchor uses corrected anchor");

        // ========================================================
        // TEST 5: MISSED PERIPHERAL EVENT
        // ========================================================

        $display("");
        $display("TEST 5: Missed Peripheral event");

        pulse_event();

        check_value(anchor_time, 32'd75020,
                    "Anchor advances after missed event");

        check_value(last_sync_time, 32'd45020,
                    "Last sync unchanged after missed event");

        // Corrected: now must equal last_sync_time for zero elapsed.
        now = 32'd45020;

        #1;

        check_value(elapsed_since_sync, 32'd0,
                    "Elapsed time when now equals last sync");

        // Also test non-zero elapsed time.
        now = 32'd75020;

        #1;

        check_value(elapsed_since_sync, 32'd30000,
                    "Elapsed time after one connection interval");

        // ========================================================
        // TEST 6: MULTIPLE MISSED EVENTS
        // ========================================================

        $display("");
        $display("TEST 6: Multiple missed events");

        pulse_event();
        pulse_event();

        check_value(anchor_time, 32'd135020,
                    "Multiple missed events advance anchor");

        check_value(last_sync_time, 32'd45020,
                    "Last sync remains unchanged");

        // ========================================================
        // TEST 7: FIRST RX SYNCHRONIZATION WINS
        // ========================================================

        $display("");
        $display("TEST 7: First RX synchronization wins");

        pulse_rx_sync(32'd135030);

        check_value(anchor_time, 32'd135030,
                    "First RX sync updates anchor");

        check_value(last_sync_time, 32'd135030,
                    "First RX sync updates last sync");

        // Second synchronization in the same event.
        pulse_rx_sync(32'd135050);

        check_value(anchor_time, 32'd135030,
                    "Second RX sync ignored in same event");

        check_value(last_sync_time, 32'd135030,
                    "Second RX sync does not change last sync");

        // ========================================================
        // TEST 8: SIMULTANEOUS EVENT AND RX SYNC
        // ========================================================

        $display("");
        $display("TEST 8: Simultaneous event tick and RX sync");

        @(negedge clk);

        event_slot_tick = 1'b1;

        rx_anchor_sync = 1'b1;
        rx_anchor_timestamp = 32'd165040;

        @(negedge clk);

        event_slot_tick = 1'b0;
        rx_anchor_sync = 1'b0;

        #1;

        check_value(anchor_time, 32'd165040,
                    "RX timestamp wins over nominal prediction");

        check_value(last_sync_time, 32'd165040,
                    "Simultaneous RX sync updates last sync");

        // ========================================================
        // TEST 9: NEW ANCHOR FROM M10/M11
        // ========================================================

        $display("");
        $display("TEST 9: New anchor load");

        load_new_anchor(32'd200000);

        check_value(anchor_time, 32'd200000,
                    "New anchor loaded");

        check_value(last_sync_time, 32'd165040,
                    "New anchor alone does not fake RX sync");

        check_value(next_anchor_time, 32'd230000,
                    "Next anchor after new anchor");

        // ========================================================
        // TEST 10: CENTRAL FIRST TRANSMISSION
        // ========================================================

        $display("");
        $display("TEST 10: Central first transmission");

        // Reset the DUT before changing its role.
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b1;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        load_new_anchor(32'd100000);

        pulse_event();

        check_value(anchor_time, 32'd130000,
                    "Central predicted anchor advances");

        pulse_tx(32'd130010);

        check_value(anchor_time, 32'd130010,
                    "Central first TX corrects predicted anchor");

        check_bit(anchor_valid, 1'b1,
                  "Central anchor remains valid");

        // ========================================================
        // TEST 11: CENTRAL DUPLICATE TX
        // ========================================================

        $display("");
        $display("TEST 11: Central duplicate transmission");

        pulse_tx(32'd130100);

        check_value(anchor_time, 32'd130010,
                    "Second TX ignored in same event");

        // ========================================================
        // TEST 12: CENTRAL NEXT EVENT
        // ========================================================

        $display("");
        $display("TEST 12: Central next event");

        pulse_event();

        check_value(anchor_time, 32'd160010,
                    "Central next predicted anchor");

        pulse_tx(32'd160015);

        check_value(anchor_time, 32'd160015,
                    "Central first TX corrects predicted anchor");

        // ========================================================
        // TEST 13: SIMULTANEOUS EVENT TICK AND TX
        // ========================================================

        $display("");
        $display("TEST 13: Simultaneous event tick and TX");

        @(negedge clk);

        event_slot_tick = 1'b1;
        tx_start = 1'b1;
        tx_start_timestamp = 32'd190025;

        @(negedge clk);

        event_slot_tick = 1'b0;
        tx_start = 1'b0;

        #1;

        check_value(anchor_time, 32'd190025,
                    "TX timestamp wins over nominal prediction");

        // ========================================================
        // TEST 14: 32-BIT TIMER ROLLOVER
        // ========================================================

        $display("");
        $display("TEST 14: 32-bit timer rollover");

        // Reset and switch back to Peripheral.
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b0;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        // Load initial anchor near maximum 32-bit value.
        load_new_anchor(32'hFFFFFFF0);

        // Establish actual Peripheral synchronization.
        pulse_rx_sync(32'hFFFFFFF0);

        // now has wrapped around.
        now = 32'h00000010;

        #1;

        check_value(elapsed_since_sync, 32'd32,
                    "Elapsed time supports timer rollover");

        // Advance one event.
        pulse_event();

        // FFFFFFF0 + 30000 = 00007520 (32-bit result).
        check_value(anchor_time, 32'h00007520,
                    "Anchor addition wraps at 32 bits");

        check_value(next_anchor_time, 32'h0000EA50,
                    "Next anchor after rollover");

        // ========================================================
        // TEST 15: RANDOMIZED PERIPHERAL STRESS
        // ========================================================

        $display("");
        $display("TEST 15: Randomized Peripheral stress");

        // Reset for a clean randomized test.
        @(negedge clk);
        rst_n = 1'b0;

        wait_cycles(2);

        role_central = 1'b0;
        conn_interval = 32'd30000;

        now = 32'd0;

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        // Load initial predicted anchor.
        load_new_anchor(32'd100000);

        expected_anchor = 32'd100000;
        expected_sync = 32'd0;

        // Run randomized connection events.
        for (i = 0; i < RANDOM_EVENTS; i = i + 1) begin

            random_value = $random;

            // --------------------------------------------
            // Start next event
            // --------------------------------------------

            pulse_event();

            expected_anchor =
                expected_anchor + conn_interval;

            // --------------------------------------------
            // Random synchronization decision
            // --------------------------------------------

            if ((random_value & 32'h00000003) != 0) begin

                random_value = $random;

                // Add a small timing correction.
                if (random_value & 32'h00000001)
                    expected_anchor =
                        expected_anchor + 32'd3;
                else
                    expected_anchor =
                        expected_anchor - 32'd2;

                pulse_rx_sync(expected_anchor);

                expected_sync = expected_anchor;

            end

            // --------------------------------------------
            // Check current anchor
            // --------------------------------------------

            check_value(anchor_time, expected_anchor,
                        "Random Peripheral anchor");

            check_value(last_sync_time, expected_sync,
                        "Random Peripheral last sync");

            check_value(next_anchor_time,
                        expected_anchor + conn_interval,
                        "Random next anchor");

        end

        // ========================================================
        // FINAL RESULT
        // ========================================================

        $display("");
        $display("================================================");
        $display("       M3 TIM ANCHOR TRACKER TEST COMPLETED");
        $display("================================================");

        $display("Total checks : %0d", tests);
        $display("Errors       : %0d", errors);

        if (errors == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("================================================");

        $finish;

    end

endmodule */



module tb_tim_anchor_tracker;

    parameter integer RANDOM_EVENTS = 100;

    // ============================================================
    // INPUTS
    // ============================================================

    reg clk;
    reg rst_n;

    reg role_central;
    reg [31:0] now;

    reg rx_anchor_sync;
    reg [31:0] rx_anchor_timestamp;

    reg tx_start;
    reg [31:0] tx_start_timestamp;

    reg [31:0] conn_interval;

    reg new_anchor_valid;
    reg [31:0] new_anchor_time;

    reg event_slot_tick;

    // ============================================================
    // OUTPUTS
    // ============================================================

    wire [31:0] anchor_time;
    wire [31:0] last_sync_time;
    wire [31:0] next_anchor_time;
    wire [31:0] elapsed_since_sync;
    wire anchor_valid;

    // ============================================================
    // TEST VARIABLES
    // ============================================================

    integer errors;
    integer tests;
    integer i;
    integer random_value;

    reg [31:0] expected_anchor;
    reg [31:0] expected_sync;
    reg [31:0] random_timestamp;

    // ============================================================
    // DUT
    // ============================================================

    tim_anchor_tracker dut (
        .clk(clk),
        .rst_n(rst_n),

        .role_central(role_central),
        .now(now),

        .rx_anchor_sync(rx_anchor_sync),
        .rx_anchor_timestamp(rx_anchor_timestamp),

        .tx_start(tx_start),
        .tx_start_timestamp(tx_start_timestamp),

        .conn_interval(conn_interval),

        .new_anchor_valid(new_anchor_valid),
        .new_anchor_time(new_anchor_time),

        .event_slot_tick(event_slot_tick),

        .anchor_time(anchor_time),
        .last_sync_time(last_sync_time),
        .next_anchor_time(next_anchor_time),
        .elapsed_since_sync(elapsed_since_sync),
        .anchor_valid(anchor_valid)
    );

    // ============================================================
    // CLOCK: 100 MHz TESTBENCH CLOCK
    // ============================================================

    always #5 clk = ~clk;

    // ============================================================
    // CHECK VALUE
    // ============================================================

    task check_value;
        input [31:0] actual;
        input [31:0] expected;
        input [255:0] message;

        begin
            tests = tests + 1;

            if (actual !== expected) begin
                errors = errors + 1;

                $display("FAIL: %0s", message);
                $display("      Expected = %0d (0x%08h)",
                         expected, expected);
                $display("      Actual   = %0d (0x%08h)",
                         actual, actual);
            end
            else begin
                $display("PASS: %0s", message);
            end
        end
    endtask

    // ============================================================
    // CHECK BIT
    // ============================================================

    task check_bit;
        input actual;
        input expected;
        input [255:0] message;

        begin
            tests = tests + 1;

            if (actual !== expected) begin
                errors = errors + 1;

                $display("FAIL: %0s", message);
                $display("      Expected = %b Actual = %b",
                         expected, actual);
            end
            else begin
                $display("PASS: %0s", message);
            end
        end
    endtask

    // ============================================================
    // WAIT CYCLES
    // ============================================================

    task wait_cycles;
        input integer count;
        integer k;

        begin
            for (k = 0; k < count; k = k + 1) begin
                @(posedge clk);
                #1;
            end
        end
    endtask

    // ============================================================
    // RESET DUT
    // ============================================================

    task reset_dut;
        input role_value;

        begin
            @(negedge clk);

            rst_n = 1'b0;

            event_slot_tick = 1'b0;
            rx_anchor_sync = 1'b0;
            tx_start = 1'b0;
            new_anchor_valid = 1'b0;

            role_central = role_value;

            wait_cycles(2);

            @(negedge clk);
            rst_n = 1'b1;

            wait_cycles(2);
        end
    endtask

    // ============================================================
    // EVENT PULSE
    // ============================================================

    task pulse_event;
        begin
            @(negedge clk);
            event_slot_tick = 1'b1;

            @(negedge clk);
            event_slot_tick = 1'b0;

            #1;
        end
    endtask

    // ============================================================
    // RX SYNCHRONIZATION PULSE
    // ============================================================

    task pulse_rx_sync;
        input [31:0] timestamp;

        begin
            @(negedge clk);

            rx_anchor_timestamp = timestamp;
            rx_anchor_sync = 1'b1;

            @(negedge clk);
            rx_anchor_sync = 1'b0;

            #1;
        end
    endtask

    // ============================================================
    // CENTRAL TX PULSE
    // ============================================================

    task pulse_tx;
        input [31:0] timestamp;

        begin
            @(negedge clk);

            tx_start_timestamp = timestamp;
            tx_start = 1'b1;

            @(negedge clk);
            tx_start = 1'b0;

            #1;
        end
    endtask

    // ============================================================
    // NEW ANCHOR LOAD
    // ============================================================

    task load_new_anchor;
        input [31:0] timestamp;

        begin
            @(negedge clk);

            new_anchor_time = timestamp;
            new_anchor_valid = 1'b1;

            @(negedge clk);
            new_anchor_valid = 1'b0;

            #1;
        end
    endtask

    // ============================================================
    // INITIALIZATION
    // ============================================================

    initial begin

        clk = 1'b0;
        rst_n = 1'b0;

        role_central = 1'b0;
        now = 32'd0;

        rx_anchor_sync = 1'b0;
        rx_anchor_timestamp = 32'd0;

        tx_start = 1'b0;
        tx_start_timestamp = 32'd0;

        conn_interval = 32'd30000;

        new_anchor_valid = 1'b0;
        new_anchor_time = 32'd0;

        event_slot_tick = 1'b0;

        errors = 0;
        tests = 0;

        expected_anchor = 32'd0;
        expected_sync = 32'd0;
        random_timestamp = 32'd0;

        $display("");
        $display("================================================");
        $display("       M3 TIM ANCHOR TRACKER TESTBENCH");
        $display("================================================");

        // ========================================================
        // TEST 1: RESET
        // ========================================================

        $display("");
        $display("TEST 1: Reset");

        wait_cycles(3);

        check_value(anchor_time, 32'd0,
                    "Reset anchor time");

        check_value(last_sync_time, 32'd0,
                    "Reset last sync time");

        check_bit(anchor_valid, 1'b0,
                  "Anchor invalid after reset");

        @(negedge clk);
        rst_n = 1'b1;

        wait_cycles(2);

        // ========================================================
        // TEST 2: PERIPHERAL INITIAL SYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 2: Peripheral initial synchronization");

        role_central = 1'b0;

        pulse_rx_sync(32'd15000);

        check_value(anchor_time, 32'd15000,
                    "Peripheral captures RX anchor");

        check_value(last_sync_time, 32'd15000,
                    "Peripheral updates last sync");

        check_bit(anchor_valid, 1'b1,
                  "Peripheral anchor becomes valid");

        check_value(next_anchor_time, 32'd45000,
                    "Next anchor calculation");

        // ========================================================
        // TEST 3: PERIPHERAL NEXT EVENT
        // ========================================================

        $display("");
        $display("TEST 3: Peripheral predicted anchor");

        pulse_event();

        check_value(anchor_time, 32'd45000,
                    "Anchor advances by connection interval");

        check_value(last_sync_time, 32'd15000,
                    "Last sync unchanged before RX");

        // ========================================================
        // TEST 4: PERIPHERAL RESYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 4: Peripheral resynchronization");

        pulse_rx_sync(32'd45020);

        check_value(anchor_time, 32'd45020,
                    "Anchor corrected from received packet");

        check_value(last_sync_time, 32'd45020,
                    "Last sync updated from received packet");

        check_value(next_anchor_time, 32'd75020,
                    "Next anchor uses corrected anchor");

        // ========================================================
        // TEST 5: MISSED PERIPHERAL EVENT
        // ========================================================

        $display("");
        $display("TEST 5: Missed Peripheral event");

        pulse_event();

        check_value(anchor_time, 32'd75020,
                    "Anchor advances after missed event");

        check_value(last_sync_time, 32'd45020,
                    "Last sync unchanged after missed event");

        // Corrected elapsed-time test.
        now = 32'd45020;
        #1;

        check_value(elapsed_since_sync, 32'd0,
                    "Elapsed time when now equals last sync");

        now = 32'd75020;
        #1;

        check_value(elapsed_since_sync, 32'd30000,
                    "Elapsed time after one interval");

        // ========================================================
        // TEST 6: MULTIPLE MISSED EVENTS
        // ========================================================

        $display("");
        $display("TEST 6: Multiple missed events");

        pulse_event();
        pulse_event();

        check_value(anchor_time, 32'd135020,
                    "Multiple missed events advance anchor");

        check_value(last_sync_time, 32'd45020,
                    "Last sync remains unchanged");

        // ========================================================
        // TEST 7: FIRST RX SYNCHRONIZATION WINS
        // ========================================================

        $display("");
        $display("TEST 7: First RX synchronization wins");

        pulse_rx_sync(32'd135030);

        check_value(anchor_time, 32'd135030,
                    "First RX sync updates anchor");

        check_value(last_sync_time, 32'd135030,
                    "First RX sync updates last sync");

        pulse_rx_sync(32'd135050);

        check_value(anchor_time, 32'd135030,
                    "Second RX sync ignored in same event");

        check_value(last_sync_time, 32'd135030,
                    "Second RX sync does not change last sync");

        // ========================================================
        // TEST 8: SIMULTANEOUS EVENT AND RX SYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 8: Simultaneous event tick and RX sync");

        @(negedge clk);

        event_slot_tick = 1'b1;
        rx_anchor_sync = 1'b1;
        rx_anchor_timestamp = 32'd165040;

        @(negedge clk);

        event_slot_tick = 1'b0;
        rx_anchor_sync = 1'b0;

        #1;

        check_value(anchor_time, 32'd165040,
                    "RX timestamp wins over nominal prediction");

        check_value(last_sync_time, 32'd165040,
                    "Simultaneous RX sync updates last sync");

        // ========================================================
        // TEST 9: NEW ANCHOR FROM M10/M11
        // ========================================================

        $display("");
        $display("TEST 9: New anchor load");

        load_new_anchor(32'd200000);

        check_value(anchor_time, 32'd200000,
                    "New anchor loaded");

        check_value(last_sync_time, 32'd165040,
                    "New anchor does not fake RX sync");

        check_value(next_anchor_time, 32'd230000,
                    "Next anchor after new anchor");

        // ========================================================
        // TEST 10: CENTRAL FIRST TRANSMISSION
        // ========================================================

        $display("");
        $display("TEST 10: Central first transmission");

        reset_dut(1'b1);

        load_new_anchor(32'd100000);

        pulse_event();

        check_value(anchor_time, 32'd130000,
                    "Central predicted anchor advances");

        pulse_tx(32'd130010);

        check_value(anchor_time, 32'd130010,
                    "Central first TX corrects predicted anchor");

        check_bit(anchor_valid, 1'b1,
                  "Central anchor valid");

        // ========================================================
        // TEST 11: CENTRAL DUPLICATE TX
        // ========================================================

        $display("");
        $display("TEST 11: Central duplicate transmission");

        pulse_tx(32'd130100);

        check_value(anchor_time, 32'd130010,
                    "Second TX ignored in same event");

        // ========================================================
        // TEST 12: CENTRAL NEXT EVENT
        // ========================================================

        $display("");
        $display("TEST 12: Central next event");

        pulse_event();

        check_value(anchor_time, 32'd160010,
                    "Central next predicted anchor");

        pulse_tx(32'd160015);

        check_value(anchor_time, 32'd160015,
                    "Central first TX corrects predicted anchor");

        // ========================================================
        // TEST 13: SIMULTANEOUS EVENT TICK AND TX
        // ========================================================

        $display("");
        $display("TEST 13: Simultaneous event tick and TX");

        @(negedge clk);

        event_slot_tick = 1'b1;
        tx_start = 1'b1;
        tx_start_timestamp = 32'd190025;

        @(negedge clk);

        event_slot_tick = 1'b0;
        tx_start = 1'b0;

        #1;

        check_value(anchor_time, 32'd190025,
                    "TX timestamp wins over nominal prediction");

        // ========================================================
        // TEST 14: 32-BIT TIMER ROLLOVER
        // ========================================================

        $display("");
        $display("TEST 14: 32-bit timer rollover");

        reset_dut(1'b0);

        conn_interval = 32'd30000;

        load_new_anchor(32'hFFFFFFF0);
        pulse_rx_sync(32'hFFFFFFF0);

        now = 32'h00000010;
        #1;

        check_value(elapsed_since_sync, 32'd32,
                    "Elapsed time supports timer rollover");

        pulse_event();

        check_value(anchor_time, 32'h00007520,
                    "Anchor addition wraps at 32 bits");

        check_value(next_anchor_time, 32'h0000EA50,
                    "Next anchor after rollover");

        // ========================================================
        // TEST 15: RANDOMIZED PERIPHERAL STRESS
        // ========================================================

        $display("");
        $display("TEST 15: Randomized Peripheral stress");

        reset_dut(1'b0);

        conn_interval = 32'd30000;
        now = 32'd0;

        load_new_anchor(32'd100000);

        expected_anchor = 32'd100000;
        expected_sync = 32'd0;

        for (i = 0; i < RANDOM_EVENTS; i = i + 1) begin

            random_value = $random;

            pulse_event();

            expected_anchor =
                expected_anchor + conn_interval;

            if ((random_value & 32'h00000003) != 0) begin

                random_value = $random;

                if (random_value & 32'h00000001)
                    expected_anchor =
                        expected_anchor + 32'd3;
                else
                    expected_anchor =
                        expected_anchor - 32'd2;

                pulse_rx_sync(expected_anchor);

                expected_sync = expected_anchor;

            end

            check_value(anchor_time, expected_anchor,
                        "Random Peripheral anchor");

            check_value(last_sync_time, expected_sync,
                        "Random Peripheral last sync");

            check_value(next_anchor_time,
                        expected_anchor + conn_interval,
                        "Random next anchor");

        end

        // ========================================================
        // TEST 16: MINIMUM LEGAL CONNECTION INTERVAL
        // ========================================================

        $display("");
        $display("TEST 16: Minimum legal connection interval");

        reset_dut(1'b0);

        conn_interval = 32'd7500;

        load_new_anchor(32'd100000);

        check_value(next_anchor_time, 32'd107500,
                    "Minimum interval next anchor");

        pulse_event();

        check_value(anchor_time, 32'd107500,
                    "Minimum interval anchor advancement");

        // ========================================================
        // TEST 17: MAXIMUM LEGAL CONNECTION INTERVAL
        // ========================================================

        $display("");
        $display("TEST 17: Maximum legal connection interval");

        conn_interval = 32'd4000000;

        pulse_event();

        check_value(anchor_time, 32'd4107500,
                    "Maximum interval anchor advancement");

        check_value(next_anchor_time, 32'd8107500,
                    "Maximum interval next anchor");

        // ========================================================
        // TEST 18: ZERO CONNECTION INTERVAL ROBUSTNESS
        // ========================================================

        $display("");
        $display("TEST 18: Zero connection interval robustness");

        conn_interval = 32'd0;

        pulse_event();

        check_value(anchor_time, 32'd4107500,
                    "Zero interval does not advance anchor");

        check_value(next_anchor_time, 32'd4107500,
                    "Zero interval next anchor holds");

        // ========================================================
        // TEST 19: MISSED EVENTS FOLLOWED BY RESYNCHRONIZATION
        // ========================================================

        $display("");
        $display("TEST 19: Missed events followed by resynchronization");

        reset_dut(1'b0);

        conn_interval = 32'd30000;

        load_new_anchor(32'd100000);
        pulse_rx_sync(32'd100000);

        pulse_event();
        pulse_event();
        pulse_event();

        check_value(anchor_time, 32'd190000,
                    "Three missed events advance prediction");

        check_value(last_sync_time, 32'd100000,
                    "Last sync unchanged during missed events");

        pulse_rx_sync(32'd190025);

        check_value(anchor_time, 32'd190025,
                    "Resynchronization corrects accumulated prediction");

        check_value(last_sync_time, 32'd190025,
                    "Last sync updated after recovery");

        // ========================================================
        // TEST 20: PERIPHERAL NEW ANCHOR PRIORITY
        // ========================================================

        $display("");
        $display("TEST 20: New anchor priority over event and RX");

        reset_dut(1'b0);

        conn_interval = 32'd30000;

        pulse_rx_sync(32'd90000);

        // Assert new anchor, event and RX sync together.
        @(negedge clk);

        new_anchor_valid = 1'b1;
        new_anchor_time = 32'd500000;

        event_slot_tick = 1'b1;

        rx_anchor_sync = 1'b1;
        rx_anchor_timestamp = 32'd600000;

        @(negedge clk);

        new_anchor_valid = 1'b0;
        event_slot_tick = 1'b0;
        rx_anchor_sync = 1'b0;

        #1;

        check_value(anchor_time, 32'd500000,
                    "New anchor wins over event and RX");

        check_value(last_sync_time, 32'd90000,
                    "New anchor priority preserves previous last sync");

        check_bit(anchor_valid, 1'b1,
                  "Anchor remains valid after priority load");

        // ========================================================
        // TEST 21: CENTRAL NEW ANCHOR PRIORITY
        // ========================================================

        $display("");
        $display("TEST 21: Central new anchor priority over event and TX");

        reset_dut(1'b1);

        conn_interval = 32'd30000;

        load_new_anchor(32'd100000);

        // Assert new anchor, event and TX together.
        @(negedge clk);

        new_anchor_valid = 1'b1;
        new_anchor_time = 32'd500000;

        event_slot_tick = 1'b1;

        tx_start = 1'b1;
        tx_start_timestamp = 32'd600000;

        @(negedge clk);

        new_anchor_valid = 1'b0;
        event_slot_tick = 1'b0;
        tx_start = 1'b0;

        #1;

        check_value(anchor_time, 32'd500000,
                    "New anchor wins over event and TX");

        check_value(last_sync_time, 32'd0,
                    "Central new anchor does not update RX sync");

        check_bit(anchor_valid, 1'b1,
                  "Central anchor remains valid");

        // ========================================================
        // TEST 22: RANDOMIZED CENTRAL STRESS
        // ========================================================

        $display("");
        $display("TEST 22: Randomized Central stress");

        reset_dut(1'b1);

        conn_interval = 32'd30000;

        load_new_anchor(32'd200000);

        expected_anchor = 32'd200000;
        expected_sync = 32'd0;

        for (i = 0; i < RANDOM_EVENTS; i = i + 1) begin

            random_value = $random;

            // Start a new Central event.
            pulse_event();

            expected_anchor =
                expected_anchor + conn_interval;

            // Randomly decide whether Central transmits.
            if ((random_value & 32'h00000003) != 0) begin

                random_value = $random;

                // Generate a small TX timing offset.
                if (random_value & 32'h00000001)
                    random_timestamp =
                        expected_anchor + 32'd3;
                else
                    random_timestamp =
                        expected_anchor - 32'd2;

                pulse_tx(random_timestamp);

                expected_anchor = random_timestamp;

                // Test duplicate TX in the same event.
                pulse_tx(random_timestamp + 32'd50);

            end

            check_value(anchor_time, expected_anchor,
                        "Random Central anchor");

            check_value(last_sync_time, expected_sync,
                        "Random Central last sync unchanged");

            check_value(next_anchor_time,
                        expected_anchor + conn_interval,
                        "Random Central next anchor");

        end

        // ========================================================
        // TEST 23: CONNECTION INTERVAL GRANULARITY EXAMPLE
        // ========================================================

        $display("");
        $display("TEST 23: Legal interval multiple of 1.25 ms");

        reset_dut(1'b0);

        // 7 x 1.25 ms = 8.75 ms = 8750 us.
        conn_interval = 32'd8750;

        load_new_anchor(32'd50000);

        pulse_event();

        check_value(anchor_time, 32'd58750,
                    "8750 us connection interval");

        check_value(next_anchor_time, 32'd67500,
                    "8750 us next anchor");

        // ========================================================
        // FINAL SUMMARY
        // ========================================================

        $display("");
        $display("================================================");
        $display("       M3 TIM ANCHOR TRACKER TEST COMPLETED");
        $display("================================================");

        $display("Total checks : %0d", tests);
        $display("Errors       : %0d", errors);

        if (errors == 0)
            $display("RESULT: ALL TESTS PASSED");
        else
            $display("RESULT: TEST FAILED");

        $display("================================================");

        $finish;

    end

endmodule



