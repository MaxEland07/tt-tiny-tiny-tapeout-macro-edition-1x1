(* blackbox *) module mode_counter (input clk, rst, en, tick, down, hold, gray, step3, clear, setall, output [7:0] leds); endmodule
(* blackbox *) module mode_lfsr (input clk, rst, en, tick, freeze, reseed, input [3:0] seed, output [7:0] leds); endmodule
(* blackbox *) module mode_scanner (input clk, rst, en, tick, input [1:0] width, input split, invert, flip, pause, output [7:0] leds); endmodule
(* blackbox *) module mode_synth (input clk, rst, en, tick, input [3:0] note, input gate, auto, output spk, output [7:0] leds); endmodule
