
/*module tim_event_scheduler #(
    parameter TIMER_WIDTH = 32
)(
    input wire clk,
    input wire rst_n,

    input wire conn_enable,
    input wire role_central,

    input wire [TIMER_WIDTH-1:0] now,
    input wire [TIMER_WIDTH-1:0] next_anchor_time,

    input wire [TIMER_WIDTH-1:0] setup_rx_open,
    input wire [TIMER_WIDTH-1:0] setup_window_start,
    input wire [TIMER_WIDTH-1:0] setup_window_end,

    input wire [TIMER_WIDTH-1:0] rx_open_time,
    input wire [TIMER_WIDTH-1:0] rx_close_time,

    input wire latency_skip,
    input wire event_close,

    input wire rx_anchor_sync,
    input wire tx_start,

    input wire ww_limit_hit,
    input wire setup_timeout,
    input wire supervision_expired,

    input wire update_window_start,

    output reg event_start,
    output reg rx_open_req,
    output reg rx_close,

    output reg tx_anchor_trigger,
    output reg event_slot_tick,

    output reg conn_lost,

    output reg [TIMER_WIDTH-1:0] event_close_deadline
);

    localparam IDLE         = 4'd0;
    localparam SETUP_ARM    = 4'd1;
    localparam SETUP_WAIT   = 4'd2;
    localparam SETUP_WINDOW = 4'd3;
    localparam WAIT_EVENT   = 4'd4;
    localparam EVENT_OPEN   = 4'd5;
    localparam EVENT_ACTIVE = 4'd6;
    localparam EVENT_CLOSE  = 4'd7;
    localparam UPD_WINDOW   = 4'd8;
    localparam LOST         = 4'd9;

    reg [3:0] state;

    wire setup_rx_due =
        ($signed(now - setup_rx_open) >= 0);

    wire setup_tx_due =
        ($signed(now - setup_window_start) >= 0);

    wire setup_end_due =
        ($signed(now - setup_window_end) >= 0);

    wire rx_open_due =
        ($signed(now - rx_open_time) >= 0);

    wire rx_close_due =
        ($signed(now - rx_close_time) >= 0);

    wire anchor_due =
        ($signed(now - next_anchor_time) >= 0);

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            event_start <= 0;
            rx_open_req <= 0;
            rx_close <= 0;

            tx_anchor_trigger <= 0;
            event_slot_tick <= 0;

            conn_lost <= 0;
            event_close_deadline <= 0;

        end

        else begin

            event_start <= 0;
            rx_open_req <= 0;
            rx_close <= 0;

            tx_anchor_trigger <= 0;
            event_slot_tick <= 0;

            conn_lost <= 0;

            if ((setup_timeout || supervision_expired ||
                 ww_limit_hit) && state != IDLE) begin

                state <= LOST;

            end

            else begin

                case (state)

                    IDLE: begin

                        if (conn_enable)
                            state <= SETUP_ARM;

                    end

                    SETUP_ARM: begin

                        state <= SETUP_WAIT;

                    end

                    SETUP_WAIT: begin

                        if (role_central && setup_tx_due)
                            state <= SETUP_WINDOW;

                        else if (!role_central && setup_rx_due)
                            state <= SETUP_WINDOW;

                    end

                    SETUP_WINDOW: begin

                        if (role_central) begin

                            tx_anchor_trigger <= 1'b1;

                            if (tx_start)
                                state <= EVENT_ACTIVE;

                        end

                        else begin

                            rx_open_req <= 1'b1;

                            if (rx_anchor_sync)
                                state <= EVENT_ACTIVE;

                            else if (setup_end_due) begin

                                event_slot_tick <= 1'b1;
                                state <= SETUP_WAIT;

                            end

                        end

                    end

                    WAIT_EVENT: begin

                        event_close_deadline <=
                            next_anchor_time - 150;

                        if (update_window_start)
                            state <= UPD_WINDOW;

                        else if (latency_skip) begin

                            event_slot_tick <= 1'b1;

                        end

                        else if (anchor_due)
                            state <= EVENT_OPEN;

                    end

                    EVENT_OPEN: begin

                        event_start <= 1'b1;

                        if (role_central) begin

                            tx_anchor_trigger <= 1'b1;

                            if (tx_start)
                                state <= EVENT_ACTIVE;

                        end

                        else begin

                            rx_open_req <= 1'b1;

                            if (rx_anchor_sync)
                                state <= EVENT_ACTIVE;

                            else if (rx_close_due) begin

                                rx_close <= 1'b1;
                                state <= EVENT_CLOSE;

                            end

                        end

                    end

                    EVENT_ACTIVE: begin

                        if (event_close)
                            state <= EVENT_CLOSE;

                    end

                    EVENT_CLOSE: begin

                        rx_close <= 1'b1;
                        event_slot_tick <= 1'b1;

                        state <= WAIT_EVENT;

                    end

                    UPD_WINDOW: begin

                        rx_open_req <= 1'b1;

                        if (rx_anchor_sync || tx_start)
                            state <= EVENT_ACTIVE;

                    end

                    LOST: begin

                        conn_lost <= 1'b1;

                        state <= IDLE;

                    end

                    default:
                        state <= IDLE;

                endcase

            end
        end
    end

endmodule */



