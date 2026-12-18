`timescale 1ns / 1ps
module tb_accum_clear_valid;
    logic clk=0, rst_n=0, en=1, clr=0, first=0, last=0, valid=0;
    logic [7:0] data=0;
    wire out_valid;
    wire [7:0] out_data;
    accum_bank #(.LANES(1), .ACC_W(8), .DEPTH(4)) dut(
        clk,rst_n,en,clr,first,last,valid,data,out_valid,out_data);
    always #5 clk=~clk;

    task drive(input logic c, v, f, l, input logic [7:0] d);
        @(negedge clk);
        clr=c; valid=v; first=f; last=l; data=d;
        @(posedge clk); #1;
    endtask

    initial begin
        @(negedge clk); rst_n=1;
        drive(1,0,1,0,0);
        drive(0,1,1,0,10);
        drive(0,1,1,0,20);
        drive(0,0,1,0,0);
        // The first beat and pass clear may arrive together.
        drive(1,1,0,1,1);
        drive(0,1,0,1,2);
        if (!out_valid || out_data !== 8'd11) $fatal(1,"expected first accumulated row 11, got %0d",out_data);
        drive(0,0,0,1,0);
        if (!out_valid || out_data !== 8'd22) $fatal(1,"expected second accumulated row 22, got %0d",out_data);
        drive(0,0,0,1,0);
        if (out_valid) $fatal(1,"unexpected output");
        $display("RESULT: PASS");
        $finish;
    end
endmodule
