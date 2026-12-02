

module tb_tim_cfg_regs;

    reg clk;
    reg rst_n;

    reg new_params;
    reg swap_params;

    reg [11:0] conn_interval_in;
    reg [8:0]  slave_latency_in;
    reg [11:0] supervision_timeout_in;

    reg [9:0]  master_sca_ppm_in;
    reg [15:0] local_rx_clock_ppm_in;
    reg [15:0] local_rx_jitter_us_in;
    reg [31:0] device_sep_m_in;

    reg role_central_in;

    wire [11:0] conn_interval;
    wire [8:0]  slave_latency;
    wire [11:0] supervision_timeout;

    wire [9:0]  master_sca_ppm;
    wire [15:0] local_rx_clock_ppm;
    wire [15:0] local_rx_jitter_us;
    wire [31:0] device_sep_m;

    wire role_central;
    wire cfg_invalid;
    wire pending_valid;

    integer errors;
    integer tests;

    // ------------------------------------------------
    // DUT
    // ------------------------------------------------

    tim_cfg_regs DUT (
        .clk(clk),
        .rst_n(rst_n),

        .new_params(new_params),
        .swap_params(swap_params),

        .conn_interval_in(conn_interval_in),
        .slave_latency_in(slave_latency_in),
        .supervision_timeout_in(supervision_timeout_in),

        .master_sca_ppm_in(master_sca_ppm_in),
        .local_rx_clock_ppm_in(local_rx_clock_ppm_in),
        .local_rx_jitter_us_in(local_rx_jitter_us_in),
        .device_sep_m_in(device_sep_m_in),

        .role_central_in(role_central_in),

        .conn_interval(conn_interval),
        .slave_latency(slave_latency),
        .supervision_timeout(supervision_timeout),

        .master_sca_ppm(master_sca_ppm),
        .local_rx_clock_ppm(local_rx_clock_ppm),
        .local_rx_jitter_us(local_rx_jitter_us),
        .device_sep_m(device_sep_m),

        .role_central(role_central),
        .cfg_invalid(cfg_invalid),
        .pending_valid(pending_valid)
    );

    // ------------------------------------------------
    // Clock generation: 100 MHz
    // ------------------------------------------------

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // ------------------------------------------------
    // Test checking task
    // ------------------------------------------------

    task check;
        input condition;
        input [8*100-1:0] test_name;

        begin
            tests = tests + 1;

            if (condition) begin
                $display("PASS: %0s", test_name);
            end
            else begin
                $display("FAIL: %0s", test_name);
                errors = errors + 1;
            end
        end
    endtask

    // ------------------------------------------------
    // Drive a new configuration
    // ------------------------------------------------

    task send_params;
        input [11:0] interval;
        input [8:0]  latency;
        input [11:0] timeout;
        input [9:0]  sca;
        input [15:0] local_ppm;
        input [15:0] jitter;
        input [31:0] distance;
        input        central_role;

        begin
            @(negedge clk);

            conn_interval_in       = interval;
            slave_latency_in       = latency;
            supervision_timeout_in = timeout;

            master_sca_ppm_in       = sca;
            local_rx_clock_ppm_in   = local_ppm;
            local_rx_jitter_us_in   = jitter;
            device_sep_m_in         = distance;

            role_central_in         = central_role;

            new_params = 1'b1;

            @(negedge clk);
            new_params = 1'b0;

            #1;
        end
    endtask

    // ------------------------------------------------
    // Apply pending configuration
    // ------------------------------------------------

    task apply_params;
        begin
            @(negedge clk);
            swap_params = 1'b1;

            @(negedge clk);
            swap_params = 1'b0;

            #1;
        end
    endtask

    // ------------------------------------------------
    // Initialize signals
    // ------------------------------------------------

    initial begin

        errors = 0;
        tests  = 0;

        rst_n = 0;

        new_params = 0;
        swap_params = 0;

        conn_interval_in = 0;
        slave_latency_in = 0;
        supervision_timeout_in = 0;

        master_sca_ppm_in = 0;
        local_rx_clock_ppm_in = 0;
        local_rx_jitter_us_in = 0;
        device_sep_m_in = 0;

        role_central_in = 0;

        // --------------------------------------------
        // TEST 1: Reset
        // --------------------------------------------

        repeat (3) @(negedge clk);
        rst_n = 1'b1;

        @(posedge clk);
        #1;

        check(conn_interval == 12'd24,
              "Reset connection interval");

        check(slave_latency == 9'd0,
              "Reset slave latency");

        check(supervision_timeout == 12'd100,
              "Reset supervision timeout");

        check(master_sca_ppm == 10'd500,
              "Reset master SCA");

        check(local_rx_clock_ppm == 16'd0,
              "Reset local clock accuracy");

        check(local_rx_jitter_us == 16'd0,
              "Reset local jitter");

        check(device_sep_m == 32'd0,
              "Reset device separation");

        check(pending_valid == 1'b0,
              "Reset pending_valid");

        check(cfg_invalid == 1'b0,
              "Reset cfg_invalid");

        // --------------------------------------------
        // TEST 2: Valid configuration
        // --------------------------------------------

        send_params(
            12'd24,
            9'd0,
            12'd100,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b1,
              "Valid configuration accepted");

        check(cfg_invalid == 1'b0,
              "Valid configuration error flag");

        // Active registers must not change yet

        check(conn_interval == 12'd24,
              "Active interval unchanged before swap");

        check(master_sca_ppm == 10'd500,
              "Active SCA unchanged before swap");

        // --------------------------------------------
        // TEST 3: Apply valid configuration
        // --------------------------------------------

        apply_params();

        check(conn_interval == 12'd24,
              "Apply connection interval");

        check(slave_latency == 9'd0,
              "Apply slave latency");

        check(supervision_timeout == 12'd100,
              "Apply supervision timeout");

        check(master_sca_ppm == 10'd50,
              "Apply master SCA");

        check(local_rx_clock_ppm == 16'd100,
              "Apply local clock accuracy");

        check(local_rx_jitter_us == 16'd5,
              "Apply local jitter");

        check(device_sep_m == 32'd10,
              "Apply device separation");

        check(role_central == 1'b1,
              "Apply Central role");

        check(pending_valid == 1'b0,
              "Clear pending_valid after swap");

        // --------------------------------------------
        // TEST 4: Minimum connection interval
        // --------------------------------------------

        send_params(
            12'd6,
            9'd0,
            12'd10,
            10'd500,
            16'd100,
            16'd2,
            32'd5,
            1'b0
        );

        check(pending_valid == 1'b1,
              "Minimum interval accepted");

        apply_params();

        check(conn_interval == 12'd6,
              "Minimum interval applied");

        // --------------------------------------------
        // TEST 5: Maximum connection interval
        // --------------------------------------------

        send_params(
            12'd3200,
            9'd0,
            12'd3200,
            10'd20,
            16'd50,
            16'd1,
            32'd100,
            1'b1
        );

        check(pending_valid == 1'b1,
              "Maximum interval accepted");

        apply_params();

        check(conn_interval == 12'd3200,
              "Maximum interval applied");

        // --------------------------------------------
        // TEST 6: Maximum slave latency
        // --------------------------------------------

        send_params(
            12'd6,
            9'd499,
            12'd3200,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b0
        );

        check(pending_valid == 1'b1,
              "Maximum slave latency accepted");

        apply_params();

        check(slave_latency == 9'd499,
              "Maximum slave latency applied");

        // --------------------------------------------
        // TEST 7: Invalid connection interval below min
        // --------------------------------------------

        send_params(
            12'd5,
            9'd0,
            12'd100,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b0,
              "Reject interval below minimum");

        check(cfg_invalid == 1'b1,
              "Set invalid flag for low interval");

        // --------------------------------------------
        // TEST 8: Invalid connection interval above max
        // --------------------------------------------

        send_params(
            12'd3201,
            9'd0,
            12'd3200,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b0,
              "Reject interval above maximum");

        // --------------------------------------------
        // TEST 9: Invalid slave latency
        // --------------------------------------------

        send_params(
            12'd6,
            9'd500,
            12'd3200,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b0,
              "Reject slave latency above maximum");

        // --------------------------------------------
        // TEST 10: Invalid supervision timeout
        // --------------------------------------------

        send_params(
            12'd6,
            9'd0,
            12'd9,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b0,
              "Reject timeout below minimum");

        // --------------------------------------------
        // TEST 11: Strict inequality equality case
        // (1 + latency) * interval = 4 * timeout
        // 1 * 40 = 4 * 10
        // --------------------------------------------

        send_params(
            12'd40,
            9'd0,
            12'd10,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b0,
              "Reject equality in supervision condition");

        check(cfg_invalid == 1'b1,
              "Equality sets invalid flag");

        // --------------------------------------------
        // TEST 12: Valid strict inequality boundary
        // 1 * 39 < 4 * 10
        // --------------------------------------------

        send_params(
            12'd39,
            9'd0,
            12'd10,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b1
        );

        check(pending_valid == 1'b1,
              "Accept strict inequality below boundary");

        apply_params();

        check(conn_interval == 12'd39,
              "Apply strict inequality boundary value");

        // --------------------------------------------
        // TEST 13: Reject invalid config without
        // changing active registers
        // --------------------------------------------

        send_params(
            12'd5,
            9'd0,
            12'd100,
            10'd50,
            16'd100,
            16'd5,
            32'd10,
            1'b0
        );

        apply_params();

        check(conn_interval == 12'd39,
              "Invalid config does not change active interval");

        check(role_central == 1'b1,
              "Invalid config does not change active role");

        // --------------------------------------------
        // TEST 14: swap without pending configuration
        // --------------------------------------------

        apply_params();

        check(conn_interval == 12'd39,
              "Swap without pending data has no effect");

        // --------------------------------------------
        // TEST 15: Simultaneous new_params and swap
        // new_params must take priority
        // --------------------------------------------

        @(negedge clk);

        conn_interval_in       = 12'd48;
        slave_latency_in       = 9'd0;
        supervision_timeout_in = 12'd100;

        master_sca_ppm_in       = 10'd75;
        local_rx_clock_ppm_in   = 16'd200;
        local_rx_jitter_us_in   = 16'd8;
        device_sep_m_in         = 32'd20;

        role_central_in         = 1'b0;

        new_params = 1'b1;
        swap_params = 1'b1;

        @(negedge clk);

        new_params = 1'b0;
        swap_params = 1'b0;

        #1;

        check(conn_interval == 12'd39,
              "Simultaneous controls do not apply immediately");

        check(pending_valid == 1'b1,
              "Simultaneous controls capture new parameters");

        // Apply the newly captured configuration

        apply_params();

        check(conn_interval == 12'd48,
              "Apply captured configuration after simultaneous controls");

        check(master_sca_ppm == 10'd75,
              "Apply new SCA after simultaneous controls");

        check(role_central == 1'b0,
              "Apply new role after simultaneous controls");

        // --------------------------------------------
        // Final result
        // --------------------------------------------

        $display("-----------------------------------");
        $display("M0 TIM_CFG_REGS TEST SUMMARY");
        $display("Total tests : %0d", tests);
        $display("Passed      : %0d", tests-errors);
        $display("Failed      : %0d", errors);
        $display("-----------------------------------");

        if (errors == 0)
            $display("ALL TESTS PASSED");
        else
            $display("TESTBENCH FAILED");

        #20;
        $finish;

    end

endmodule

