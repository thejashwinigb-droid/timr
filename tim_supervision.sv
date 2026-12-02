
module tim_supervision #(
    parameter TIMER_WIDTH = 32
)(
    input  wire clk,
    input  wire rst_n,

    input  wire connection_created,
    input  wire connection_established,

    input  wire valid_rx,

    input  wire [31:0] conn_interval_us,
    input  wire [31:0] supervision_timeout_us,

    input  wire swap_params,
    input  wire update_window_start,

    output reg setup_timeout,
    output reg supervision_expired
);

    reg [31:0] supervision_count;

    wire [31:0] setup_limit =
        conn_interval_us * 6;

    wire [31:0] active_limit =
        supervision_timeout_us;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            supervision_count <= 0;
            setup_timeout <= 0;
            supervision_expired <= 0;
        end
        else begin

            setup_timeout <= 0;
            supervision_expired <= 0;

            if (connection_created ||
                swap_params ||
                update_window_start ||
                valid_rx) begin

                supervision_count <= 0;
            end

            else if (connection_established) begin

                if (supervision_count >= active_limit - 1'b1) begin
                    supervision_expired <= 1'b1;
                    supervision_count <= supervision_count;
                end
                else begin
                    supervision_count <= supervision_count + 1'b1;
                end
            end

            else begin

                if (supervision_count >= setup_limit - 1'b1) begin
                    setup_timeout <= 1'b1;
                    supervision_count <= supervision_count;
                end
                else begin
                    supervision_count <= supervision_count + 1'b1;
                end
            end
        end
    end

endmodule

