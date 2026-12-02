

/*module tim_cfg_regs (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        new_params,
    input  wire        swap_params,

    input  wire [11:0] conn_interval_in,
    input  wire [8:0]  slave_latency_in,
    input  wire [11:0] supervision_timeout_in,

    input  wire [9:0]  master_sca_ppm_in,
    input  wire [15:0] local_rx_clock_ppm_in,
    input  wire [15:0] local_rx_jitter_us_in,
    input  wire [31:0] device_sep_m_in,

    input  wire        role_central_in,

    output reg  [11:0] conn_interval,
    output reg  [8:0]  slave_latency,
    output reg  [11:0] supervision_timeout,

    output reg  [9:0]  master_sca_ppm,
    output reg  [15:0] local_rx_clock_ppm,
    output reg  [15:0] local_rx_jitter_us,
    output reg  [31:0] device_sep_m,

    output reg         role_central,
    output reg         cfg_invalid,
    output reg         pending_valid
);

    // ------------------------------------------------
    // Pending configuration registers
    // ------------------------------------------------

    reg [11:0] pending_interval;
    reg [8:0]  pending_latency;
    reg [11:0] pending_timeout;

    reg [9:0]  pending_sca;
    reg [15:0] pending_local_ppm;
    reg [15:0] pending_jitter;
    reg [31:0] pending_distance;

    reg        pending_role;

    // ------------------------------------------------
    // Parameter validation arithmetic
    // ------------------------------------------------

    wire [31:0] lhs;
    wire [31:0] rhs;

    assign lhs =
        ({23'd0, slave_latency_in} + 32'd1) *
         {20'd0, conn_interval_in};

    assign rhs =
        {20'd0, supervision_timeout_in} << 2;

    // ------------------------------------------------
    // Incoming parameter validation
    // ------------------------------------------------

    wire params_valid;

    assign params_valid =
        (conn_interval_in >= 12'd6) &&
        (conn_interval_in <= 12'd3200) &&

        (supervision_timeout_in >= 12'd10) &&
        (supervision_timeout_in <= 12'd3200) &&

        (slave_latency_in < 9'd500) &&

        (lhs < rhs);

    // ------------------------------------------------
    // Sequential configuration management
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            // Active configuration defaults

            conn_interval       <= 12'd24;
            slave_latency       <= 9'd0;
            supervision_timeout <= 12'd100;

            master_sca_ppm       <= 10'd500;
            local_rx_clock_ppm   <= 16'd0;
            local_rx_jitter_us   <= 16'd0;
            device_sep_m         <= 32'd0;

            role_central         <= 1'b0;

            // Pending configuration reset

            pending_interval     <= 12'd0;
            pending_latency     <= 9'd0;
            pending_timeout     <= 12'd0;

            pending_sca          <= 10'd0;
            pending_local_ppm    <= 16'd0;
            pending_jitter       <= 16'd0;
            pending_distance     <= 32'd0;

            pending_role         <= 1'b0;

            pending_valid        <= 1'b0;
            cfg_invalid          <= 1'b0;

        end

        else begin

            // ----------------------------------------
            // New configuration has highest priority
            // ----------------------------------------

            if (new_params) begin

                // Store incoming values in pending registers

                pending_interval  <= conn_interval_in;
                pending_latency   <= slave_latency_in;
                pending_timeout   <= supervision_timeout_in;

                pending_sca       <= master_sca_ppm_in;
                pending_local_ppm <= local_rx_clock_ppm_in;
                pending_jitter    <= local_rx_jitter_us_in;
                pending_distance  <= device_sep_m_in;

                pending_role      <= role_central_in;

                // Validate incoming configuration

                if (params_valid) begin

                    pending_valid <= 1'b1;
                    cfg_invalid   <= 1'b0;

                end

                else begin

                    pending_valid <= 1'b0;
                    cfg_invalid   <= 1'b1;

                end

            end

            // ----------------------------------------
            // Apply pending configuration
            // ----------------------------------------

            else if (swap_params && pending_valid) begin

                conn_interval        <= pending_interval;
                slave_latency        <= pending_latency;
                supervision_timeout  <= pending_timeout;

                master_sca_ppm        <= pending_sca;
                local_rx_clock_ppm    <= pending_local_ppm;
                local_rx_jitter_us    <= pending_jitter;
                device_sep_m          <= pending_distance;

                role_central          <= pending_role;

                pending_valid         <= 1'b0;

            end

        end

    end

endmodule */



