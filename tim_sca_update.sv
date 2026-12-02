
module tim_sca_update (
    input  wire clk,
    input  wire rst_n,

    input  wire sca_valid,
    input  wire [2:0] sca_field,

    output reg [9:0] master_sca_ppm
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            master_sca_ppm <= 10'd500;

        else if (sca_valid) begin
            case (sca_field)
                3'd0: master_sca_ppm <= 10'd500;
                3'd1: master_sca_ppm <= 10'd250;
                3'd2: master_sca_ppm <= 10'd150;
                3'd3: master_sca_ppm <= 10'd100;
                3'd4: master_sca_ppm <= 10'd75;
                3'd5: master_sca_ppm <= 10'd50;
                3'd6: master_sca_ppm <= 10'd30;
                3'd7: master_sca_ppm <= 10'd20;
            endcase
        end
    end

endmodule

