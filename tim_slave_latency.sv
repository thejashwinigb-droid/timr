
module tim_slave_latency (
    input  wire clk,
    input  wire rst_n,

    input  wire [8:0] slave_latency,

    input  wire nesn_one_rx,
    input  wire rx_ok_event,

    input  wire event_close,
    input  wire force_listen,

    output reg latency_skip
);

    reg latency_eligible;
    reg [8:0] skipped_events;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            latency_eligible <= 1'b0;
            skipped_events   <= 0;
            latency_skip     <= 1'b0;
        end
        else begin

            latency_skip <= 1'b0;

            if (nesn_one_rx) begin
                latency_eligible <= 1'b1;
                skipped_events <= 0;
            end

            if (rx_ok_event) begin
                latency_eligible <= 1'b1;
                skipped_events <= 0;
            end

            if (event_close) begin

                if (force_listen || !latency_eligible ||
                    slave_latency == 0) begin

                    latency_skip <= 1'b0;
                    skipped_events <= 0;
                end

                else if (skipped_events < slave_latency) begin

                    latency_skip <= 1'b1;
                    skipped_events <= skipped_events + 1'b1;
                end

                else begin

                    latency_skip <= 1'b0;
                    skipped_events <= 0;
                end
            end
        end
    end

endmodule