/*module tim_cfg_regs (
    input  wire        clk,
    input  wire        rst_n,

    // Configuration control
    input  wire        new_params,
    input  wire        swap_params,

    // BLE connection parameters
    input  wire [11:0] conn_interval_in,
    input  wire [8:0]  slave_latency_in,
    input  wire [11:0] supervision_timeout_in,

    // Bluetooth Master SCA field (3-bit encoded value)
    input  wire [2:0]  master_sca_code_in,

    // Local receiver characteristics
    input  wire [15:0] local_rx_clock_ppm_in,
    input  wire [15:0] local_rx_jitter_us_in,
    input  wire [31:0] device_sep_m_in,

    // Device role: 1 = Central, 0 = Peripheral
    input  wire        role_central_in,

    // Active configuration outputs
    output reg  [11:0] conn_interval,
    output reg  [8:0]  slave_latency,
    output reg  [11:0] supervision_timeout,

    // Active Master SCA
    output reg  [2:0]  master_sca_code,
    output wire [9:0]  master_sca_ppm,

    // Active receiver characteristics
    output reg  [15:0] local_rx_clock_ppm,
    output reg  [15:0] local_rx_jitter_us,
    output reg  [31:0] device_sep_m,

    // Active device role
    output reg         role_central,

    // Status
    output reg         cfg_invalid,
    output reg         pending_valid
);

    // ------------------------------------------------
    // INTERNAL PENDING REGISTERS
    // ------------------------------------------------

    reg [11:0] pending_conn_interval;
    reg [8:0]  pending_slave_latency;
    reg [11:0] pending_supervision_timeout;

    reg [2:0]  pending_master_sca_code;

    reg [15:0] pending_local_rx_clock_ppm;
    reg [15:0] pending_local_rx_jitter_us;
    reg [31:0] pending_device_sep_m;

    reg        pending_role_central;

    // ------------------------------------------------
    // PARAMETER VALIDATION
    // ------------------------------------------------

    reg [31:0] lhs_calc;
    reg [31:0] rhs_calc;
    reg        params_valid;

    always @(*) begin

        // (1 + slave_latency) * conn_interval
        lhs_calc =
            ({23'd0, slave_latency_in} + 32'd1) *
             {20'd0, conn_interval_in};

        // 4 * supervision_timeout
        rhs_calc =
            {20'd0, supervision_timeout_in} * 32'd4;

        // Default invalid
        params_valid = 1'b0;

        // Check BLE parameter ranges and relationship
        if ((conn_interval_in >= 12'd6) &&
            (conn_interval_in <= 12'd3200) &&

            (slave_latency_in < 9'd500) &&

            (supervision_timeout_in >= 12'd10) &&
            (supervision_timeout_in <= 12'd3200) &&

            (lhs_calc < rhs_calc)) begin

            params_valid = 1'b1;

        end
    end

    // ------------------------------------------------
    // MASTER SCA CODE TO PPM DECODER
    // Bluetooth Core Specification, Table 2.9
    // ------------------------------------------------

    function [9:0] sca_decode;
        input [2:0] sca_code;

        begin
            case (sca_code)

                3'b000: sca_decode = 10'd500;
                3'b001: sca_decode = 10'd250;
                3'b010: sca_decode = 10'd150;
                3'b011: sca_decode = 10'd100;
                3'b100: sca_decode = 10'd75;
                3'b101: sca_decode = 10'd50;
                3'b110: sca_decode = 10'd30;
                3'b111: sca_decode = 10'd20;

                default: sca_decode = 10'd500;

            endcase
        end
    endfunction

    // Decoded active SCA output
    assign master_sca_ppm = sca_decode(master_sca_code);

    // ------------------------------------------------
    // CONFIGURATION REGISTER SEQUENTIAL LOGIC
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            // ----------------------------------------
            // RESET ACTIVE CONFIGURATION
            // ----------------------------------------

            conn_interval       <= 12'd24;
            slave_latency       <= 9'd0;
            supervision_timeout <= 12'd100;

            // SCA code 000 = 500 ppm
            master_sca_code     <= 3'b000;

            local_rx_clock_ppm  <= 16'd0;
            local_rx_jitter_us  <= 16'd0;
            device_sep_m        <= 32'd0;

            role_central        <= 1'b0;

            // ----------------------------------------
            // RESET PENDING CONFIGURATION
            // ----------------------------------------

            pending_conn_interval       <= 12'd0;
            pending_slave_latency       <= 9'd0;
            pending_supervision_timeout <= 12'd0;

            pending_master_sca_code     <= 3'b000;

            pending_local_rx_clock_ppm  <= 16'd0;
            pending_local_rx_jitter_us  <= 16'd0;
            pending_device_sep_m        <= 32'd0;

            pending_role_central        <= 1'b0;

            // ----------------------------------------
            // RESET STATUS
            // ----------------------------------------

            pending_valid <= 1'b0;
            cfg_invalid   <= 1'b0;

        end

        // ============================================
        // NEW CONFIGURATION HAS HIGHEST PRIORITY
        // ============================================

        else if (new_params) begin

            if (params_valid) begin

                // Capture pending connection parameters
                pending_conn_interval
                    <= conn_interval_in;

                pending_slave_latency
                    <= slave_latency_in;

                pending_supervision_timeout
                    <= supervision_timeout_in;

                // Capture encoded SCA
                pending_master_sca_code
                    <= master_sca_code_in;

                // Capture receiver characteristics
                pending_local_rx_clock_ppm
                    <= local_rx_clock_ppm_in;

                pending_local_rx_jitter_us
                    <= local_rx_jitter_us_in;

                pending_device_sep_m
                    <= device_sep_m_in;

                // Capture device role
                pending_role_central
                    <= role_central_in;

                // Mark pending configuration valid
                pending_valid <= 1'b1;
                cfg_invalid   <= 1'b0;

            end

            else begin

                // Reject invalid configuration
                pending_valid <= 1'b0;
                cfg_invalid   <= 1'b1;

            end

        end

        // ============================================
        // ACTIVATE PENDING CONFIGURATION
        // ============================================

        else if (swap_params && pending_valid) begin

            // ----------------------------------------
            // ATOMIC ACTIVE REGISTER UPDATE
            // ----------------------------------------

            conn_interval
                <= pending_conn_interval;

            slave_latency
                <= pending_slave_latency;

            supervision_timeout
                <= pending_supervision_timeout;

            master_sca_code
                <= pending_master_sca_code;

            local_rx_clock_ppm
                <= pending_local_rx_clock_ppm;

            local_rx_jitter_us
                <= pending_local_rx_jitter_us;

            device_sep_m
                <= pending_device_sep_m;

            role_central
                <= pending_role_central;

            // Pending configuration consumed
            pending_valid <= 1'b0;

        end

    end

endmodule */



