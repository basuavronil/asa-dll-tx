// Container header generator (5.2.2, Table 5-1). Purely combinational.
// Byte i of the header is hdr[8*i +: 8]; bit numbering follows d_plp_tx<byte><bit>.
module tx_hdr_gen
  import dll_pkg::*;
(
  input  tx_kind_e   kind,
  input  logic [5:0] dlp_id,        // sending DLP_TX_ID (streamID for ASE)
  input  logic [4:0] node_id,
  input  logic       key_switch,
  input  logic [4:0] ase_tgt [4],   // addressing table (3.3.6) for this DLP_TX
  input  logic [4:0] pkt_id,        // lower 5 bits of the packet counter
  input  logic [4:0] oam_tgt,       // OAM: targetID from DLP_TX.oamUnit
  input  logic       oam_nd,        // OAM: Node-Discover (extended header)
  input  logic [4:0] oam_tgts [3],  // OAM: targetID1..3
  input  logic [47:0] fwd_hdr,      // FoFa: complete header supplied by forwardUnit
  input  logic       fwd_ext,       // FoFa: header is the 6-byte form
  output logic [47:0] hdr,
  output logic       hdr_ext        // 1: 6-byte header, 0: 4-byte header
);
  logic [4:0] t0, t1, t2, t3;
  logic [5:0] stream;
  logic [4:0] pid;
  always_comb begin
    t0 = '0; t1 = '0; t2 = '0; t3 = '0; stream = '0; pid = pkt_id; hdr_ext = 1'b0;
    case (kind)
      K_OAM: begin
        stream = 6'd0;
        t0 = oam_tgt;
        if (oam_nd) begin t1 = oam_tgts[0]; t2 = oam_tgts[1]; t3 = oam_tgts[2]; end
        hdr_ext = oam_nd;
      end
      default: begin   // K_DATA (K_FWD overrides the result below)
        stream = dlp_id;
        t0 = ase_tgt[0]; t1 = ase_tgt[1]; t2 = ase_tgt[2]; t3 = ase_tgt[3];
        hdr_ext = (t1 != 5'd0) || (t2 != 5'd0) || (t3 != 5'd0);
      end
    endcase

    hdr = '0;
    hdr[0]     = hdr_ext;                 // HeaderType
    hdr[1]     = key_switch;              // KeySwitch
    hdr[6:2]   = node_id;                 // nodeID
    hdr[7]     = stream[0];               // streamID[0]
    hdr[12:8]  = stream[5:1];             // streamID[5:1]
    hdr[15:13] = t0[2:0];                 // targetID[2:0]
    hdr[17:16] = t0[4:3];                 // targetID[4:3]
    hdr[22:18] = pid;                     // packetID
    if (hdr_ext) begin
      hdr[37:33] = t1;                    // targetID1
      hdr[39:38] = t2[1:0];               // targetID2 low
      hdr[42:40] = t2[4:2];               // targetID2 high
      hdr[47:43] = t3;                    // targetID3
    end
    if (kind == K_FWD) begin
      hdr     = fwd_hdr;                  // header supplied in full, unmodified
      hdr_ext = fwd_ext;
    end
  end
endmodule
