// Isolated bit-exact MAC and shadow-weight protocol test. No DUT internals.
`timescale 1ns/1ps
`default_nettype none
module tb_mac_pe;
    logic clk=0;
    always #5 clk=~clk;
    logic rst_n, en, w_shift, w_commit, v_in;
    logic signed [7:0] w_in, a_in;
    logic signed [31:0] s_in;
    wire signed [7:0] w_out, a_out;
    wire signed [31:0] s_out;
    wire v_out;
    mac_pe dut(.*);

    integer shadow=0, active=0, a_ref=0;
    logic signed [31:0] s_ref=0;
    logic v_ref=0;
    logic [31:0] rng=32'h7a7515cb;
    integer checks=0, products=0, stalls=0, simultaneous=0;
    function automatic [31:0] next_rng(input [31:0] x);
        next_rng = x ^ (x << 13);
        next_rng = next_rng ^ (next_rng >> 17);
        next_rng = next_rng ^ (next_rng << 5);
    endfunction
    task automatic step(input logic reset_n, enable, shift, commit,
                        input integer weight, activation,
                        input logic signed [31:0] sum,
                        input logic valid);
        integer previous_shadow;
        longint signed reference;
        begin
            @(negedge clk);
            rst_n=reset_n; en=enable; w_shift=shift; w_commit=commit;
            w_in=8'(weight); a_in=8'(activation); s_in=sum; v_in=valid;
            @(posedge clk);
            if (!reset_n) begin
                shadow=0; active=0; a_ref=0; s_ref=0; v_ref=0;
            end else if (enable) begin
                // Golden arithmetic is 64-bit here; truncate only at output.
                reference = longint'(sum) + longint'(activation)*longint'(active);
                s_ref=32'(reference); a_ref=activation; v_ref=valid;
                previous_shadow=shadow;
                if (shift) shadow=weight;
                if (commit) active=previous_shadow;
                if (shift && commit) simultaneous++;
            end else stalls++;
            #1;
            if ($signed(w_out)!==shadow || $signed(a_out)!==a_ref ||
                s_out!==s_ref || v_out!==v_ref)
                $fatal(1,"PE mismatch check=%0d shadow=%0d/%0d activation=%0d/%0d sum=%h/%h valid=%b/%b",
                       checks,w_out,shadow,a_out,a_ref,s_out,s_ref,v_out,v_ref);
            checks++;
        end
    endtask
    initial begin
        rst_n=0; en=0; w_shift=0; w_commit=0; v_in=0;
        w_in=0; a_in=0; s_in=0;
        step(0,0,0,0,0,0,0,0);
        // Exhaust all 65,536 signed 8x8 products with wraparound near both
        // INT32 boundaries. Shift/commit are separate transactions here.
        for (int w=-128; w<128; w++) begin
            step(1,1,1,0,w,0,0,0);
            step(1,1,0,1,0,0,0,0);
            for (int a=-128; a<128; a++) begin
                step(1,1,0,0,0,a,(a&1) ? 32'sh7ffffff0 : 32'sh80000010,1);
                products++;
            end
        end
        // Deterministic randomized shadow shift, commit, stalls, valid and reset.
        for (int i=0;i<4096;i++) begin
            rng=next_rng(rng);
            step((i%257)!=0,rng[0],rng[1],rng[2],
                 integer'($signed(rng[10:3])),integer'($signed(rng[18:11])),
                 $signed(rng),rng[19]);
        end
        if (products!=65536 || stalls<100 || simultaneous<100)
            $fatal(1,"Incomplete coverage");
        $display("MAC checks=%0d products=%0d stalls=%0d simultaneous=%0d",
                 checks,products,stalls,simultaneous);
        $display("    RESULT: PASS");
        $finish;
    end
    initial begin #1_000_000; $fatal(1,"timeout"); end
endmodule
`default_nettype wire