/*module tim_cfg_regs (
    input  wire        clk,
    input  wire        rst_n,

    // Configuration control
    input  wire        new_params,
    input  wire        swap_params,

    // BLE connection parameters
    input  wire [11:0] conn_interval_in,
    input  wire [8:0]  slave_latency_in,
    input  wire [11:0] supervision_timeout_in,

    // Bluetooth Master SCA field (3-bit encoded value)
    input  wire [2:0]  master_sca_code_in,

    // Local receiver characteristics
    input  wire [15:0] local_rx_clock_ppm_in,
    input  wire [15:0] local_rx_jitter_us_in,
    input  wire [31:0] device_sep_m_in,

    // Device role: 1 = Central, 0 = Peripheral
    input  wire        role_central_in,

    // Active configuration outputs
    output reg  [11:0] conn_interval,
    output reg  [8:0]  slave_latency,
    output reg  [11:0] supervision_timeout,

    // Active Master SCA
    output reg  [2:0]  master_sca_code,
    output wire [9:0]  master_sca_ppm,

    // Active receiver characteristics
    output reg  [15:0] local_rx_clock_ppm,
    output reg  [15:0] local_rx_jitter_us,
    output reg  [31:0] device_sep_m,

    // Active device role
    output reg         role_central,

    // Status
    output reg         cfg_invalid,
    output reg         pending_valid
);

    // ------------------------------------------------
    // INTERNAL PENDING REGISTERS
    // ------------------------------------------------

    reg [11:0] pending_conn_interval;
    reg [8:0]  pending_slave_latency;
    reg [11:0] pending_supervision_timeout;

    reg [2:0]  pending_master_sca_code;

    reg [15:0] pending_local_rx_clock_ppm;
    reg [15:0] pending_local_rx_jitter_us;
    reg [31:0] pending_device_sep_m;

    reg        pending_role_central;

    // ------------------------------------------------
    // PARAMETER VALIDATION
    // ------------------------------------------------

    reg [31:0] lhs_calc;
    reg [31:0] rhs_calc;
    reg        params_valid;

    always @(*) begin

        // (1 + slave_latency) * conn_interval
        lhs_calc =
            ({23'd0, slave_latency_in} + 32'd1) *
             {20'd0, conn_interval_in};

        // 4 * supervision_timeout
        rhs_calc =
            {20'd0, supervision_timeout_in} * 32'd4;

        // Default invalid
        params_valid = 1'b0;

        // Check BLE parameter ranges and relationship
        if ((conn_interval_in >= 12'd6) &&
            (conn_interval_in <= 12'd3200) &&

            (slave_latency_in < 9'd500) &&

            (supervision_timeout_in >= 12'd10) &&
            (supervision_timeout_in <= 12'd3200) &&

            (lhs_calc < rhs_calc)) begin

            params_valid = 1'b1;

        end
    end

    // ------------------------------------------------
    // MASTER SCA CODE TO PPM DECODER
    // Bluetooth Core Specification, Table 2.9
    // ------------------------------------------------

    function [9:0] sca_decode;
        input [2:0] sca_code;

        begin
            case (sca_code)

                3'b000: sca_decode = 10'd500;
                3'b001: sca_decode = 10'd250;
                3'b010: sca_decode = 10'd150;
                3'b011: sca_decode = 10'd100;
                3'b100: sca_decode = 10'd75;
                3'b101: sca_decode = 10'd50;
                3'b110: sca_decode = 10'd30;
                3'b111: sca_decode = 10'd20;

                default: sca_decode = 10'd500;

            endcase
        end
    endfunction

    // Decoded active SCA output
    assign master_sca_ppm = sca_decode(master_sca_code);

    // ------------------------------------------------
    // CONFIGURATION REGISTER SEQUENTIAL LOGIC
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            // ----------------------------------------
            // RESET ACTIVE CONFIGURATION
            // ----------------------------------------

            conn_interval       <= 12'd24;
            slave_latency       <= 9'd0;
            supervision_timeout <= 12'd100;

            // SCA code 000 = 500 ppm
            master_sca_code     <= 3'b000;

            local_rx_clock_ppm  <= 16'd0;
            local_rx_jitter_us  <= 16'd0;
            device_sep_m        <= 32'd0;

            role_central        <= 1'b0;

            // ----------------------------------------
            // RESET PENDING CONFIGURATION
            // ----------------------------------------

            pending_conn_interval       <= 12'd0;
            pending_slave_latency       <= 9'd0;
            pending_supervision_timeout <= 12'd0;

            pending_master_sca_code     <= 3'b000;

            pending_local_rx_clock_ppm  <= 16'd0;
            pending_local_rx_jitter_us  <= 16'd0;
            pending_device_sep_m        <= 32'd0;

            pending_role_central        <= 1'b0;

            // ----------------------------------------
            // RESET STATUS
            // ----------------------------------------

            pending_valid <= 1'b0;
            cfg_invalid   <= 1'b0;

        end

        // ============================================
        // NEW CONFIGURATION HAS HIGHEST PRIORITY
        // ============================================

        else if (new_params) begin

            if (params_valid) begin

                // Capture pending connection parameters
                pending_conn_interval
                    <= conn_interval_in;

                pending_slave_latency
                    <= slave_latency_in;

                pending_supervision_timeout
                    <= supervision_timeout_in;

                // Capture encoded SCA
                pending_master_sca_code
                    <= master_sca_code_in;

                // Capture receiver characteristics
                pending_local_rx_clock_ppm
                    <= local_rx_clock_ppm_in;

                pending_local_rx_jitter_us
                    <= local_rx_jitter_us_in;

                pending_device_sep_m
                    <= device_sep_m_in;

                // Capture device role
                pending_role_central
                    <= role_central_in;

                // Mark pending configuration valid
                pending_valid <= 1'b1;
                cfg_invalid   <= 1'b0;

            end

            else begin

                // Reject invalid configuration
                pending_valid <= 1'b0;
                cfg_invalid   <= 1'b1;

            end

        end

        // ============================================
        // ACTIVATE PENDING CONFIGURATION
        // ============================================

        else if (swap_params && pending_valid) begin

            // ----------------------------------------
            // ATOMIC ACTIVE REGISTER UPDATE
            // ----------------------------------------

            conn_interval
                <= pending_conn_interval;

            slave_latency
                <= pending_slave_latency;

            supervision_timeout
                <= pending_supervision_timeout;

            master_sca_code
                <= pending_master_sca_code;

            local_rx_clock_ppm
                <= pending_local_rx_clock_ppm;

            local_rx_jitter_us
                <= pending_local_rx_jitter_us;

            device_sep_m
                <= pending_device_sep_m;

            role_central
                <= pending_role_central;

            // Pending configuration consumed
            pending_valid <= 1'b0;

        end

    end

endmodule */



