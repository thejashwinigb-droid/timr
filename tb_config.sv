/*module tb_tim_cfg_regs;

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

endmodule */

/*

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
    integer i;
    integer seed;
    integer ri;
    integer rl;
    integer rt;
    integer expected_valid;

    reg [11:0] saved_interval;
    reg [8:0]  saved_latency;
    reg [11:0] saved_timeout;
    reg [9:0]  saved_sca;
    reg [15:0] saved_local_ppm;
    reg [15:0] saved_jitter;
    reg [31:0] saved_distance;
    reg saved_role;

    reg [9:0]  test_sca;
    reg [15:0] test_local_ppm;
    reg [15:0] test_jitter;
    reg [31:0] test_distance;
    reg test_role;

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
    // Clock: 100 MHz
    // ------------------------------------------------

    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // ------------------------------------------------
    // Check task
    // ------------------------------------------------

    task check;
        input condition;
        input [8*100-1:0] name;

        begin
            tests = tests + 1;

            if (condition === 1'b1)
                $display("PASS: %0s", name);
            else begin
                errors = errors + 1;
                $display("FAIL: %0s", name);
            end
        end
    endtask

    // ------------------------------------------------
    // Save current active configuration
    // ------------------------------------------------

    task save_active;
        begin
            saved_interval  = conn_interval;
            saved_latency   = slave_latency;
            saved_timeout   = supervision_timeout;

            saved_sca       = master_sca_ppm;
            saved_local_ppm = local_rx_clock_ppm;
            saved_jitter    = local_rx_jitter_us;
            saved_distance  = device_sep_m;

            saved_role      = role_central;
        end
    endtask

    // ------------------------------------------------
    // Check active configuration is unchanged
    // ------------------------------------------------

    task check_active_unchanged;
        begin
            check(conn_interval == saved_interval,
                  "Active interval unchanged");

            check(slave_latency == saved_latency,
                  "Active latency unchanged");

            check(supervision_timeout == saved_timeout,
                  "Active timeout unchanged");

            check(master_sca_ppm == saved_sca,
                  "Active SCA unchanged");

            check(local_rx_clock_ppm == saved_local_ppm,
                  "Active local ppm unchanged");

            check(local_rx_jitter_us == saved_jitter,
                  "Active jitter unchanged");

            check(device_sep_m == saved_distance,
                  "Active distance unchanged");

            check(role_central == saved_role,
                  "Active role unchanged");
        end
    endtask

    // ------------------------------------------------
    // Send configuration
    // ------------------------------------------------

    task send_params;
        input [11:0] interval;
        input [8:0] latency;
        input [11:0] timeout;
        input [9:0] sca;
        input [15:0] local_ppm;
        input [15:0] jitter;
        input [31:0] distance;
        input role;

        begin
            @(negedge clk);

            conn_interval_in = interval;
            slave_latency_in = latency;
            supervision_timeout_in = timeout;

            master_sca_ppm_in = sca;
            local_rx_clock_ppm_in = local_ppm;
            local_rx_jitter_us_in = jitter;
            device_sep_m_in = distance;

            role_central_in = role;

            new_params = 1;

            @(negedge clk);
            new_params = 0;

            #1;
        end
    endtask

    // ------------------------------------------------
    // Apply pending configuration
    // ------------------------------------------------

    task apply_params;
        begin
            @(negedge clk);
            swap_params = 1;

            @(negedge clk);
            swap_params = 0;

            #1;
        end
    endtask

    // ------------------------------------------------
    // Initialize
    // ------------------------------------------------

    initial begin

        errors = 0;
        tests = 0;
        seed = 32'h6A31B29D;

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

        // ============================================
        // TEST 1: RESET DEFAULTS
        // ============================================

        $display("\nM0 TEST 1: RESET");

        repeat (3) @(negedge clk);
        rst_n = 1;

        @(posedge clk);
        #1;

        check(conn_interval == 24, "Reset interval");
        check(slave_latency == 0, "Reset latency");
        check(supervision_timeout == 100, "Reset timeout");
        check(master_sca_ppm == 500, "Reset SCA");
        check(local_rx_clock_ppm == 0, "Reset local ppm");
        check(local_rx_jitter_us == 0, "Reset jitter");
        check(device_sep_m == 0, "Reset distance");
        check(role_central == 0, "Reset role");
        check(pending_valid == 0, "Reset pending valid");
        check(cfg_invalid == 0, "Reset invalid flag");

        // ============================================
        // TEST 2: VALID CONFIGURATION
        // ============================================

        $display("\nM0 TEST 2: VALID CONFIGURATION");

        save_active;

        send_params(
            24, 0, 100,
            50, 100, 5, 10, 1
        );

        check(pending_valid == 1, "Valid config accepted");
        check(cfg_invalid == 0, "Valid config clears invalid");

        check_active_unchanged;

        apply_params;

        check(conn_interval == 24, "Interval applied");
        check(slave_latency == 0, "Latency applied");
        check(supervision_timeout == 100, "Timeout applied");
        check(master_sca_ppm == 50, "SCA applied");
        check(local_rx_clock_ppm == 100, "Local ppm applied");
        check(local_rx_jitter_us == 5, "Jitter applied");
        check(device_sep_m == 10, "Distance applied");
        check(role_central == 1, "Central role applied");
        check(pending_valid == 0, "Pending cleared after swap");

        // ============================================
        // TEST 3: PARAMETER BOUNDARIES
        // ============================================

        $display("\nM0 TEST 3: PARAMETER BOUNDARIES");

        send_params(6, 0, 10, 500, 100, 2, 5, 0);
        check(pending_valid == 1, "Minimum interval and timeout accepted");
        apply_params;

        send_params(3200, 0, 3200, 20, 50, 1, 100, 1);
        check(pending_valid == 1, "Maximum interval and timeout accepted");
        apply_params;

        send_params(6, 499, 3200, 50, 100, 5, 10, 0);
        check(pending_valid == 1, "Maximum latency accepted");
        apply_params;

        // ============================================
        // TEST 4: INVALID RANGES
        // ============================================

        $display("\nM0 TEST 4: INVALID RANGES");

        save_active;

        send_params(0, 0, 100, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject interval zero");
        check(cfg_invalid == 1, "Invalid interval flag");
        apply_params;
        check_active_unchanged;

        send_params(5, 0, 100, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject interval below minimum");

        send_params(3201, 0, 3200, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject interval above maximum");

        send_params(6, 500, 3200, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject latency 500");

        send_params(6, 0, 9, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject timeout below minimum");

        send_params(6, 0, 3201, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject timeout above maximum");

        // ============================================
        // TEST 5: SUPERVISION STRICT INEQUALITY
        // ============================================

        $display("\nM0 TEST 5: STRICT INEQUALITY");

        send_params(40, 0, 10, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject equality LHS equals RHS");

        send_params(39, 0, 10, 50, 100, 5, 10, 1);
        check(pending_valid == 1, "Accept LHS one below RHS");
        apply_params;

        send_params(41, 0, 10, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject LHS above RHS");

        // Latency-dependent equality: 2 * 20 = 4 * 10
        send_params(20, 1, 10, 50, 100, 5, 10, 1);
        check(pending_valid == 0, "Reject latency-dependent equality");

        // ============================================
        // TEST 6: INVALID CONFIG MUST NOT APPLY
        // ============================================

        $display("\nM0 TEST 6: INVALID CONFIG PROTECTION");

        save_active;

        send_params(5, 0, 100, 10, 200, 10, 200, 0);
        check(pending_valid == 0, "Invalid configuration rejected");

        apply_params;
        check_active_unchanged;

        // ============================================
        // TEST 7: SWAP WITHOUT PENDING DATA
        // ============================================

        $display("\nM0 TEST 7: SWAP WITHOUT PENDING");

        save_active;
        apply_params;
        check_active_unchanged;

        // ============================================
        // TEST 8: NEW PARAMS REPLACE OLD PENDING
        // ============================================

        $display("\nM0 TEST 8: PENDING REPLACEMENT");

        send_params(48, 0, 100, 75, 200, 8, 20, 0);
        check(pending_valid == 1, "First pending config accepted");

        send_params(60, 0, 100, 80, 300, 9, 30, 1);
        check(pending_valid == 1, "Second pending config accepted");

        apply_params;

        check(conn_interval == 60, "Latest pending interval applied");
        check(master_sca_ppm == 80, "Latest pending SCA applied");
        check(role_central == 1, "Latest pending role applied");

        // ============================================
        // TEST 9: SIMULTANEOUS NEW AND SWAP
        // ============================================

        $display("\nM0 TEST 9: SIMULTANEOUS CONTROL");

        save_active;

        @(negedge clk);

        conn_interval_in = 72;
        slave_latency_in = 0;
        supervision_timeout_in = 100;

        master_sca_ppm_in = 90;
        local_rx_clock_ppm_in = 400;
        local_rx_jitter_us_in = 12;
        device_sep_m_in = 40;
        role_central_in = 0;

        new_params = 1;
        swap_params = 1;

        @(negedge clk);

        new_params = 0;
        swap_params = 0;

        #1;

        check_active_unchanged;
        check(pending_valid == 1, "New config captured during simultaneous control");

        apply_params;

        check(conn_interval == 72, "Simultaneous config applied later");
        check(role_central == 0, "Simultaneous role applied later");

        // ============================================
        // TEST 10: INVALID NEW CONFIG CLEARS OLD PENDING
        // ============================================

        $display("\nM0 TEST 10: INVALID REPLACEMENT");

        send_params(84, 0, 100, 100, 500, 15, 50, 1);
        check(pending_valid == 1, "Valid pending config accepted");

        send_params(5, 0, 100, 100, 500, 15, 50, 1);
        check(pending_valid == 0, "Invalid new config clears pending valid");

        save_active;
        apply_params;
        check_active_unchanged;

        // ============================================
        // TEST 11: RANDOM CONFIGURATION STRESS
        // ============================================

        $display("\nM0 TEST 11: 500 RANDOM CONFIGURATIONS");

        for (i = 0; i < 500; i = i + 1) begin

            ri = $random(seed) & 12'hFFF;
            rl = $random(seed) & 9'h1FF;
            rt = $random(seed) & 12'hFFF;

            test_sca = $random(seed);
            test_local_ppm = $random(seed);
            test_jitter = $random(seed);
            test_distance = {$random(seed)};
            test_role = $random(seed);

            expected_valid = 1;

            if ((ri < 6) || (ri > 3200))
                expected_valid = 0;

            if ((rt < 10) || (rt > 3200))
                expected_valid = 0;

            if (rl >= 500)
                expected_valid = 0;

            if (((rl + 1) * ri) >= (4 * rt))
                expected_valid = 0;

            save_active;

            send_params(
                ri, rl, rt,
                test_sca, test_local_ppm,
                test_jitter, test_distance, test_role
            );

            check(pending_valid == expected_valid,
                  "Random validation result");

            check(cfg_invalid == !expected_valid,
                  "Random invalid status");

            apply_params;

            if (expected_valid) begin

                check(conn_interval == ri, "Random interval applied");
                check(slave_latency == rl, "Random latency applied");
                check(supervision_timeout == rt, "Random timeout applied");

                check(master_sca_ppm == test_sca, "Random SCA applied");
                check(local_rx_clock_ppm == test_local_ppm,
                      "Random local ppm applied");
                check(local_rx_jitter_us == test_jitter,
                      "Random jitter applied");
                check(device_sep_m == test_distance,
                      "Random distance applied");
                check(role_central == test_role,
                      "Random role applied");

            end
            else begin
                check_active_unchanged;
            end

        end

        // ============================================
        // FINAL SUMMARY
        // ============================================

        $display("\n======================================");
        $display("M0 TIM_CFG_REGS TEST SUMMARY");
        $display("======================================");
        $display("Total checks : %0d", tests);
        $display("Passed       : %0d", tests-errors);
        $display("Failed       : %0d", errors);

        if (errors == 0)
            $display("M0 ALL TESTS PASSED");
        else
            $display("M0 TESTBENCH FAILED");

        $display("======================================");

        #20;
        $finish;

    end

endmodule

*/



