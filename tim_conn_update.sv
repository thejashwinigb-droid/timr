
module tim_conn_update #(
    parameter TIMER_WIDTH = 32
)(
    input wire clk,
    input wire rst_n,

    input wire pending_update_valid,

    input wire [15:0] instant,

    input wire [11:0] new_interval,
    input wire [8:0] new_latency,
    input wire [11:0] new_timeout,

    input wire [11:0] tx_win_offset,
    input wire [7:0] tx_win_size,

    input wire instant_now,
    input wire instant_past,

    input wire [15:0] event_counter,

    input wire [TIMER_WIDTH-1:0] old_anchor,

    input wire [11:0] old_interval,

    input wire update_packet_at_instant,

    output reg swap_params,
    output reg update_window_start,
    output reg force_listen,

    output reg [TIMER_WIDTH-1:0] update_window_start_time,
    output reg [TIMER_WIDTH-1:0] update_window_end_time,

    output reg new_anchor,
    output reg conn_lost
);

    localparam IDLE       = 3'd0;
    localparam WAIT_INSTANT = 3'd1;
    localparam APPLY      = 3'd2;
    localparam WINDOW     = 3'd3;
    localparam DONE       = 3'd4;
    localparam LOST       = 3'd5;

    reg [2:0] state;

    reg [15:0] saved_instant;

    reg [31:0] offset_us;
    reg [31:0] size_us;
    reg [31:0] old_interval_us;

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            state <= IDLE;

            saved_instant <= 0;

            offset_us <= 0;
            size_us <= 0;
            old_interval_us <= 0;

            swap_params <= 0;
            update_window_start <= 0;
            force_listen <= 0;

            update_window_start_time <= 0;
            update_window_end_time <= 0;

            new_anchor <= 0;
            conn_lost <= 0;

        end

        else begin

            swap_params <= 0;
            update_window_start <= 0;
            new_anchor <= 0;
            conn_lost <= 0;

            case (state)

                IDLE: begin

                    if (pending_update_valid) begin

                        saved_instant <= instant;

                        offset_us <= tx_win_offset * 1250;
                        size_us <= tx_win_size * 1250;
                        old_interval_us <= old_interval * 1250;

                        force_listen <= 1'b1;

                        state <= WAIT_INSTANT;

                    end
                end

                WAIT_INSTANT: begin

                    if (instant_now) begin

                        if (update_packet_at_instant) begin
                            state <= APPLY;
                        end
                        else begin
                            state <= WINDOW;
                        end

                    end

                    else if (instant_past) begin
                        state <= LOST;
                    end
                end

                WINDOW: begin

                    update_window_start_time <=
                        old_anchor +
                        old_interval_us +
                        offset_us;

                    update_window_end_time <=
                        old_anchor +
                        old_interval_us +
                        offset_us +
                        size_us;

                    update_window_start <= 1'b1;

                    state <= APPLY;

                end

                APPLY: begin

                    swap_params <= 1'b1;
                    new_anchor <= 1'b1;

                    force_listen <= 1'b0;

                    state <= DONE;

                end

                DONE: begin
                    force_listen <= 1'b0;
                    state <= IDLE;
                end

                LOST: begin

                    conn_lost <= 1'b1;
                    force_listen <= 1'b0;

                    state <= IDLE;

                end

                default:
                    state <= IDLE;

            endcase

        end
    end

endmodule