module tim_cfg_regs (
    input  wire        clk,
    input  wire        rst_n,

    // Configuration control
    input  wire        new_params,
    input  wire        swap_params,

    // BLE connection parameters
    input  wire [11:0] conn_interval_in,
    input  wire [8:0]  slave_latency_in,
    input  wire [11:0] supervision_timeout_in,

    // Bluetooth Master SCA field
    input  wire [2:0]  master_sca_code_in,

    // Local receiver characteristics
    input  wire [15:0] local_rx_clock_ppm_in,
    input  wire [15:0] local_rx_jitter_us_in,
    input  wire [31:0] device_sep_m_in,

    // Device role: 1 = Central, 0 = Peripheral
    input  wire        role_central_in,

    // Active configuration outputs
    output reg  [11:0] conn_interval,
    output reg  [8:0]  slave_latency,
    output reg  [11:0] supervision_timeout,

    // Active Master SCA
    output reg  [2:0]  master_sca_code,
    output wire [9:0]  master_sca_ppm,

    // Active receiver characteristics
    output reg  [15:0] local_rx_clock_ppm,
    output reg  [15:0] local_rx_jitter_us,
    output reg  [31:0] device_sep_m,

    // Active device role
    output reg         role_central,

    // Status
    output reg         cfg_invalid,
    output reg         pending_valid
);

    // ------------------------------------------------
    // INTERNAL PENDING REGISTERS
    // ------------------------------------------------

    reg [11:0] pending_conn_interval;
    reg [8:0]  pending_slave_latency;
    reg [11:0] pending_supervision_timeout;

    reg [2:0]  pending_master_sca_code;

    reg [15:0] pending_local_rx_clock_ppm;
    reg [15:0] pending_local_rx_jitter_us;
    reg [31:0] pending_device_sep_m;

    reg        pending_role_central;

    // ------------------------------------------------
    // PARAMETER VALIDATION
    // ------------------------------------------------

    reg [31:0] lhs_calc;
    reg [31:0] rhs_calc;
    reg        params_valid;

    always @(*) begin

        // (1 + slave_latency) * conn_interval
        lhs_calc =
            ({23'd0, slave_latency_in} + 32'd1) *
             {20'd0, conn_interval_in};

        // 4 * supervision_timeout
        rhs_calc =
            {20'd0, supervision_timeout_in} * 32'd4;

        params_valid = 1'b0;

        if ((conn_interval_in >= 12'd6) &&
            (conn_interval_in <= 12'd3200) &&

            (slave_latency_in < 9'd500) &&

            (supervision_timeout_in >= 12'd10) &&
            (supervision_timeout_in <= 12'd3200) &&

            (lhs_calc < rhs_calc)) begin

            params_valid = 1'b1;

        end

    end

    // ------------------------------------------------
    // MASTER SCA CODE TO PPM DECODER
    // ------------------------------------------------

    function [9:0] sca_decode;
        input [2:0] sca_code;

        begin
            case (sca_code)

                3'b000: sca_decode = 10'd500;
                3'b001: sca_decode = 10'd250;
                3'b010: sca_decode = 10'd150;
                3'b011: sca_decode = 10'd100;
                3'b100: sca_decode = 10'd75;
                3'b101: sca_decode = 10'd50;
                3'b110: sca_decode = 10'd30;
                3'b111: sca_decode = 10'd20;

                default: sca_decode = 10'd500;

            endcase
        end
    endfunction

    // Decode active SCA code into ppm
    assign master_sca_ppm = sca_decode(master_sca_code);

    // ------------------------------------------------
    // CONFIGURATION REGISTER SEQUENTIAL LOGIC
    // ------------------------------------------------

    always @(posedge clk or negedge rst_n) begin

        if (!rst_n) begin

            // ----------------------------------------
            // RESET ACTIVE CONFIGURATION
            // ----------------------------------------

            conn_interval       <= 12'd24;
            slave_latency       <= 9'd0;
            supervision_timeout <= 12'd100;

            // SCA code 000 = 500 ppm
            master_sca_code     <= 3'b000;

            local_rx_clock_ppm  <= 16'd0;
            local_rx_jitter_us  <= 16'd0;
            device_sep_m        <= 32'd0;

            role_central        <= 1'b0;

            // ----------------------------------------
            // RESET PENDING CONFIGURATION
            // ----------------------------------------

            pending_conn_interval       <= 12'd0;
            pending_slave_latency       <= 9'd0;
            pending_supervision_timeout <= 12'd0;

            pending_master_sca_code     <= 3'b000;

            pending_local_rx_clock_ppm  <= 16'd0;
            pending_local_rx_jitter_us  <= 16'd0;
            pending_device_sep_m        <= 32'd0;

            pending_role_central        <= 1'b0;

            // ----------------------------------------
            // RESET STATUS
            // ----------------------------------------

            pending_valid <= 1'b0;
            cfg_invalid   <= 1'b0;

        end

        // ============================================
        // NEW CONFIGURATION HAS HIGHEST PRIORITY
        // ============================================

        else if (new_params) begin

            if (params_valid) begin

                pending_conn_interval
                    <= conn_interval_in;

                pending_slave_latency
                    <= slave_latency_in;

                pending_supervision_timeout
                    <= supervision_timeout_in;

                pending_master_sca_code
                    <= master_sca_code_in;

                pending_local_rx_clock_ppm
                    <= local_rx_clock_ppm_in;

                pending_local_rx_jitter_us
                    <= local_rx_jitter_us_in;

                pending_device_sep_m
                    <= device_sep_m_in;

                pending_role_central
                    <= role_central_in;

                pending_valid <= 1'b1;
                cfg_invalid   <= 1'b0;

            end

            else begin

                // Reject invalid configuration
                pending_valid <= 1'b0;
                cfg_invalid   <= 1'b1;

            end

        end

        // ============================================
        // ACTIVATE PENDING CONFIGURATION
        // ============================================

        else if (swap_params && pending_valid) begin

            // Atomic active register update

            conn_interval
                <= pending_conn_interval;

            slave_latency
                <= pending_slave_latency;

            supervision_timeout
                <= pending_supervision_timeout;

            master_sca_code
                <= pending_master_sca_code;

            local_rx_clock_ppm
                <= pending_local_rx_clock_ppm;

            local_rx_jitter_us
                <= pending_local_rx_jitter_us;

            device_sep_m
                <= pending_device_sep_m;

            role_central
                <= pending_role_central;

            pending_valid <= 1'b0;

        end

    end

endmodule


