# asa-dll-tx
# asa_dll_tx
dll_tx: transmit chain. Sub-blocks: tx_mapper, tx_slot_seq, tx_hdr_gen, tx_assembler.

Part of the ASA Data Link Layer (spec v2.0, chapter 5), SystemVerilog-2012.

- Files: dll_tx.sv tx_assembler.sv tx_hdr_gen.sv tx_mapper.sv tx_slot_seq.sv 
- Compile order: asa_dll_pkg/rtl/dll_pkg.sv first, then this repo's rtl/*.sv (top module: dll_tx)
- Lint: `verilator --lint-only -Wall -Wno-DECLFILENAME -Wno-UNUSEDPARAM --top-module dll_tx dll_pkg.sv rtl/*.sv` (0 warnings)
- Interfaces: see section 10 of the micro-architecture doc; internals: section 11.
- Assumptions: spec gaps are marked in comments in the RTL; register addresses are placeholders.
