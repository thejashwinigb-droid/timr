
module tim_ifs_controller #(
    parameter TIMER_WIDTH = 32,
    parameter T_IFS_US = 150
)(
    input  wire clk,
    input  wire rst_n,

    input  wire [TIMER_WIDTH-1:0] now,

    input  wire packet_end,
    input  wire [TIMER_WIDTH-1:0] packet_end_ts,

    input  wire next_is_tx,
    input  wire tx_request,

    input  wire [15:0] window_widening,
    input  wire [15:0] range_ext,

    input  wire event_close,

    output reg tx_start,
    output reg ifs_rx_open,
    output reg ifs_rx_close,
    output reg rx_timeout
);

    localparam IDLE       = 3'd0;
    localparam WAIT_TURN  = 3'd1;
    localparam WAIT_RX    = 3'd2;
    localparam RX_ACTIVE  = 3'd3;
    localparam DONE       = 3'd4;

    reg [2:0] state;

    reg [TIMER_WIDTH-1:0] tx_deadline;
    reg [TIMER_WIDTH-1:0] rx_open_time;
    reg [TIMER_WIDTH-1:0] rx_close_time;

    wire tx_due =
        ($signed(now - tx_deadline) >= 0);

    wire rx_open_due =
        ($signed(now - rx_open_time) >= 0);

    wire rx_close_due =
        ($signed(now - rx_close_time) >= 0);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= IDLE;
            tx_deadline   <= 0;
            rx_open_time  <= 0;
            rx_close_time <= 0;

            tx_start      <= 0;
            ifs_rx_open   <= 0;
            ifs_rx_close  <= 0;
            rx_timeout    <= 0;
        end
        else begin

            tx_start     <= 0;
            ifs_rx_open  <= 0;
            ifs_rx_close <= 0;
            rx_timeout   <= 0;

            if (event_close) begin
                state <= IDLE;
            end
            else begin

                case (state)

                    IDLE: begin
                        if (packet_end) begin

                            tx_deadline <=
                                packet_end_ts + T_IFS_US;

                            rx_open_time <=
                                packet_end_ts + T_IFS_US
                                - window_widening;

                            rx_close_time <=
                                packet_end_ts + T_IFS_US
                                + window_widening
                                + range_ext;

                            state <= WAIT_TURN;
                        end
                    end

                    WAIT_TURN: begin

                        if (next_is_tx && tx_request &&
                            tx_due) begin

                            tx_start <= 1'b1;
                            state <= DONE;
                        end

                        else if (!next_is_tx) begin
                            state <= WAIT_RX;
                        end
                    end

                    WAIT_RX: begin

                        if (rx_open_due) begin
                            ifs_rx_open <= 1'b1;
                            state <= RX_ACTIVE;
                        end
                    end

                    RX_ACTIVE: begin

                        if (rx_close_due) begin
                            ifs_rx_close <= 1'b1;
                            rx_timeout <= 1'b1;
                            state <= DONE;
                        end
                    end

                    DONE: begin
                        if (packet_end)
                            state <= IDLE;
                    end

                    default:
                        state <= IDLE;

                endcase
            end
        end
    end

endmodule

