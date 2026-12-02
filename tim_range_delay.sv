
module tim_range_delay (
    input  wire [31:0] device_sep_m,
    output wire [31:0] range_ext_us
);

    wire [63:0] range_ns;

    assign range_ns = device_sep_m * 64'd8;

    assign range_ext_us =
        (range_ns[63:0] + 64'd999) / 64'd1000;

endmodule

