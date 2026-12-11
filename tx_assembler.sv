// Container assembler. Collects the client payload into a staging buffer, then streams
// header + payload to PLP_TX. A short payload is zero padded; `zero` sends an all-zero container.
module tx_assembler
  import dll_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,
  input  logic        begin_i,        // reply accepted: start collecting
  input  logic [9:0]  slot_bytes,     // requested payload size
  input  logic        pl_valid,
  input  logic [7:0]  pl_data,
  input  logic        pl_last,
  output logic        payload_done,
  input  logic        emit,
  input  logic        zero,
  input  logic [47:0] hdr,
  input  logic        hdr_ext,
  output logic        done,
  output logic        plp_tx_valid,
  output logic [7:0]  plp_tx_data,
  output logic        plp_tx_last,
  input  logic        plp_tx_ready,
  output logic        err_len         // payload shorter or longer than the requested size
);
  logic [7:0] mem [MAX_PAYLOAD];
  logic [9:0] wr_cnt, exp_bytes;
  logic       collecting;
  logic       em_hdr, em_pay;
  logic [9:0] idx;
  logic [2:0] hlen;
  logic       zero_q;

  // ---------------- collect ----------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_cnt <= '0; exp_bytes <= '0; collecting <= 1'b0; payload_done <= 1'b0; err_len <= 1'b0;
    end else begin
      payload_done <= 1'b0;
      err_len      <= 1'b0;
      if (begin_i) begin
        wr_cnt <= '0; exp_bytes <= slot_bytes; collecting <= 1'b1;
      end else if (collecting && pl_valid) begin
        if (wr_cnt < exp_bytes) mem[wr_cnt] <= pl_data;
        wr_cnt <= wr_cnt + 10'd1;
        if (pl_last || (wr_cnt + 10'd1 >= exp_bytes)) begin
          collecting   <= 1'b0;
          payload_done <= 1'b1;
          if (wr_cnt + 10'd1 != exp_bytes) err_len <= 1'b1;
        end
      end
    end
  end

  // ---------------- emit ----------------
  logic [7:0] hdr_byte;
  always_comb begin
    hdr_byte = hdr[8*idx[2:0] +: 8];
    if (idx > 10'd5) hdr_byte = 8'd0;
  end

  assign plp_tx_valid = em_hdr | em_pay;
  always_comb begin
    plp_tx_data = 8'd0;
    if (!zero_q) begin
      if (em_hdr)                          plp_tx_data = hdr_byte;
      else if (em_pay && idx < wr_cnt && idx < exp_bytes) plp_tx_data = mem[idx];
    end
  end
  assign plp_tx_last = em_pay && (idx + 10'd1 == exp_bytes);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      em_hdr <= 1'b0; em_pay <= 1'b0; idx <= '0; hlen <= 3'd4; done <= 1'b0; zero_q <= 1'b0;
    end else begin
      done <= 1'b0;
      if (emit && !em_hdr && !em_pay) begin
        em_hdr <= 1'b1; idx <= '0; hlen <= hdr_ext ? 3'd6 : 3'd4; zero_q <= zero;
      end else if (plp_tx_valid && plp_tx_ready) begin
        if (em_hdr) begin
          if (idx + 10'd1 == {7'd0, hlen}) begin em_hdr <= 1'b0; em_pay <= 1'b1; idx <= '0; end
          else idx <= idx + 10'd1;
        end else begin
          if (plp_tx_last) begin em_pay <= 1'b0; done <= 1'b1; idx <= '0; end
          else idx <= idx + 10'd1;
        end
      end
    end
  end
endmodule
