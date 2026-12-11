module tb_tx_mapper;
  import dll_pkg::*;
  logic clk=0, rst_n=0, init=0, take=0;
  logic [CNT_W-1:0] cnt_min=0, cnt_max=7, counter;
  logic [15:0] line_min=0, line_max=15;
  logic [CNT_W-1:0] mask[N_LINES], cmp[N_LINES];
  logic [5:0] id[N_LINES], sel_id; logic ready;
  int errs=0;
  tx_mapper dut(.clk,.rst_n,.init,.take,.cnt_min,.cnt_max,.line_min,.line_max,
    .map_mask(mask),.map_cmp(cmp),.map_id(id),.counter,.sel_id,.ready);
  always #5 clk=~clk;
  task automatic step_take(input [5:0] exp_id, input string n);
    @(posedge clk); wait(ready); #1;
    if (sel_id!==exp_id) begin errs++; $display("FAIL %s: got %0d exp %0d cnt=%0d",n,sel_id,exp_id,counter); end
    take=1; @(posedge clk); #1 take=0;
  endtask
  initial begin
    for (int i=0;i<N_LINES;i++) begin mask[i]=0; cmp[i]=16'hFFFF; id[i]=0; end
    mask[0]=16'h0001; cmp[0]=16'h0001; id[0]=6'd5;   // odd counters -> 5
    mask[1]=16'h0003; cmp[1]=16'h0000; id[1]=6'd9;   // multiples of 4 -> 9
    // counter 2,6 matches nothing -> 0
    repeat(3) @(posedge clk); rst_n=1; init=1; @(posedge clk); #1 init=0;
    step_take(9,"c0"); step_take(5,"c1"); step_take(0,"c2"); step_take(5,"c3");
    step_take(9,"c4"); step_take(5,"c5"); step_take(0,"c6"); step_take(5,"c7");
    step_take(9,"wrap c0");                       // cnt_max wraps to cnt_min
    line_max=0; @(posedge clk); @(posedge clk);   // only line 0 active
    step_take(5,"line0 only, c1");                // counter 1 matches line 0
    line_min=1; line_max=1; @(posedge clk); @(posedge clk);
    step_take(0,"line1 only, c2");               // counter 2: line 1 needs (c&3)==0 -> no match -> 0
    $display("%s (%0d errors)", errs==0?"MAPPER OK":"MAPPER FAIL", errs); $finish;
  end
endmodule
