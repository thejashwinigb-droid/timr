
module tim_conn_establishment #(
    parameter TIMER_WIDTH = 32
)(
    input wire clk,
    input wire rst_n,

    input wire conn_setup_en,

    input wire conn_via_aux,

    input wire [TIMER_WIDTH-1:0] conn_req_start_ts,
    input wire [TIMER_WIDTH-1:0] conn_req_end_ts,

    input wire [11:0] tx_win_offset,
    input wire [7:0] tx_win_size,

    input wire [11:0] conn_interval,

    input wire [2:0] request_sca,

    input wire missed_window,

    output reg [TIMER_WIDTH-1:0] windowStart,
    output reg [TIMER_WIDTH-1:0] windowEnd,

    output reg [9:0] window_txCA,
    output reg [TIMER_WIDTH-1:0] timeOfLastSync,

    output reg arm,
    output reg cfg_invalid
);

    reg [TIMER_WIDTH-1:0] base_start;

    reg [31:0] delay_us;
    reg [31:0] offset_us;
    reg [31:0] size_us;
    reg [31:0] interval_us;

    always @(*) begin

        case (request_sca)
            3'd0: window_txCA = 500;
            3'd1: window_txCA = 250;
            3'd2: window_txCA = 150;
            3'd3: window_txCA = 100;
            3'd4: window_txCA = 75;
            3'd5: window_txCA = 50;
            3'd6: window_txCA = 30;
            3'd7: window_txCA = 20;
            default: window_txCA = 500;
        endcase

    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            windowStart <= 0;
            windowEnd <= 0;
            timeOfLastSync <= 0;
            base_start <= 0;

            delay_us <= 0;
            offset_us <= 0;
            size_us <= 0;
            interval_us <= 0;

            arm <= 0;
            cfg_invalid <= 0;
        end

        else begin

            arm <= 0;

            if (conn_setup_en) begin

                delay_us <= conn_via_aux ? 2500 : 1250;

                offset_us <= tx_win_offset * 1250;
                size_us <= tx_win_size * 1250;
                interval_us <= conn_interval * 1250;

                timeOfLastSync <= conn_req_start_ts;

                base_start <= conn_req_end_ts;
                cfg_invalid <=
                    (tx_win_offset > conn_interval) ||
                    (tx_win_size == 0) ||
                    (tx_win_size > 8) ||
                    ((tx_win_size * 1250) >
                     ((conn_interval * 1250) - 1250));

                windowStart <= conn_req_end_ts +
                               (conn_via_aux ? 2500 : 1250) +
                               (tx_win_offset * 1250);

                windowEnd <= conn_req_end_ts +
                             (conn_via_aux ? 2500 : 1250) +
                             (tx_win_offset * 1250) +
                             (tx_win_size * 1250);

                arm <= 1'b1;

            end

            else if (missed_window && !cfg_invalid) begin

                windowStart <= windowStart + interval_us;
                windowEnd <= windowEnd + interval_us;

                arm <= 1'b1;

            end
        end
    end

endmodule

