# Archived early simulations (superseded)

These files predate `../FullChain/` and are kept only for reference. **Do not use them for design decisions.**
`../FullChain/` is transcribed 1:1 from the KiCad schematic and uses vendor models checked against the datasheets.
For a schematic view, use `../FullChain/TX_full.asc` and `../FullChain/RX_full.asc`.

| File | What it was | Known problems |
|---|---|---|
| `Rx filter.asc` | RX front end + 4×MFB band-pass + adaptive-gain stage, ideal op amps | **Each of the four MFB stages has its input node split in two.** The input R and the C to the inverting input are on one node, while the R to the reference and the C to the output are on another, as if a wire junction were missing. The filter response it gives is wrong. The component values match KiCad. On 2026-11-12 R23 was edited to 100 Ω and C13 to 27 pF, the same as the PCB rework fixes. Ideal op amps, no supplies. |
| `Tx filter.asc` | Early TX reconstruction filter | Not checked against KiCad. Replaced by `../FullChain/tx_*.cir`. |
| `Draft1.asc` | Early draft (never committed to git) | Not checked against KiCad. |
| `LT Rx connection.cir` | RX protection switch (J108) study | Not checked against KiCad. Replaced by `../FullChain/tx_tran_j108wc.cir` and `../FullChain/rx_*.cir`. |
| `TX power.cir`, `TX power.op.raw` | Early TX power stage operating point | Not checked against KiCad. Replaced by `../FullChain/tx_*.cir`. |
| `OPA551.LIB` | TI OPA551 macromodel | The same model is in `../FullChain/models/OPA551.lib`. |
| `OPA55x.LIB` | Labelled as the OPA552 model | **It is the OPA551 model renamed**, and so is TI's PSpice download SBOC034. The real OPA552 model is `../FullChain/models/OPA552.lib` (from the TI TINA package SBOM290). |

Archived on 2026-11-16.
