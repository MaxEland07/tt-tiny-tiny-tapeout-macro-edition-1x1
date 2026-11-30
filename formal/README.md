# Formal verification

Simulation tries the input sequences somebody thought of. The checks here try all of them: a solver looks for any input sequence, of any length, that breaks a statement, and finding none is a proof.

There are two kinds of check.

## 1. Properties: does each design do what it should?

`props.v` wraps each design, leaves its inputs free and states what must always be true at its pins.

| Task | What is proven |
| --- | --- |
| `counter` | Reset clears it. Asleep it holds. Clear beats set-all. A tick counts by 1 or 3, up or down, unless held. In Gray code a step of one changes exactly one LED. |
| `lfsr` | Reset loads A5. Asleep or frozen it holds. Reseed loads `{seed, ~seed}`. A tick shifts with taps 7, 5, 4, 3. It can never reach zero, so it can not lock up. |
| `lfsr_period` | Left running from reset it is back at A5 after exactly 255 ticks and not before: it visits all 255 non-zero values. |
| `scanner` | The lit block is always whole, solid and as wide as the switches ask. It moves exactly one LED per tick and holds otherwise. Split shows a mirror image. Something is always lit. |
| `synth` | Silent unless played. The LEDs are always a bar. A held note changes the speaker after exactly the right number of clocks, for all 16 notes. |
| `tile` | Pin directions never change. Exactly one design is live, the one the switches picked two clocks earlier. Only a live design makes sound. |

## 2. Equivalence: is the hardened netlist the same circuit as the source?

`equiv.v` puts the Verilog source and the placed-and-routed netlist of a design side by side, gives both the same inputs after one clock of reset, and proves their outputs can never differ. The logic of each standard cell comes from the PDK's liberty file.

| Task | Source | Netlist |
| --- | --- | --- |
| `counter`, `lfsr`, `scanner`, `synth` | `blocks/<name>/<name>.v` | `src/macros/<name>/<name>.nl.v` |
| `tile` | `src/project.v` | the tile's netlist from the gds workflow |

In the `tile` task the four macros are cut out of both sides: what a macro sends to the tile is a free input shared by both, and what the tile sends to a macro must be the same in both. Together with the four macro proofs that covers the whole chip.

The synth's netlist has 20 flip-flops where the source has 16. Synthesis moved the tune lookup in front of a register, so four flip-flops hold the tune's current note. The proof shows this changes nothing at the pins.

## Running it

It needs the [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build) on the PATH and a sky130A PDK.

```sh
PDK_ROOT=/path/to/pdk ./run.sh                      # properties and the four macros
PDK_ROOT=/path/to/pdk ./run.sh path/to/tile.nl.v    # the tile as well
```

All of it takes about three minutes. The `formal` job of the gds workflow runs it on every push, with the tile netlist that push produced.
