
module tim_window_widening #(
    parameter TIMER_WIDTH = 32
)(
    input wire clk,
    input wire rst_n,

    input wire calc_en,

    input wire [1:0] mode,

    input wire [9:0] txCA_ppm,
    input wire [TIMER_WIDTH-1:0] timeOfLastSync,

    input wire [TIMER_WIDTH-1:0] receiveWindowStart,
    input wire [TIMER_WIDTH-1:0] receiveWindowEnd,

    input wire [15:0] local_rx_clock_ppm,
    input wire [15:0] local_rx_jitter_us,

    input wire [31:0] range_ext,
    input wire [31:0] conn_interval_us,

    input wire [TIMER_WIDTH-1:0] now,

    output reg [31:0] windowWidening,
    output reg [TIMER_WIDTH-1:0] rx_open_time,
    output reg [TIMER_WIDTH-1:0] rx_close_time,

    output reg ww_limit_hit,
    output reg rx_timeout,
    output reg calc_done
);

    localparam MODE_SETUP    = 2'd0;
    localparam MODE_UPDATE   = 2'd1;
    localparam MODE_NEXT     = 2'd2;
    localparam MODE_ADJACENT = 2'd3;

    reg [2:0] state;

    reg [63:0] elapsed;
    reg [63:0] tx_product;
    reg [63:0] rx_product;

    reg [31:0] tx_allowance;
    reg [31:0] rx_allowance;
    reg [31:0] j_value;

    reg [31:0] widening_calc;

    reg [TIMER_WIDTH-1:0] open_calc;
    reg [TIMER_WIDTH-1:0] close_calc;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= 0;
            windowWidening <= 0;
            rx_open_time <= 0;
            rx_close_time <= 0;
            ww_limit_hit <= 0;
            rx_timeout <= 0;
            calc_done <= 0;

            elapsed <= 0;
            tx_product <= 0;
            rx_product <= 0;
            tx_allowance <= 0;
            rx_allowance <= 0;
            j_value <= 0;
            widening_calc <= 0;
            open_calc <= 0;
            close_calc <= 0;
        end

        else begin

            calc_done <= 0;
            rx_timeout <= 0;

            case (state)

                0: begin
                    if (calc_en) begin

                        elapsed <=
                            receiveWindowEnd - timeOfLastSync;

                        if (mode == MODE_ADJACENT)
                            j_value <= 2;
                        else
                            j_value <= 16;

                        state <= 1;
                    end
                end

                1: begin

                    tx_product <=
                        txCA_ppm * elapsed;

                    rx_product <=
                        local_rx_clock_ppm * elapsed;

                    state <= 2;
                end

                2: begin

                    tx_allowance <=
                        (tx_product / 1000000) +
                        ((tx_product % 1000000) != 0) +
                        j_value;

                    rx_allowance <=
                        (rx_product / 1000000) +
                        ((rx_product % 1000000) != 0) +
                        local_rx_jitter_us;

                    state <= 3;
                end

                3: begin

                    widening_calc <=
                        tx_allowance + rx_allowance;

                    state <= 4;
                end

                4: begin

                    windowWidening <= widening_calc;

                    open_calc <=
                        receiveWindowStart - widening_calc;

                    close_calc <=
                        receiveWindowEnd + widening_calc +
                        range_ext;

                    if (widening_calc >=
                        ((conn_interval_us / 2) - 150))
                        ww_limit_hit <= 1'b1;
                    else
                        ww_limit_hit <= 1'b0;

                    state <= 5;
                end

                5: begin

                    rx_open_time <= open_calc;
                    rx_close_time <= close_calc;

                    calc_done <= 1'b1;

                    state <= 0;
                end

                default:
                    state <= 0;

            endcase

            if (now >= rx_close_time && rx_close_time != 0)
                rx_timeout <= 1'b1;

        end
    end

endmodule

