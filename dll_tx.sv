// DLL transmit chain: Mapper + slot sequencer + header generator + container assembler.
module dll_tx
  import dll_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,
  input  logic              mode_run,
  input  logic              map_init,
  // PLP_TX
  input  logic              plp_tx_next_block,
  output logic              plp_tx_valid,
  output logic [7:0]        plp_tx_data,
  output logic              plp_tx_last,
  input  logic              plp_tx_ready,
  // DLP_TX shared bus
  output logic              dlp_slot_req,
  output logic [5:0]        dlp_slot_id,
  output size_e             dlp_slot_size,
  output logic [9:0]        dlp_slot_bytes,
  input  logic              dlp_resp_valid,
  input  tx_kind_e          dlp_resp_kind,
  input  logic [4:0]        dlp_oam_tgt,
  input  logic [4:0]        dlp_oam_pkt,
  input  logic              dlp_oam_nd,
  input  logic [4:0]        dlp_oam_tgts [3],
  input  logic [47:0]       dlp_fwd_hdr,
  input  logic              dlp_fwd_ext,
  input  logic              dlp_pl_valid,
  input  logic [7:0]        dlp_pl_data,
  input  logic              dlp_pl_last,
  // configuration and tables
  input  logic [4:0]        node_id,
  input  logic              downstream,
  input  logic              sec_enabled,
  input  logic              key_switch,
  input  logic [CNT_W-1:0]  cnt_min,
  input  logic [CNT_W-1:0]  cnt_max,
  input  logic [15:0]       line_min,
  input  logic [15:0]       line_max,
  input  logic [CNT_W-1:0]  map_mask [N_LINES],
  input  logic [CNT_W-1:0]  map_cmp  [N_LINES],
  input  logic [5:0]        map_id   [N_LINES],
  input  logic [4:0]        tx_tgt   [N_DLP][4],
  input  logic [N_DLP-1:0]  tx_is_mc,
  output logic [CNT_W-1:0]  map_counter,
  // packet ID counters
  output logic [5:0]        tx_pid_rd_id,
  input  logic [7:0]        tx_pid_rd_val,
  output logic              tx_pid_inc,
  output logic [5:0]        tx_pid_inc_id,
  // security shim
  output logic              sec_req,
  input  logic              sec_rsp_valid,
  input  logic              sec_rsp_ok,
  // status
  output logic              err_len
);
  logic [5:0] sel_id;
  logic       map_ready, map_take;
  tx_kind_e   cur_kind;
  logic [5:0] cur_id;
  logic       resp_accept, asm_payload_done, asm_emit, asm_zero, asm_done;

  tx_mapper u_map (
    .clk, .rst_n, .init(map_init), .take(map_take), .cnt_min, .cnt_max, .line_min, .line_max,
    .map_mask, .map_cmp, .map_id, .counter(map_counter), .sel_id, .ready(map_ready));

  tx_slot_seq u_seq (
    .clk, .rst_n, .mode_run, .plp_tx_next_block,
    .map_id(sel_id), .map_ready, .map_take,
    .downstream, .sec_enabled, .tx_is_mc,
    .dlp_slot_req, .dlp_slot_id, .dlp_slot_size, .dlp_slot_bytes,
    .dlp_resp_valid, .dlp_resp_kind, .cur_kind, .resp_accept,
    .asm_payload_done, .asm_emit, .asm_zero, .asm_done,
    .sec_req, .sec_rsp_valid, .sec_rsp_ok, .cur_id);

  // Latch the reply sideband when the reply is accepted; the header is built from it at emit.
  logic [4:0]  oam_tgt_q, oam_tgts_q [3];
  logic        oam_nd_q, fwd_ext_q;
  logic [47:0] fwd_hdr_q;
  logic [4:0]  pkt_q;
  assign tx_pid_rd_id  = cur_id;
  assign tx_pid_inc    = resp_accept && (dlp_resp_kind == K_DATA);
  assign tx_pid_inc_id = cur_id;
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      oam_tgt_q <= '0; oam_nd_q <= 1'b0; fwd_ext_q <= 1'b0; fwd_hdr_q <= '0; pkt_q <= '0;
      for (int i = 0; i < 3; i++) oam_tgts_q[i] <= '0;
    end else if (resp_accept) begin
      oam_tgt_q <= dlp_oam_tgt; oam_nd_q <= dlp_oam_nd;
      for (int i = 0; i < 3; i++) oam_tgts_q[i] <= dlp_oam_tgts[i];
      fwd_hdr_q <= dlp_fwd_hdr; fwd_ext_q <= dlp_fwd_ext;
      // ASE: increment the full packet counter first, use its lower 5 bits (5.2.2.4)
      pkt_q <= (dlp_resp_kind == K_OAM) ? dlp_oam_pkt : (tx_pid_rd_val[4:0] + 5'd1);
    end
  end

  logic [47:0] hdr;
  logic        hdr_ext;
  tx_hdr_gen u_hdr (
    .kind(cur_kind), .dlp_id(cur_id), .node_id, .key_switch,
    .ase_tgt(tx_tgt[cur_id]), .pkt_id(pkt_q),
    .oam_tgt(oam_tgt_q), .oam_nd(oam_nd_q), .oam_tgts(oam_tgts_q),
    .fwd_hdr(fwd_hdr_q), .fwd_ext(fwd_ext_q), .hdr, .hdr_ext);

  tx_assembler u_asm (
    .clk, .rst_n, .begin_i(resp_accept), .slot_bytes(dlp_slot_bytes),
    .pl_valid(dlp_pl_valid), .pl_data(dlp_pl_data), .pl_last(dlp_pl_last),
    .payload_done(asm_payload_done), .emit(asm_emit), .zero(asm_zero), .hdr, .hdr_ext,
    .done(asm_done), .plp_tx_valid, .plp_tx_data, .plp_tx_last, .plp_tx_ready, .err_len);
  logic unused_pid;
  assign unused_pid = &{1'b0, tx_pid_rd_val[7:5]};
endmodule
