// Mapper (5.2.3): time-slot scheduler. One evaluation per container transmit opportunity.
// Lookahead (proposal): the table is scanned continuously for the current Counter, so the
// result is ready (`ready`) before the slot sequencer asks for it.
module tx_mapper
  import dll_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,
  input  logic              init,        // Mapper Initialization: Counter <= CounterMin
  input  logic              take,        // consume the current evaluation, advance Counter
  input  logic [CNT_W-1:0]  cnt_min,
  input  logic [CNT_W-1:0]  cnt_max,
  input  logic [15:0]       line_min,
  input  logic [15:0]       line_max,
  input  logic [CNT_W-1:0]  map_mask [N_LINES],
  input  logic [CNT_W-1:0]  map_cmp  [N_LINES],
  input  logic [5:0]        map_id   [N_LINES],
  output logic [CNT_W-1:0]  counter,
  output logic [5:0]        sel_id,
  output logic              ready
);
  // Priority match: first line whose (Counter AND BitMask) == CompareValue wins (5.2.3.3).
  // Default when no line matches is DLP_TX_ID 0 (OAM).
  logic [5:0] f_id;
  always_comb begin
    logic found;
    found = 1'b0;
    f_id  = 6'd0;
    for (int i = 0; i < N_LINES; i++) begin
      if (!found && (16'(i) >= line_min) && (16'(i) <= line_max) &&
          ((counter & map_mask[i]) == map_cmp[i])) begin
        f_id  = map_id[i];
        found = 1'b1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      counter <= '0;
      sel_id  <= 6'd0;
      ready   <= 1'b0;
    end else if (init) begin
      counter <= cnt_min;
      ready   <= 1'b0;
    end else if (take && ready) begin
      counter <= (counter >= cnt_max) ? cnt_min : counter + 1'b1;
      ready   <= 1'b0;
    end else begin
      sel_id  <= f_id;
      ready   <= 1'b1;
    end
  end
endmodule
