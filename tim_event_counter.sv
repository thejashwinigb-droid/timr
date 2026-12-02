
module tim_event_counter (
    input  wire clk,
    input  wire rst_n,

    input  wire event_slot_tick,
    input  wire connection_start,

    input  wire instant_check,
    input  wire [15:0] instant,

    output reg [15:0] event_counter,

    output wire instant_now,
    output wire instant_future,
    output wire instant_past
);

    wire [15:0] instant_diff;

    assign instant_diff = instant - event_counter;

    assign instant_now =
        (instant_diff == 16'd0);

    assign instant_future =
        (instant_diff != 16'd0) &&
        (instant_diff < 16'd32768);

    assign instant_past =
        (instant_diff >= 16'd32768);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            event_counter <= 16'd0;

        else if (connection_start)
            event_counter <= 16'd0;

        else if (event_slot_tick)
            event_counter <= event_counter + 1'b1;
    end

endmodule

