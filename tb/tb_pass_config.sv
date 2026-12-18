`timescale 1ns / 1ps
`default_nettype none
module tb_pass_config;
    logic clk = 0;
    always #5 clk = ~clk;
    logic rst_n = 0, start = 0;
    logic [15:0] m_len = 0, mult = 0;
    logic [5:0] shift = 0;
    logic relu = 0;
    logic [31:0] bias = 0;
    logic w_valid = 0, a_valid = 0;
    logic y_ready = 0;
    logic [7:0] a_data = 0;
    wire busy, done, w_ready, a_ready, y_valid, y_last;
    wire [7:0] y_data;
    int seen = 0, failures = 0;

    systolic_tile #(.ROWS(1), .COLS(1), .MAX_M(8)) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .first_pass(1'b1),
        .last_pass(1'b1), .cfg_m_len(m_len), .cfg_mult(mult),
        .cfg_shift(shift), .cfg_relu(relu), .cfg_bias(bias),
        .busy(busy), .done(done), .w_valid(w_valid), .w_ready(w_ready),
        .w_data(8'd2), .a_valid(a_valid), .a_ready(a_ready), .a_data(a_data),
        .y_valid(y_valid), .y_ready(y_ready), .y_data(y_data),
        .y_last(y_last), .sat_hit()
    );

    always @(posedge clk) if (rst_n && y_valid && y_ready) begin
        case (seen)
            0: if ({y_last, y_data} !== {1'b0, 8'hfe}) failures++;
            1: if ({y_last, y_data} !== {1'b1, 8'h07}) failures++;
            2: if ({y_last, y_data} !== {1'b1, 8'h00}) failures++;
            default: failures++;
        endcase
        $display("  beat %0d: y=%0d last=%b", seen, $signed(y_data), y_last);
        seen++;
    end

    task automatic begin_pass(input logic [15:0] len, scale,
                              input logic [5:0] sh,
                              input logic use_relu,
                              input logic [31:0] b);
        @(negedge clk);
        m_len = len; mult = scale; shift = sh; relu = use_relu; bias = b;
        start = 1;
        @(negedge clk);
        // New values presented while busy, with start still asserted:
        // neither an unqualified config sample nor a restart is allowed.
        if (!$test$plusargs("stable_len")) m_len = 7;
        mult = 19; shift = 5; relu = !use_relu; bias = 42;
        @(negedge clk);
        start = 0;
        w_valid = 1;
        do @(posedge clk); while (!w_ready);
        @(negedge clk);
        w_valid = 0;
    endtask

    task automatic put_a(input logic [7:0] value);
        @(negedge clk);
        a_data = value; a_valid = 1;
        do @(posedge clk); while (!a_ready);
        @(negedge clk);
        a_valid = 0;
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1;
        // ((-1 * 2 - 1) * 3 + 2) >>> 2 = -2; (5 * 2 - 1) -> 7.
        begin_pass(2, 3, 2, 0, -32'd1);
        put_a(-8'd1); put_a(8'd5);
        // Finish the pass without consuming its two queued outputs.
        @(posedge done);
        begin_pass(1, 2, 1, 1, -32'd5);
        put_a(8'd1);
        @(negedge clk);
        y_ready = 1;
        @(posedge done);
        repeat (4) @(negedge clk);
        if (seen != 3 || failures != 0)
            $fatal(1, "RESULT: FAIL (%0d mismatches, %0d beats)", failures, seen);
        $display("    RESULT: PASS");
        $finish;
    end

    initial begin
        #50000;
        $fatal(1, "RESULT: FAIL (timeout, %0d beats observed)", seen);
    end
endmodule
`default_nettype wire
