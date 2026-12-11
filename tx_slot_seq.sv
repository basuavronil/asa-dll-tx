// Transmit slot sequencer (5.2.1). One pass per physical-layer block:
//   Mapper evaluation -> DLP_TX.indicateSlot -> reply -> payload -> [security] -> emit.
module tx_slot_seq
  import dll_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,
  input  logic              mode_run,            // Normal Mode: slots may be scheduled
  input  logic              plp_tx_next_block,   // PLP_TX.nextPhyBlock
  // Mapper
  input  logic [5:0]        map_id,
  input  logic              map_ready,
  output logic              map_take,
  // configuration
  input  logic              downstream,
  input  logic              sec_enabled,
  input  logic [N_DLP-1:0]  tx_is_mc,
  // DLP_TX side
  output logic              dlp_slot_req,        // DLP_TX.indicateSlot (one cycle)
  output logic [5:0]        dlp_slot_id,
  output size_e             dlp_slot_size,
  output logic [9:0]        dlp_slot_bytes,
  input  logic              dlp_resp_valid,      // client reply (dataUnit/oamUnit/forwardUnit/yield)
  input  tx_kind_e          dlp_resp_kind,
  output tx_kind_e          cur_kind,
  output logic              resp_accept,         // reply accepted (not a yield)
  // assembler
  input  logic              asm_payload_done,
  output logic              asm_emit,
  output logic              asm_zero,
  input  logic              asm_done,
  // security shim
  output logic              sec_req,
  input  logic              sec_rsp_valid,
  input  logic              sec_rsp_ok,
  output logic [5:0]        cur_id
);
  typedef enum logic [2:0] { S_IDLE, S_POLL, S_WAIT, S_PAY, S_SEC_REQ, S_SEC_WAIT, S_EMIT, S_EMIT_WAIT } st_e;
  st_e st;
  logic pend, zero_q;

  function automatic size_e pick_size(input logic [5:0] id, input logic mc, input logic dn, input logic sec);
    if (id == 6'd0)  return SZ_OAM;
    if (dn) begin
      if (sec) return mc ? SZ_DN_MC_SEC : SZ_DN_P2P_SEC;
      else     return mc ? SZ_DN_MC     : SZ_DN_P2P;
    end else begin
      if (sec) return mc ? SZ_UP_MC_SEC : SZ_UP_P2P_SEC;
      else     return mc ? SZ_UP_MC     : SZ_UP_P2P;
    end
  endfunction

  assign map_take       = (st == S_IDLE) && pend && map_ready && mode_run;
  assign dlp_slot_req   = (st == S_POLL);
  assign dlp_slot_id    = cur_id;
  assign dlp_slot_size  = pick_size(cur_id, tx_is_mc[cur_id], downstream, sec_enabled);
  assign dlp_slot_bytes = size_bytes(dlp_slot_size);
  assign resp_accept    = (st == S_WAIT) && dlp_resp_valid && (dlp_resp_kind != K_YIELD);
  assign sec_req        = (st == S_SEC_REQ);
  assign asm_emit       = (st == S_EMIT);
  assign asm_zero       = zero_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      st <= S_IDLE; pend <= 1'b0; cur_id <= '0; cur_kind <= K_DATA; zero_q <= 1'b0;
    end else begin
      if (!mode_run)               pend <= 1'b0;
      else if (plp_tx_next_block)  pend <= 1'b1;
      case (st)
        S_IDLE: if (map_take) begin
          cur_id <= map_id; pend <= 1'b0; st <= S_POLL;
        end
        S_POLL: st <= S_WAIT;
        S_WAIT: if (dlp_resp_valid) begin
          if (dlp_resp_kind == K_YIELD) begin
            // 5.6.1.4.3: no container for this ASE; OAM is polled instead
            if (cur_id == 6'd0) st <= S_IDLE;
            else begin cur_id <= 6'd0; st <= S_POLL; end
          end else begin
            cur_kind <= dlp_resp_kind; zero_q <= 1'b0; st <= S_PAY;
          end
        end
        S_PAY: if (asm_payload_done) st <= sec_enabled ? S_SEC_REQ : S_EMIT;
        S_SEC_REQ: st <= S_SEC_WAIT;
        S_SEC_WAIT: if (sec_rsp_valid) begin
          zero_q <= !sec_rsp_ok;       // 6.3.2.5: send an all-zero container
          st <= S_EMIT;
        end
        S_EMIT: st <= S_EMIT_WAIT;
        S_EMIT_WAIT: if (asm_done) st <= S_IDLE;
        default: st <= S_IDLE;
      endcase
    end
  end
endmodule
