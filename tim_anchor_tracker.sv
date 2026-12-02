
module tim_anchor_tracker (
    input  wire        clk,
    input  wire        rst_n,

    // 1 = Central, 0 = Peripheral
    input  wire        role_central,

    // Free-running timestamp from M1
    input  wire [31:0] now,

    // Qualified Peripheral synchronization from RX.
    // RX must qualify Access Address and correct sender.
    // CRC validity must not gate this signal.
    input  wire        rx_anchor_sync,
    input  wire [31:0] rx_anchor_timestamp,

    // Central first-transmission indication and timestamp
    input  wire        tx_start,
    input  wire [31:0] tx_start_timestamp,

    // Connection interval in microseconds
    input  wire [31:0] conn_interval,

    // New anchor supplied by M10/M11
    input  wire        new_anchor_valid,
    input  wire [31:0] new_anchor_time,

    // One pulse for every new connection event slot,
    // including skipped or missed event slots
    input  wire        event_slot_tick,

    // Anchor outputs
    output reg  [31:0] anchor_time,
    output reg  [31:0] last_sync_time,
    output wire [31:0] next_anchor_time,
    output wire [31:0] elapsed_since_sync,
    output reg         anchor_valid
);

    reg tx_seen_this_event;
    reg rx_seen_this_event;

    // Next nominal anchor is always based on current anchor.
    assign next_anchor_time =
        anchor_time + conn_interval;

    // Unsigned subtraction supports 32-bit timer rollover.
    assign elapsed_since_sync =
        now - last_sync_time;

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            anchor_time        <= 32'd0;
            last_sync_time     <= 32'd0;
            anchor_valid       <= 1'b0;

            tx_seen_this_event <= 1'b0;
            rx_seen_this_event <= 1'b0;

        end

        else begin

            // ------------------------------------------------
            // 1. New anchor from M10/M11
            // ------------------------------------------------

            if (new_anchor_valid) begin

                anchor_time <= new_anchor_time;
                anchor_valid <= 1'b1;

                // A new anchor is not automatically treated as
                // a received synchronization packet.
                // last_sync_time changes only on qualified RX sync.

                tx_seen_this_event <= 1'b0;
                rx_seen_this_event <= 1'b0;

            end

            else begin

                // ============================================
                // 2. CENTRAL OPERATION
                // ============================================

                if (role_central) begin

                    // Advance predicted anchor at each new
                    // event slot.
                    if (event_slot_tick) begin

                        tx_seen_this_event <= 1'b0;

                        if (anchor_valid)
                            anchor_time <=
                                anchor_time + conn_interval;

                    end

                    // Capture only the first TX of this event.
                    // If TX and event_slot_tick occur together,
                    // TX timestamp takes priority over prediction.
                    if (tx_start &&
                        (!tx_seen_this_event || event_slot_tick)) begin

                        anchor_time <= tx_start_timestamp;
                        anchor_valid <= 1'b1;

                        tx_seen_this_event <= 1'b1;

                    end

                end

                // ============================================
                // 3. PERIPHERAL OPERATION
                // ============================================

                else begin

                    // Advance predicted anchor at each new
                    // event slot, even if no packet is received.
                    if (event_slot_tick) begin

                        rx_seen_this_event <= 1'b0;

                        if (anchor_valid)
                            anchor_time <=
                                anchor_time + conn_interval;

                    end

                    // Capture only the first qualified RX
                    // synchronization in this event.
                    //
                    // This also handles RX synchronization
                    // arriving in the same cycle as event_slot_tick.
                    if (rx_anchor_sync &&
                        (!rx_seen_this_event || event_slot_tick)) begin

                        anchor_time <= rx_anchor_timestamp;
                        last_sync_time <= rx_anchor_timestamp;

                        anchor_valid <= 1'b1;
                        rx_seen_this_event <= 1'b1;

                    end

                end

            end

        end

    end

endmodule


