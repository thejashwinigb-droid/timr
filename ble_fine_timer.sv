module ble_fine_timer #(
    parameter integer CLK_FREQ_HZ = 24000000
)(
    input  wire        clk_radio,
    input  wire        rst_n,

    // Timestamp capture strobes.
    // packet_end must be aligned to the final packet bit at the PHY
    // timing reference.
    // rx_anchor_sync must be qualified by RX and aligned to the
    // packet-start/anchor timestamp. CRC validity is not required.
    // tx_start must have a clearly defined timing reference at integration.
    input  wire        packet_end,
    input  wire        rx_anchor_sync,
    input  wire        tx_start,

    // TX deadline channel
    input  wire        tx_deadline_load,
    input  wire        tx_deadline_en,
    input  wire [31:0] tx_deadline,

    // RX opening deadline channel
    input  wire        rx_open_deadline_load,
    input  wire        rx_open_deadline_en,
    input  wire [31:0] rx_open_deadline,

    // RX closing deadline channel
    input  wire        rx_close_deadline_load,
    input  wire        rx_close_deadline_en,
    input  wire [31:0] rx_close_deadline,

    // Connection event / anchor deadline channel
    input  wire        event_deadline_load,
    input  wire        event_deadline_en,
    input  wire [31:0] event_deadline,

    // Timer outputs
    output reg         us_tick,
    output reg [31:0]  now,

    // Captured timestamps
    output reg [31:0]  packet_end_ts,
    output reg [31:0]  rx_anchor_ts,
    output reg [31:0]  tx_start_ts,

    // One-radio-clock-cycle deadline match pulses
    output reg         tx_deadline_match,
    output reg         rx_open_deadline_match,
    output reg         rx_close_deadline_match,
    output reg         event_deadline_match
);

    // ------------------------------------------------
    // 1. Parameterized microsecond tick generator
    // ------------------------------------------------

    // CLK_FREQ_HZ must be >= 1 MHz.
    // Example: 24 MHz produces one tick every 24 radio clocks.
    localparam [63:0] CLK_FREQ =
        CLK_FREQ_HZ;

    localparam [63:0] TICK_INCREMENT =
        64'd1000000;

    reg [63:0] phase_accum;

    wire tick_next;

    assign tick_next =
        (phase_accum >= (CLK_FREQ - TICK_INCREMENT));

    // Predict the time value that will apply at this clock edge.
    // This avoids capturing the old 'now' value when an event strobe
    // and a microsecond tick occur on the same edge.
    wire [31:0] timestamp_now;

    assign timestamp_now =
        now + (tick_next ? 32'd1 : 32'd0);


    // ------------------------------------------------
    // 2. Wrap-safe deadline comparison
    // ------------------------------------------------

    function deadline_reached;

        input [31:0] current_time;
        input [31:0] target_time;

        reg signed [31:0] time_difference;

        begin
            time_difference =
                $signed(current_time - target_time);

            deadline_reached =
                (time_difference >= 0);
        end

    endfunction


    // ------------------------------------------------
    // 3. Deadline storage registers
    // ------------------------------------------------

    reg [31:0] tx_deadline_reg;
    reg [31:0] rx_open_deadline_reg;
    reg [31:0] rx_close_deadline_reg;
    reg [31:0] event_deadline_reg;


    // ------------------------------------------------
    // 4. Pending flags
    // ------------------------------------------------

    reg tx_pending;
    reg rx_open_pending;
    reg rx_close_pending;
    reg event_pending;


    // ------------------------------------------------
    // 5. Main sequential logic
    // ------------------------------------------------

    always @(posedge clk_radio or negedge rst_n) begin

        if (!rst_n) begin

            phase_accum <= 64'd0;
            now         <= 32'd0;
            us_tick     <= 1'b0;

            packet_end_ts <= 32'd0;
            rx_anchor_ts  <= 32'd0;
            tx_start_ts   <= 32'd0;

            tx_deadline_reg       <= 32'd0;
            rx_open_deadline_reg  <= 32'd0;
            rx_close_deadline_reg <= 32'd0;
            event_deadline_reg    <= 32'd0;

            tx_pending       <= 1'b0;
            rx_open_pending  <= 1'b0;
            rx_close_pending <= 1'b0;
            event_pending    <= 1'b0;

            tx_deadline_match       <= 1'b0;
            rx_open_deadline_match  <= 1'b0;
            rx_close_deadline_match <= 1'b0;
            event_deadline_match    <= 1'b0;

        end
        else begin

            // Default all pulse outputs low.
            us_tick <= 1'b0;

            tx_deadline_match       <= 1'b0;
            rx_open_deadline_match  <= 1'b0;
            rx_close_deadline_match <= 1'b0;
            event_deadline_match    <= 1'b0;


            // ----------------------------------------
            // 5.1 Generate 1 us tick
            // ----------------------------------------

            if (tick_next) begin

                phase_accum <=
                    phase_accum + TICK_INCREMENT - CLK_FREQ;

                now <= now + 1'b1;

                us_tick <= 1'b1;

            end
            else begin

                phase_accum <=
                    phase_accum + TICK_INCREMENT;

            end


            // ----------------------------------------
            // 5.2 Capture timestamps
            // ----------------------------------------

            if (packet_end)
                packet_end_ts <= timestamp_now;

            if (rx_anchor_sync)
                rx_anchor_ts <= timestamp_now;

            if (tx_start)
                tx_start_ts <= timestamp_now;


            // ----------------------------------------
            // 5.3 TX deadline comparator
            // Priority: disable > load > compare
            // ----------------------------------------

            if (!tx_deadline_en) begin

                tx_pending <= 1'b0;

            end
            else if (tx_deadline_load) begin

                tx_deadline_reg <= tx_deadline;
                tx_pending <= 1'b1;

            end
            else if (tx_pending &&
                     deadline_reached(timestamp_now,
                                      tx_deadline_reg)) begin

                tx_deadline_match <= 1'b1;
                tx_pending <= 1'b0;

            end


            // ----------------------------------------
            // 5.4 RX opening deadline comparator
            // ----------------------------------------

            if (!rx_open_deadline_en) begin

                rx_open_pending <= 1'b0;

            end
            else if (rx_open_deadline_load) begin

                rx_open_deadline_reg <= rx_open_deadline;
                rx_open_pending <= 1'b1;

            end
            else if (rx_open_pending &&
                     deadline_reached(timestamp_now,
                                      rx_open_deadline_reg)) begin

                rx_open_deadline_match <= 1'b1;
                rx_open_pending <= 1'b0;

            end


            // ----------------------------------------
            // 5.5 RX closing deadline comparator
            // ----------------------------------------

            if (!rx_close_deadline_en) begin

                rx_close_pending <= 1'b0;

            end
            else if (rx_close_deadline_load) begin

                rx_close_deadline_reg <= rx_close_deadline;
                rx_close_pending <= 1'b1;

            end
            else if (rx_close_pending &&
                     deadline_reached(timestamp_now,
                                      rx_close_deadline_reg)) begin

                rx_close_deadline_match <= 1'b1;
                rx_close_pending <= 1'b0;

            end


            // ----------------------------------------
            // 5.6 Event / anchor deadline comparator
            // ----------------------------------------

            if (!event_deadline_en) begin

                event_pending <= 1'b0;

            end
            else if (event_deadline_load) begin

                event_deadline_reg <= event_deadline;
                event_pending <= 1'b1;

            end
            else if (event_pending &&
                     deadline_reached(timestamp_now,
                                      event_deadline_reg)) begin

                event_deadline_match <= 1'b1;
                event_pending <= 1'b0;

            end

        end
    end

endmodule