module tb_tim_cfg_regs;

    // ------------------------------------------------
    // DUT INPUTS
    // ------------------------------------------------

    reg clk;
    reg rst_n;

    reg new_params;
    reg swap_params;

    reg [11:0] conn_interval_in;
    reg [8:0]  slave_latency_in;
    reg [11:0] supervision_timeout_in;

    reg [2:0] master_sca_code_in;

    reg [15:0] local_rx_clock_ppm_in;
    reg [15:0] local_rx_jitter_us_in;
    reg [31:0] device_sep_m_in;

    reg role_central_in;

    // ------------------------------------------------
    // DUT OUTPUTS
    // ------------------------------------------------

    wire [11:0] conn_interval;
    wire [8:0]  slave_latency;
    wire [11:0] supervision_timeout;

    wire [2:0] master_sca_code;
    wire [9:0] master_sca_ppm;

    wire [15:0] local_rx_clock_ppm;
    wire [15:0] local_rx_jitter_us;
    wire [31:0] device_sep_m;

    wire role_central;
    wire cfg_invalid;
    wire pending_valid;

    // ------------------------------------------------
    // TEST COUNTERS
    // ------------------------------------------------

    integer total_checks = 0;
    integer fail_count = 0;
    integer tc_start_fail;

    integer sca_i;

    reg [2:0] prev_sca_code;

    // ------------------------------------------------
    // DUT INSTANTIATION
    // ------------------------------------------------

    tim_cfg_regs dut (
        .clk(clk),
        .rst_n(rst_n),

        .new_params(new_params),
        .swap_params(swap_params),

        .conn_interval_in(conn_interval_in),
        .slave_latency_in(slave_latency_in),
        .supervision_timeout_in(supervision_timeout_in),

        .master_sca_code_in(master_sca_code_in),

        .local_rx_clock_ppm_in(local_rx_clock_ppm_in),
        .local_rx_jitter_us_in(local_rx_jitter_us_in),
        .device_sep_m_in(device_sep_m_in),

        .role_central_in(role_central_in),

        .conn_interval(conn_interval),
        .slave_latency(slave_latency),
        .supervision_timeout(supervision_timeout),

        .master_sca_code(master_sca_code),
        .master_sca_ppm(master_sca_ppm),

        .local_rx_clock_ppm(local_rx_clock_ppm),
        .local_rx_jitter_us(local_rx_jitter_us),
        .device_sep_m(device_sep_m),

        .role_central(role_central),

        .cfg_invalid(cfg_invalid),
        .pending_valid(pending_valid)
    );

    // ------------------------------------------------
    // CLOCK GENERATION
    // ------------------------------------------------

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ------------------------------------------------
    // EXPECTED SCA DECODER
    // ------------------------------------------------

    function [9:0] expected_sca_ppm;
        input [2:0] code;

        begin
            case (code)

                3'b000: expected_sca_ppm = 10'd500;
                3'b001: expected_sca_ppm = 10'd250;
                3'b010: expected_sca_ppm = 10'd150;
                3'b011: expected_sca_ppm = 10'd100;
                3'b100: expected_sca_ppm = 10'd75;
                3'b101: expected_sca_ppm = 10'd50;
                3'b110: expected_sca_ppm = 10'd30;
                3'b111: expected_sca_ppm = 10'd20;

                default: expected_sca_ppm = 10'd500;

            endcase
        end
    endfunction

    // ------------------------------------------------
    // TESTCASE CONTROL
    // ------------------------------------------------

    task start_tc;
        input [8*60-1:0] tc_name;

        begin
            $display("\n========================================");
            $display("STARTING: %0s", tc_name);
            $display("========================================");

            tc_start_fail = fail_count;
        end
    endtask

    task end_tc;
        input [8*60-1:0] tc_name;

        begin
            if (fail_count == tc_start_fail)
                $display("[PASS] %0s", tc_name);
            else
                $display("[FAIL] %0s", tc_name);
        end
    endtask

    // ------------------------------------------------
    // SELF-CHECKING TASK
    // ------------------------------------------------

    task check_value;
        input [8*60-1:0] signal_name;
        input [63:0] actual;
        input [63:0] expected;

        begin
            total_checks = total_checks + 1;

            if (actual !== expected) begin

                fail_count = fail_count + 1;

                $display("[ERROR] %0s", signal_name);
                $display("        Expected = 0x%h", expected);
                $display("        Actual   = 0x%h", actual);

            end

            else begin

                $display("[PASS] %0s = 0x%h",
                         signal_name, actual);

            end

        end
    endtask

    // ------------------------------------------------
    // RESET TASK
    // ------------------------------------------------

    task reset_dut;

        begin

            @(negedge clk);

            rst_n = 1'b0;

            new_params = 1'b0;
            swap_params = 1'b0;

            conn_interval_in = 12'd0;
            slave_latency_in = 9'd0;
            supervision_timeout_in = 12'd0;

            master_sca_code_in = 3'b000;

            local_rx_clock_ppm_in = 16'd0;
            local_rx_jitter_us_in = 16'd0;
            device_sep_m_in = 32'd0;

            role_central_in = 1'b0;

            repeat (2) @(posedge clk);

            #1;
            rst_n = 1'b1;

            @(posedge clk);
            #1;

        end

    endtask

    // ------------------------------------------------
    // APPLY NEW CONFIGURATION
    // ------------------------------------------------

    task apply_config;

        input [11:0] interval;
        input [8:0] latency;
        input [11:0] timeout;

        input [2:0] sca_code;

        input [15:0] local_ppm;
        input [15:0] jitter;
        input [31:0] distance;

        input role;

        begin

            @(negedge clk);

            conn_interval_in = interval;
            slave_latency_in = latency;
            supervision_timeout_in = timeout;

            master_sca_code_in = sca_code;

            local_rx_clock_ppm_in = local_ppm;
            local_rx_jitter_us_in = jitter;
            device_sep_m_in = distance;

            role_central_in = role;

            new_params = 1'b1;

            @(posedge clk);
            #1;

            new_params = 1'b0;

        end

    endtask

    // ------------------------------------------------
    // SWAP CONFIGURATION
    // ------------------------------------------------

    task do_swap;

        begin

            @(negedge clk);

            swap_params = 1'b1;

            @(posedge clk);
            #1;

            swap_params = 1'b0;

        end

    endtask

    // ------------------------------------------------
    // MAIN TEST SEQUENCE
    // ------------------------------------------------

    initial begin

        rst_n = 1'b0;

        new_params = 1'b0;
        swap_params = 1'b0;

        conn_interval_in = 12'd0;
        slave_latency_in = 9'd0;
        supervision_timeout_in = 12'd0;

        master_sca_code_in = 3'b000;

        local_rx_clock_ppm_in = 16'd0;
        local_rx_jitter_us_in = 16'd0;
        device_sep_m_in = 32'd0;

        role_central_in = 1'b0;

        prev_sca_code = 3'b000;

        // ============================================
        // TC01: RESET CONFIGURATION
        // ============================================

        start_tc("TC01 RESET CONFIGURATION");

        reset_dut();

        check_value("Default interval", conn_interval, 24);
        check_value("Default latency", slave_latency, 0);
        check_value("Default timeout", supervision_timeout, 100);

        check_value("Default SCA code", master_sca_code, 3'b000);
        check_value("Default SCA ppm", master_sca_ppm, 500);

        check_value("Default local ppm", local_rx_clock_ppm, 0);
        check_value("Default jitter", local_rx_jitter_us, 0);
        check_value("Default distance", device_sep_m, 0);

        check_value("Default role", role_central, 0);
        check_value("Pending valid", pending_valid, 0);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC01");

        // ============================================
        // TC02: MINIMUM CONNECTION INTERVAL
        // ============================================

        start_tc("TC02 MINIMUM CONNECTION INTERVAL");

        reset_dut();

        apply_config(6, 0, 10, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC02");

        // ============================================
        // TC03: INTERVAL BELOW MINIMUM
        // ============================================

        start_tc("TC03 INTERVAL BELOW MINIMUM");

        reset_dut();

        apply_config(5, 0, 100, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 0);
        check_value("Config invalid", cfg_invalid, 1);

        end_tc("TC03");

        // ============================================
        // TC04: MAXIMUM CONNECTION INTERVAL
        // ============================================

        start_tc("TC04 MAXIMUM CONNECTION INTERVAL");

        reset_dut();

        apply_config(3200, 0, 801, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC04");

        // ============================================
        // TC05: INTERVAL ABOVE MAXIMUM
        // ============================================

        start_tc("TC05 INTERVAL ABOVE MAXIMUM");

        reset_dut();

        apply_config(3201, 0, 1000, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 0);
        check_value("Config invalid", cfg_invalid, 1);

        end_tc("TC05");

        // ============================================
        // TC06: ZERO SLAVE LATENCY
        // ============================================

        start_tc("TC06 ZERO SLAVE LATENCY");

        reset_dut();

        apply_config(24, 0, 100, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC06");

        // ============================================
        // TC07: MAXIMUM SLAVE LATENCY
        // ============================================

        start_tc("TC07 SLAVE LATENCY 499");

        reset_dut();

        // 500 * 6 = 3000
        // 4 * 751 = 3004
        // 3000 < 3004 : VALID

        apply_config(6, 499, 751, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC07");

        // ============================================
        // TC08: SLAVE LATENCY ABOVE MAXIMUM
        // ============================================

        start_tc("TC08 SLAVE LATENCY 500");

        reset_dut();

        apply_config(6, 500, 1000, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 0);
        check_value("Config invalid", cfg_invalid, 1);

        end_tc("TC08");

        // ============================================
        // TC09: MINIMUM SUPERVISION TIMEOUT
        // ============================================

        start_tc("TC09 MINIMUM SUPERVISION TIMEOUT");

        reset_dut();

        apply_config(6, 0, 10, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC09");

        // ============================================
        // TC10: MAXIMUM SUPERVISION TIMEOUT
        // ============================================

        start_tc("TC10 MAXIMUM SUPERVISION TIMEOUT");

        reset_dut();

        apply_config(3200, 0, 3200, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC10");

        // ============================================
        // TC11: EXACT TIMEOUT BOUNDARY
        // ============================================

        start_tc("TC11 EXACT TIMEOUT BOUNDARY");

        reset_dut();

        // lhs = 40
        // rhs = 40
        // Strict comparison fails.

        apply_config(40, 0, 10, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 0);
        check_value("Config invalid", cfg_invalid, 1);

        end_tc("TC11");

        // ============================================
        // TC12: TIMEOUT JUST ABOVE BOUNDARY
        // ============================================

        start_tc("TC12 TIMEOUT ABOVE BOUNDARY");

        reset_dut();

        // lhs = 39
        // rhs = 40
        // Strict comparison passes.

        apply_config(39, 0, 10, 3'b000, 0, 0, 0, 0);

        check_value("Pending valid", pending_valid, 1);
        check_value("Config invalid", cfg_invalid, 0);

        end_tc("TC12");

        // ============================================
        // TC13: INVALID CONFIGURATION FOLLOWED BY SWAP
        // ============================================

        start_tc("TC13 INVALID CONFIGURATION SWAP");

        reset_dut();

        apply_config(5, 0, 100, 3'b000, 0, 0, 0, 0);

        do_swap();

        check_value("Active interval unchanged", conn_interval, 24);
        check_value("Active latency unchanged", slave_latency, 0);
        check_value("Active timeout unchanged", supervision_timeout, 100);
        check_value("Pending valid", pending_valid, 0);

        end_tc("TC13");

        // ============================================
        // TC14: VALID CONFIGURATION FOLLOWED BY SWAP
        // ============================================

        start_tc("TC14 VALID CONFIGURATION SWAP");

        reset_dut();

        apply_config(12, 3, 100,
                     3'b001, 100, 20, 1000, 1);

        check_value("Pending valid before swap", pending_valid, 1);

        check_value("Old active interval before swap", conn_interval, 24);
        check_value("Old active SCA before swap", master_sca_code, 3'b000);
        check_value("Old active SCA ppm before swap", master_sca_ppm, 500);

        do_swap();

        check_value("Active interval", conn_interval, 12);
        check_value("Active latency", slave_latency, 3);
        check_value("Active timeout", supervision_timeout, 100);

        check_value("Active SCA code", master_sca_code, 3'b001);
        check_value("Active SCA ppm", master_sca_ppm, 250);

        check_value("Active local ppm", local_rx_clock_ppm, 100);
        check_value("Active jitter", local_rx_jitter_us, 20);
        check_value("Active distance", device_sep_m, 1000);

        check_value("Active role", role_central, 1);
        check_value("Pending valid after swap", pending_valid, 0);

        end_tc("TC14");

        // ============================================
        // TC15: NEW CONFIGURATION WHILE PENDING
        // ============================================

        start_tc("TC15 PENDING CONFIGURATION OVERWRITE");

        reset_dut();

        apply_config(12, 0, 100,
                     3'b000, 100, 10, 100, 0);

        check_value("First pending valid", pending_valid, 1);

        apply_config(24, 2, 100,
                     3'b010, 200, 20, 200, 1);

        check_value("Second pending valid", pending_valid, 1);

        do_swap();

        check_value("Latest interval", conn_interval, 24);
        check_value("Latest latency", slave_latency, 2);
        check_value("Latest timeout", supervision_timeout, 100);

        check_value("Latest SCA code", master_sca_code, 3'b010);
        check_value("Latest SCA ppm", master_sca_ppm, 150);

        check_value("Latest local ppm", local_rx_clock_ppm, 200);
        check_value("Latest jitter", local_rx_jitter_us, 20);
        check_value("Latest distance", device_sep_m, 200);

        check_value("Latest role", role_central, 1);

        end_tc("TC15");

        // ============================================
        // TC16: RESET DURING PENDING CONFIGURATION
        // ============================================

        start_tc("TC16 RESET DURING PENDING");

        reset_dut();

        apply_config(12, 2, 100,
                     3'b001, 100, 20, 500, 1);

        check_value("Pending before reset", pending_valid, 1);

        reset_dut();

        check_value("Pending cleared", pending_valid, 0);
        check_value("Error cleared", cfg_invalid, 0);

        check_value("Active interval reset", conn_interval, 24);
        check_value("Active latency reset", slave_latency, 0);
        check_value("Active timeout reset", supervision_timeout, 100);

        check_value("Active SCA code reset", master_sca_code, 3'b000);
        check_value("Active SCA ppm reset", master_sca_ppm, 500);

        check_value("Active role reset", role_central, 0);

        end_tc("TC16");

        // ============================================
        // TC17: CENTRAL ROLE
        // ============================================

        start_tc("TC17 CENTRAL ROLE CONFIGURATION");

        reset_dut();

        apply_config(24, 0, 100,
                     3'b000, 100, 20, 1000, 1);

        do_swap();

        check_value("Central role", role_central, 1);

        end_tc("TC17");

        // ============================================
        // TC18: PERIPHERAL ROLE
        // ============================================

        start_tc("TC18 PERIPHERAL ROLE CONFIGURATION");

        reset_dut();

        apply_config(24, 0, 100,
                     3'b000, 100, 20, 1000, 0);

        do_swap();

        check_value("Peripheral role", role_central, 0);

        end_tc("TC18");

        // ============================================
        // TC19: ALL EIGHT SCA CODES
        // ============================================

        start_tc("TC19 ALL EIGHT SCA CODES");

        reset_dut();

        for (sca_i = 0; sca_i < 8; sca_i = sca_i + 1) begin

            $display("\nTesting SCA code = %03b", sca_i[2:0]);

            // Save the currently active SCA code
            prev_sca_code = master_sca_code;

            apply_config(
                24,
                0,
                100,
                sca_i[2:0],
                100,
                20,
                1000,
                0
            );

            check_value("SCA pending valid",
                        pending_valid, 1);

            // Active SCA must remain unchanged before swap
            check_value("Active SCA before swap",
                        master_sca_code, prev_sca_code);

            do_swap();

            check_value("Active SCA code",
                        master_sca_code, sca_i);

            check_value("Decoded SCA ppm",
                        master_sca_ppm,
                        expected_sca_ppm(sca_i[2:0]));

            check_value("Pending cleared after SCA swap",
                        pending_valid, 0);

        end

        end_tc("TC19");

        // ============================================
        // TC20: MAXIMUM JITTER AND DISTANCE
        // ============================================

        start_tc("TC20 MAXIMUM JITTER AND DISTANCE");

        reset_dut();

        apply_config(
            24,
            0,
            100,
            3'b000,
            16'hFFFF,
            16'hFFFF,
            32'hFFFFFFFF,
            0
        );

        check_value("Pending valid", pending_valid, 1);

        do_swap();

        check_value("Maximum local ppm",
                    local_rx_clock_ppm, 16'hFFFF);

        check_value("Maximum jitter",
                    local_rx_jitter_us, 16'hFFFF);

        check_value("Maximum distance",
                    device_sep_m, 32'hFFFFFFFF);

        end_tc("TC20");

        // ============================================
        // FINAL SUMMARY
        // ============================================

        $display("\n");
        $display("========================================");
        $display("       TIM_CFG_REGS TEST SUMMARY");
        $display("========================================");

        $display("Total checks : %0d", total_checks);
        $display("Passed checks: %0d", total_checks - fail_count);
        $display("Failed checks: %0d", fail_count);

        if (fail_count == 0)
            $display("FINAL RESULT: ALL TESTS PASSED");
        else
            $display("FINAL RESULT: TESTS FAILED");

        $display("========================================");

        #20;
        $finish;

    end

endmodule