module tim_event_scheduler (
    input  wire        clk,
    input  wire        rst_n,

    // Connection control
    input  wire        conn_enable,
    input  wire        role_central,
    input  wire [31:0] now,

    // Anchor information from M3
    input  wire [31:0] next_anchor_time,

    // Connection establishment information from M10
    input  wire        setup_ready,
    input  wire [31:0] setup_window_start,
    input  wire [31:0] setup_window_end,

    // Receive window information from M5
    input  wire [31:0] rx_open_time,
    input  wire [31:0] rx_close_time,

    // Connection update information from M11
    input  wire        update_window_req,
    input  wire [31:0] update_window_start,
    input  wire [31:0] update_window_end,
    input  wire        update_packet_sync,

    // Events from other blocks
    input  wire        rx_anchor_sync,
    input  wire        tx_start,
    input  wire        event_close,
    input  wire        latency_skip,

    // Error and timeout indications
    input  wire        ww_limit_hit,
    input  wire        setup_timeout,
    input  wire        supervision_expired,
    input  wire        instant_past,

    // Connection configuration
    input  wire [31:0] conn_interval_us,

    // Scheduler outputs
    output reg         event_start,
    output reg         rx_open_req,
    output reg         rx_close_req,
    output reg         event_slot_tick,
    output reg         conn_lost,
    output reg         event_close_req,
    output reg         anchor_trigger,
    output reg         setup_retry,
    output wire [31:0] event_close_deadline
);

    // ------------------------------------------------
    // State encoding
    // ------------------------------------------------

    localparam IDLE          = 4'd0;
    localparam SETUP_ARM     = 4'd1;
    localparam SETUP_WAIT    = 4'd2;
    localparam SETUP_WINDOW  = 4'd3;
    localparam WAIT_EVENT    = 4'd4;
    localparam EVENT_OPEN    = 4'd5;
    localparam EVENT_ACTIVE  = 4'd6;
    localparam EVENT_CLOSE   = 4'd7;
    localparam UPD_WINDOW    = 4'd8;
    localparam LOST          = 4'd9;
    localparam SKIP_WAIT     = 4'd10;
    localparam ADVANCE_WAIT  = 4'd11;

    reg [3:0] state;

    // Prevent repeated Central transmit requests.
    reg anchor_req_sent;

    // Previous anchor is used to detect M3 advancement.
    reg [31:0] previous_anchor_time;

    // Prevent repeated setup retry requests.
    reg setup_retry_pending;

    // ------------------------------------------------
    // Wrap-safe time comparison
    // Valid when compared timestamps are less than
    // 2^31 microseconds apart.
    // ------------------------------------------------

    function time_reached;
        input [31:0] current_time;
        input [31:0] target_time;

        reg signed [31:0] difference;

        begin
            difference = $signed(current_time - target_time);
            time_reached = (difference >= 0);
        end
    endfunction

    // ------------------------------------------------
    // Event close deadline
    // T_IFS = 150 us
    // ------------------------------------------------

    assign event_close_deadline =
                    next_anchor_time - 32'd150;

    // ------------------------------------------------
    // Main FSM
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state                <= IDLE;

            event_start          <= 1'b0;
            rx_open_req          <= 1'b0;
            rx_close_req         <= 1'b0;
            event_slot_tick      <= 1'b0;
            conn_lost            <= 1'b0;
            event_close_req      <= 1'b0;
            anchor_trigger       <= 1'b0;
            setup_retry          <= 1'b0;

            anchor_req_sent      <= 1'b0;
            previous_anchor_time <= 32'd0;
            setup_retry_pending  <= 1'b0;

        end
        else begin

            // Default pulse outputs
            event_start     <= 1'b0;
            rx_close_req    <= 1'b0;
            event_slot_tick <= 1'b0;
            event_close_req <= 1'b0;
            anchor_trigger  <= 1'b0;
            setup_retry     <= 1'b0;

            // ----------------------------------------
            // Connection disabled
            // ----------------------------------------

            if (!conn_enable) begin

                state               <= IDLE;
                rx_open_req         <= 1'b0;
                conn_lost           <= 1'b0;
                anchor_req_sent     <= 1'b0;
                setup_retry_pending <= 1'b0;

            end

            // ----------------------------------------
            // Global connection-loss conditions
            // ----------------------------------------

            else if ((ww_limit_hit ||
                      supervision_expired ||
                      instant_past) &&
                     (state != IDLE) &&
                     (state != LOST)) begin

                state           <= LOST;
                rx_open_req     <= 1'b0;
                rx_close_req    <= 1'b1;
                event_close_req <= 1'b1;
                anchor_req_sent <= 1'b0;

            end

            // ----------------------------------------
            // Setup timeout
            // ----------------------------------------

            else if (setup_timeout &&
                    ((state == SETUP_ARM) ||
                     (state == SETUP_WAIT) ||
                     (state == SETUP_WINDOW))) begin

                state           <= LOST;
                rx_open_req     <= 1'b0;
                rx_close_req    <= 1'b1;
                event_close_req <= 1'b1;

            end

            else begin

                case (state)

                    // =================================
                    // IDLE
                    // =================================

                    IDLE: begin

                        rx_open_req     <= 1'b0;
                        conn_lost       <= 1'b0;
                        anchor_req_sent <= 1'b0;

                        if (conn_enable) begin
                            state <= SETUP_ARM;
                        end

                    end

                    // =================================
                    // SETUP_ARM
                    // Wait for M10 setup parameters.
                    // =================================

                    SETUP_ARM: begin

                        rx_open_req     <= 1'b0;
                        anchor_req_sent <= 1'b0;

                        if (setup_retry_pending) begin

                            // Wait for M10 to consume the
                            // previous retry request.
                            if (!setup_ready) begin
                                setup_retry_pending <= 1'b0;
                            end

                        end
                        else if (setup_ready) begin

                            state <= SETUP_WAIT;

                        end

                    end

                    // =================================
                    // SETUP_WAIT
                    // Wait for the beginning of the
                    // initial connection transmit window.
                    // =================================

                    SETUP_WAIT: begin

                        rx_open_req <= 1'b0;

                        if (role_central) begin

                            if (time_reached(now,
                                             setup_window_start)) begin
                                state <= SETUP_WINDOW;
                            end

                        end
                        else begin

                            if (time_reached(now,
                                             rx_open_time)) begin
                                state <= SETUP_WINDOW;
                            end

                        end

                    end

                    // =================================
                    // SETUP_WINDOW
                    // First connection event.
                    // =================================

                    SETUP_WINDOW: begin

                        if (role_central) begin

                            rx_open_req <= 1'b0;

                            // Request the first transmission
                            // once during the setup window.
                            if (!anchor_req_sent) begin

                                anchor_trigger  <= 1'b1;
                                anchor_req_sent <= 1'b1;

                            end

                            // First transmitted packet
                            // establishes the first anchor.
                            if (tx_start) begin

                                event_start     <= 1'b1;
                                anchor_req_sent <= 1'b0;
                                state           <= EVENT_ACTIVE;

                            end
                            else if (time_reached(now,
                                                  setup_window_end)) begin

                                state           <= LOST;
                                anchor_req_sent <= 1'b0;

                            end

                        end
                        else begin

                            // Peripheral listens during the
                            // initial receive window.
                            rx_open_req <= 1'b1;

                            if (rx_anchor_sync) begin

                                rx_open_req <= 1'b0;
                                rx_close_req <= 1'b1;
                                event_start <= 1'b1;
                                state <= EVENT_ACTIVE;

                            end
                            else if (time_reached(now,
                                                  rx_close_time)) begin

                                rx_open_req         <= 1'b0;
                                rx_close_req        <= 1'b1;
                                event_slot_tick     <= 1'b1;
                                setup_retry         <= 1'b1;
                                setup_retry_pending <= 1'b1;
                                state               <= SETUP_ARM;

                            end

                        end

                    end

                    // =================================
                    // WAIT_EVENT
                    // Waiting for the next connection
                    // event anchor.
                    // =================================

                    WAIT_EVENT: begin

                        rx_open_req     <= 1'b0;
                        anchor_req_sent <= 1'b0;

                        // Connection update has priority
                        // over normal event scheduling.
                        if (update_window_req) begin

                            state <= UPD_WINDOW;

                        end

                        // Peripheral skips this event
                        // due to slave latency.
                        else if (!role_central &&
                                 latency_skip &&
                                 time_reached(now,
                                              next_anchor_time)) begin

                            previous_anchor_time <= next_anchor_time;
                            event_slot_tick      <= 1'b1;
                            state                <= SKIP_WAIT;

                        end

                        // Normal event
                        else if (time_reached(now,
                                              next_anchor_time)) begin

                            state <= EVENT_OPEN;

                        end

                    end

                    // =================================
                    // SKIP_WAIT
                    // Wait for M3 to advance the anchor
                    // after a skipped event.
                    // =================================

                    SKIP_WAIT: begin

                        rx_open_req <= 1'b0;

                        if (update_window_req) begin

                            state <= UPD_WINDOW;

                        end
                        else if (next_anchor_time !=
                                 previous_anchor_time) begin

                            state <= WAIT_EVENT;

                        end

                    end

                    // =================================
                    // EVENT_OPEN
                    // Central transmits at the anchor.
                    // Peripheral opens its receiver.
                    // =================================

                    EVENT_OPEN: begin

                        if (role_central) begin

                            rx_open_req <= 1'b0;

                            if (!anchor_req_sent) begin

                                anchor_trigger  <= 1'b1;
                                anchor_req_sent <= 1'b1;

                            end

                            if (tx_start) begin

                                event_start     <= 1'b1;
                                anchor_req_sent <= 1'b0;
                                state           <= EVENT_ACTIVE;

                            end

                        end
                        else begin

                            rx_open_req <= 1'b1;

                            if (rx_anchor_sync) begin

                                rx_open_req  <= 1'b0;
                                rx_close_req <= 1'b1;
                                event_start  <= 1'b1;
                                state        <= EVENT_ACTIVE;

                            end
                            else if (time_reached(now,
                                                  rx_close_time)) begin

                                rx_open_req  <= 1'b0;
                                rx_close_req <= 1'b1;
                                state        <= EVENT_CLOSE;

                            end

                        end

                    end

                    // =================================
                    // EVENT_ACTIVE
                    // Link Layer exchanges packets.
                    // FSM-B / LL FSM determines event end.
                    // =================================

                    EVENT_ACTIVE: begin

                        if (event_close) begin

                            rx_open_req     <= 1'b0;
                            rx_close_req    <= 1'b1;
                            event_close_req <= 1'b1;
                            state           <= EVENT_CLOSE;

                        end

                    end

                    // =================================
                    // EVENT_CLOSE
                    // Count this connection event once.
                    // =================================

                    EVENT_CLOSE: begin

                        rx_open_req <= 1'b0;

                        previous_anchor_time <= next_anchor_time;

                        event_slot_tick <= 1'b1;

                        state <= ADVANCE_WAIT;

                    end

                    // =================================
                    // ADVANCE_WAIT
                    // Wait for M3 to update next anchor.
                    // =================================

                    ADVANCE_WAIT: begin

                        rx_open_req <= 1'b0;

                        if (next_anchor_time !=
                            previous_anchor_time) begin

                            state <= WAIT_EVENT;

                        end

                    end

                    // =================================
                    // UPD_WINDOW
                    // Connection parameter update window.
                    // =================================

                    UPD_WINDOW: begin

                        if (role_central) begin

                            rx_open_req <= 1'b0;

                            if (time_reached(now,
                                             update_window_start) &&
                                !anchor_req_sent) begin

                                anchor_trigger  <= 1'b1;
                                anchor_req_sent <= 1'b1;

                            end

                            // First packet transmitted after
                            // the Instant establishes the
                            // new anchor point.
                            if (tx_start) begin

                                event_start     <= 1'b1;
                                anchor_req_sent <= 1'b0;
                                state           <= EVENT_ACTIVE;

                            end
                            else if (time_reached(now,
                                                  update_window_end)) begin

                                state <= LOST;

                            end

                        end
                        else begin

                            if (time_reached(now,
                                             rx_open_time)) begin

                                rx_open_req <= 1'b1;

                            end

                            // M11 must qualify this signal as
                            // the valid update/Instant packet.
                            if (update_packet_sync) begin

                                rx_open_req  <= 1'b0;
                                rx_close_req <= 1'b1;
                                event_start  <= 1'b1;
                                state        <= EVENT_ACTIVE;

                            end
                            else if (time_reached(now,
                                                  update_window_end)) begin

                                rx_open_req  <= 1'b0;
                                rx_close_req <= 1'b1;
                                state        <= LOST;

                            end

                        end

                    end

                    // =================================
                    // LOST
                    // Hold connection-lost indication.
                    // =================================

                    LOST: begin

                        rx_open_req <= 1'b0;
                        conn_lost   <= 1'b1;

                    end

                    // =================================
                    // Invalid state recovery
                    // =================================

                    default: begin

                        state           <= IDLE;
                        rx_open_req     <= 1'b0;
                        anchor_req_sent <= 1'b0;

                    end

                endcase

            end

        end

    end

endmodule


