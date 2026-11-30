/*
 * Equivalence of the RTL and the hardened netlists.
 *
 * Each module below holds two copies of one design: "gold" is the Verilog source, "gate" is the
 * netlist that was placed and routed (standard cells, clock tree and buffers included). Both get
 * the same inputs. The solver looks for any input sequence, of any length, after which the two
 * disagree at an output. Finding none is a proof that the netlist does what the source says.
 *
 * The designs have no flip-flop reset pins, so before the first reset their state is unknown, on
 * silicon as well. The comparison starts with one clock of reset.
 */
`default_nettype none

module eq_counter (input wire clk, rst, en, tick, down, hold, gray, step3, clear, setall);
    wire [7:0] a, b;
    gold_mode_counter gold (.clk(clk), .rst(rst), .en(en), .tick(tick), .down(down), .hold(hold),
        .gray(gray), .step3(step3), .clear(clear), .setall(setall), .leds(a));
    gate_mode_counter gate (.clk(clk), .rst(rst), .en(en), .tick(tick), .down(down), .hold(hold),
        .gray(gray), .step3(step3), .clear(clear), .setall(setall), .leds(b));
    reg started = 1'b0;
    always @(posedge clk) started <= 1'b1;
    always @(*) if (!started) assume (rst);
    always @(*) if (started) same_leds: assert (a == b);
endmodule

module eq_lfsr (input wire clk, rst, en, tick, freeze, reseed, input wire [3:0] seed);
    wire [7:0] a, b;
    gold_mode_lfsr gold (.clk(clk), .rst(rst), .en(en), .tick(tick), .freeze(freeze),
        .reseed(reseed), .seed(seed), .leds(a));
    gate_mode_lfsr gate (.clk(clk), .rst(rst), .en(en), .tick(tick), .freeze(freeze),
        .reseed(reseed), .seed(seed), .leds(b));
    reg started = 1'b0;
    always @(posedge clk) started <= 1'b1;
    always @(*) if (!started) assume (rst);
    always @(*) if (started) same_leds: assert (a == b);
endmodule

module eq_scanner (input wire clk, rst, en, tick, split, invert, flip, pause, input wire [1:0] width);
    wire [7:0] a, b;
    gold_mode_scanner gold (.clk(clk), .rst(rst), .en(en), .tick(tick), .width(width),
        .split(split), .invert(invert), .flip(flip), .pause(pause), .leds(a));
    gate_mode_scanner gate (.clk(clk), .rst(rst), .en(en), .tick(tick), .width(width),
        .split(split), .invert(invert), .flip(flip), .pause(pause), .leds(b));
    reg started = 1'b0;
    always @(posedge clk) started <= 1'b1;
    always @(*) if (!started) assume (rst);
    always @(*) if (started) same_leds: assert (a == b);
endmodule

module eq_synth (input wire clk, rst, en, tick, gate_btn, auto, input wire [3:0] note);
    wire [7:0]  a, b;
    wire        sa, sb;
    // The registers of both copies, brought out so the proof can relate them (see below).
    wire [3:0]  step_a, step_b, tune_b;
    wire [10:0] cnt_a, cnt_b;
    gold_mode_synth gold (.clk(clk), .rst(rst), .en(en), .tick(tick), .note(note),
        .gate(gate_btn), .auto(auto), .spk(sa), .leds(a), .step(step_a), .cnt(cnt_a));
    gate_mode_synth gate (.clk(clk), .rst(rst), .en(en), .tick(tick), .note(note),
        .gate(gate_btn), .auto(auto), .spk(sb), .leds(b),
        .\step[0] (step_b[0]), .\step[1] (step_b[1]), .\step[2] (step_b[2]), .\step[3] (step_b[3]),
        .\mel[0] (tune_b[0]), .\mel[1] (tune_b[1]), .\mel[2] (tune_b[2]), .\mel[3] (tune_b[3]),
        .\cnt[0] (cnt_b[0]), .\cnt[1] (cnt_b[1]), .\cnt[2] (cnt_b[2]), .\cnt[3] (cnt_b[3]),
        .\cnt[4] (cnt_b[4]), .\cnt[5] (cnt_b[5]), .\cnt[6] (cnt_b[6]), .\cnt[7] (cnt_b[7]),
        .\cnt[8] (cnt_b[8]), .\cnt[9] (cnt_b[9]), .\cnt[10] (cnt_b[10]));

    // The built-in tune, copied from mode_synth.v.
    function [3:0] melody; input [3:0] s;
        case (s)
            4'd0: melody = 4'd5;   4'd1: melody = 4'd7;   4'd2: melody = 4'd8;   4'd3: melody = 4'd9;
            4'd4: melody = 4'd8;   4'd5: melody = 4'd7;   4'd6: melody = 4'd5;   4'd7: melody = 4'd3;
            4'd8: melody = 4'd4;   4'd9: melody = 4'd5;   4'd10: melody = 4'd7;  4'd11: melody = 4'd5;
            4'd12: melody = 4'd4;  4'd13: melody = 4'd3;  4'd14: melody = 4'd2;  default: melody = 4'd0;
        endcase
    endfunction

    reg started = 1'b0;
    always @(posedge clk) started <= 1'b1;
    always @(*) if (!started) assume (rst);
    always @(*) if (started) begin
        same_leds:    assert (a == b);
        same_speaker: assert (sa == sb);
        // How the two copies' registers correspond. The solver proves these along with the
        // outputs; they are what makes the proof quick. Synthesis added four flip-flops to the
        // netlist that the source does not have: it moved the tune lookup in front of a register,
        // so those four hold the tune's current note instead of looking it up from the step.
        same_step:    assert (step_a == step_b);
        same_count:   assert (cnt_a == cnt_b);
        tune_ahead:   assert (tune_b == melody(step_a));
    end
endmodule

// The tile's own logic: the routed netlist of the tile against project.v.
//
// The four macros are cut out of both copies, because each was already proven above against its
// own source. What a macro sends to the tile becomes a free input, shared by both copies; what
// the tile sends to a macro becomes an output that must be the same in both. With the four macro
// proofs this covers the whole chip, at the real tick length.
module eq_tile (
    input wire clk, rst_n, ena,
    input wire [7:0] ui_in, uio_in,
    input wire [7:0] from_u_counter_leds,
    input wire [7:0] from_u_lfsr_leds,
    input wire [7:0] from_u_scanner_leds,
    input wire from_u_synth_spk,
    input wire [7:0] from_u_synth_leds
);
    wire [7:0] uo_a, uio_a, oe_a, uo_b, uio_b, oe_b;
    wire a_u_counter_clk, b_u_counter_clk;
    wire a_u_counter_rst, b_u_counter_rst;
    wire a_u_counter_en, b_u_counter_en;
    wire a_u_counter_tick, b_u_counter_tick;
    wire a_u_counter_down, b_u_counter_down;
    wire a_u_counter_hold, b_u_counter_hold;
    wire a_u_counter_gray, b_u_counter_gray;
    wire a_u_counter_step3, b_u_counter_step3;
    wire a_u_counter_clear, b_u_counter_clear;
    wire a_u_counter_setall, b_u_counter_setall;
    wire a_u_lfsr_clk, b_u_lfsr_clk;
    wire a_u_lfsr_rst, b_u_lfsr_rst;
    wire a_u_lfsr_en, b_u_lfsr_en;
    wire a_u_lfsr_tick, b_u_lfsr_tick;
    wire a_u_lfsr_freeze, b_u_lfsr_freeze;
    wire a_u_lfsr_reseed, b_u_lfsr_reseed;
    wire [3:0] a_u_lfsr_seed, b_u_lfsr_seed;
    wire a_u_scanner_clk, b_u_scanner_clk;
    wire a_u_scanner_rst, b_u_scanner_rst;
    wire a_u_scanner_en, b_u_scanner_en;
    wire a_u_scanner_tick, b_u_scanner_tick;
    wire [1:0] a_u_scanner_width, b_u_scanner_width;
    wire a_u_scanner_split, b_u_scanner_split;
    wire a_u_scanner_invert, b_u_scanner_invert;
    wire a_u_scanner_flip, b_u_scanner_flip;
    wire a_u_scanner_pause, b_u_scanner_pause;
    wire a_u_synth_clk, b_u_synth_clk;
    wire a_u_synth_rst, b_u_synth_rst;
    wire a_u_synth_en, b_u_synth_en;
    wire a_u_synth_tick, b_u_synth_tick;
    wire [3:0] a_u_synth_note, b_u_synth_note;
    wire a_u_synth_gate, b_u_synth_gate;
    wire a_u_synth_auto, b_u_synth_auto;
    // The tile's registers in both copies, for the proof (as in eq_synth).
    wire [20:0] pre_a, pre_b;
    wire [15:0] noise_a, noise_b;
    wire [7:0]  ui_meta_a, ui_meta_b, ui_s_a, ui_s_b;
    wire [1:0]  btn_meta_a, btn_meta_b, btn_s_a, btn_s_b;
    wire        hb_a, hb_b, a_prev_a, a_prev_b;

    gold_tile gold (
        .ui_in(ui_in),
        .uio_in(uio_in),
        .ena(ena),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(uo_a),
        .uio_out(uio_a),
        .uio_oe(oe_a),
        .\u_counter.leds (from_u_counter_leds),
        .\u_counter.clk (a_u_counter_clk),
        .\u_counter.rst (a_u_counter_rst),
        .\u_counter.en (a_u_counter_en),
        .\u_counter.tick (a_u_counter_tick),
        .\u_counter.down (a_u_counter_down),
        .\u_counter.hold (a_u_counter_hold),
        .\u_counter.gray (a_u_counter_gray),
        .\u_counter.step3 (a_u_counter_step3),
        .\u_counter.clear (a_u_counter_clear),
        .\u_counter.setall (a_u_counter_setall),
        .\u_lfsr.leds (from_u_lfsr_leds),
        .\u_lfsr.clk (a_u_lfsr_clk),
        .\u_lfsr.rst (a_u_lfsr_rst),
        .\u_lfsr.en (a_u_lfsr_en),
        .\u_lfsr.tick (a_u_lfsr_tick),
        .\u_lfsr.freeze (a_u_lfsr_freeze),
        .\u_lfsr.reseed (a_u_lfsr_reseed),
        .\u_lfsr.seed (a_u_lfsr_seed),
        .\u_scanner.leds (from_u_scanner_leds),
        .\u_scanner.clk (a_u_scanner_clk),
        .\u_scanner.rst (a_u_scanner_rst),
        .\u_scanner.en (a_u_scanner_en),
        .\u_scanner.tick (a_u_scanner_tick),
        .\u_scanner.width (a_u_scanner_width),
        .\u_scanner.split (a_u_scanner_split),
        .\u_scanner.invert (a_u_scanner_invert),
        .\u_scanner.flip (a_u_scanner_flip),
        .\u_scanner.pause (a_u_scanner_pause),
        .\u_synth.spk (from_u_synth_spk),
        .\u_synth.leds (from_u_synth_leds),
        .\u_synth.clk (a_u_synth_clk),
        .\u_synth.rst (a_u_synth_rst),
        .\u_synth.en (a_u_synth_en),
        .\u_synth.tick (a_u_synth_tick),
        .\u_synth.note (a_u_synth_note),
        .\u_synth.gate (a_u_synth_gate),
        .\u_synth.auto (a_u_synth_auto),
        .pre(pre_a),
        .noise(noise_a),
        .ui_meta(ui_meta_a),
        .ui_s(ui_s_a),
        .btn_meta(btn_meta_a),
        .btn_s(btn_s_a),
        .hb(hb_a),
        .a_prev(a_prev_a));
    gate_tile gate (
        .ui_in(ui_in),
        .uio_in(uio_in),
        .ena(ena),
        .clk(clk),
        .rst_n(rst_n),
        .uo_out(uo_b),
        .uio_out(uio_b),
        .uio_oe(oe_b),
        .\u_counter.leds (from_u_counter_leds),
        .\u_counter.clk (b_u_counter_clk),
        .\u_counter.rst (b_u_counter_rst),
        .\u_counter.en (b_u_counter_en),
        .\u_counter.tick (b_u_counter_tick),
        .\u_counter.down (b_u_counter_down),
        .\u_counter.hold (b_u_counter_hold),
        .\u_counter.gray (b_u_counter_gray),
        .\u_counter.step3 (b_u_counter_step3),
        .\u_counter.clear (b_u_counter_clear),
        .\u_counter.setall (b_u_counter_setall),
        .\u_lfsr.leds (from_u_lfsr_leds),
        .\u_lfsr.clk (b_u_lfsr_clk),
        .\u_lfsr.rst (b_u_lfsr_rst),
        .\u_lfsr.en (b_u_lfsr_en),
        .\u_lfsr.tick (b_u_lfsr_tick),
        .\u_lfsr.freeze (b_u_lfsr_freeze),
        .\u_lfsr.reseed (b_u_lfsr_reseed),
        .\u_lfsr.seed (b_u_lfsr_seed),
        .\u_scanner.leds (from_u_scanner_leds),
        .\u_scanner.clk (b_u_scanner_clk),
        .\u_scanner.rst (b_u_scanner_rst),
        .\u_scanner.en (b_u_scanner_en),
        .\u_scanner.tick (b_u_scanner_tick),
        .\u_scanner.width (b_u_scanner_width),
        .\u_scanner.split (b_u_scanner_split),
        .\u_scanner.invert (b_u_scanner_invert),
        .\u_scanner.flip (b_u_scanner_flip),
        .\u_scanner.pause (b_u_scanner_pause),
        .\u_synth.spk (from_u_synth_spk),
        .\u_synth.leds (from_u_synth_leds),
        .\u_synth.clk (b_u_synth_clk),
        .\u_synth.rst (b_u_synth_rst),
        .\u_synth.en (b_u_synth_en),
        .\u_synth.tick (b_u_synth_tick),
        .\u_synth.note (b_u_synth_note),
        .\u_synth.gate (b_u_synth_gate),
        .\u_synth.auto (b_u_synth_auto),
        .hb(hb_b),
        .a_prev(a_prev_b),
        .btn_a(btn_s_b[0]),
        .btn_b(btn_s_b[1]),
        .\pre[0] (pre_b[0]),
        .\pre[1] (pre_b[1]),
        .\pre[2] (pre_b[2]),
        .\pre[3] (pre_b[3]),
        .\pre[4] (pre_b[4]),
        .\pre[5] (pre_b[5]),
        .\pre[6] (pre_b[6]),
        .\pre[7] (pre_b[7]),
        .\pre[8] (pre_b[8]),
        .\pre[9] (pre_b[9]),
        .\pre[10] (pre_b[10]),
        .\pre[11] (pre_b[11]),
        .\pre[12] (pre_b[12]),
        .\pre[13] (pre_b[13]),
        .\pre[14] (pre_b[14]),
        .\pre[15] (pre_b[15]),
        .\pre[16] (pre_b[16]),
        .\pre[17] (pre_b[17]),
        .\pre[18] (pre_b[18]),
        .\pre[19] (pre_b[19]),
        .\pre[20] (pre_b[20]),
        .\noise[0] (noise_b[0]),
        .\noise[1] (noise_b[1]),
        .\noise[2] (noise_b[2]),
        .\noise[3] (noise_b[3]),
        .\noise[4] (noise_b[4]),
        .\noise[5] (noise_b[5]),
        .\noise[6] (noise_b[6]),
        .\noise[7] (noise_b[7]),
        .\noise[8] (noise_b[8]),
        .\noise[9] (noise_b[9]),
        .\noise[10] (noise_b[10]),
        .\noise[11] (noise_b[11]),
        .\noise[12] (noise_b[12]),
        .\noise[13] (noise_b[13]),
        .\noise[14] (noise_b[14]),
        .\noise[15] (noise_b[15]),
        .\ui_meta[0] (ui_meta_b[0]),
        .\ui_meta[1] (ui_meta_b[1]),
        .\ui_meta[2] (ui_meta_b[2]),
        .\ui_meta[3] (ui_meta_b[3]),
        .\ui_meta[4] (ui_meta_b[4]),
        .\ui_meta[5] (ui_meta_b[5]),
        .\ui_meta[6] (ui_meta_b[6]),
        .\ui_meta[7] (ui_meta_b[7]),
        .\btn_meta[0] (btn_meta_b[0]),
        .\btn_meta[1] (btn_meta_b[1]),
        .\mode[0] (ui_s_b[0]),
        .\mode[1] (ui_s_b[1]),
        .\speed[0] (ui_s_b[2]),
        .\speed[1] (ui_s_b[3]),
        .\data[0] (ui_s_b[4]),
        .\data[1] (ui_s_b[5]),
        .\data[2] (ui_s_b[6]),
        .\data[3] (ui_s_b[7]));

    // Hold reset for three clocks: the inputs pass through two flip-flops before they are used,
    // and those flip-flops have no reset of their own.
    reg [1:0] age = 2'd0;
    always @(posedge clk) if (age != 2'd3) age <= age + 2'd1;
    always @(*) if (age != 2'd3) assume (!rst_n);

    always @(*) begin
        same_directions: assert (oe_a == oe_b);
        if (age >= 2'd1) begin
            same_prescaler: assert (pre_a == pre_b);
            same_noise:     assert (noise_a == noise_b);
            same_heartbeat: assert (hb_a == hb_b);
            same_sync1:     assert (ui_meta_a == ui_meta_b && btn_meta_a == btn_meta_b);
        end
        if (age >= 2'd2) begin
            same_sync2:     assert (ui_s_a == ui_s_b && btn_s_a == btn_s_b);
        end
        if (age == 2'd3) begin
            same_a_prev:    assert (a_prev_a == a_prev_b);
            same_leds:      assert (uo_a == uo_b);
            same_uio:       assert (uio_a == uio_b);
            to_u_counter_clk: assert (a_u_counter_clk == b_u_counter_clk);
            to_u_counter_rst: assert (a_u_counter_rst == b_u_counter_rst);
            to_u_counter_en: assert (a_u_counter_en == b_u_counter_en);
            to_u_counter_tick: assert (a_u_counter_tick == b_u_counter_tick);
            to_u_counter_down: assert (a_u_counter_down == b_u_counter_down);
            to_u_counter_hold: assert (a_u_counter_hold == b_u_counter_hold);
            to_u_counter_gray: assert (a_u_counter_gray == b_u_counter_gray);
            to_u_counter_step3: assert (a_u_counter_step3 == b_u_counter_step3);
            to_u_counter_clear: assert (a_u_counter_clear == b_u_counter_clear);
            to_u_counter_setall: assert (a_u_counter_setall == b_u_counter_setall);
            to_u_lfsr_clk: assert (a_u_lfsr_clk == b_u_lfsr_clk);
            to_u_lfsr_rst: assert (a_u_lfsr_rst == b_u_lfsr_rst);
            to_u_lfsr_en: assert (a_u_lfsr_en == b_u_lfsr_en);
            to_u_lfsr_tick: assert (a_u_lfsr_tick == b_u_lfsr_tick);
            to_u_lfsr_freeze: assert (a_u_lfsr_freeze == b_u_lfsr_freeze);
            to_u_lfsr_reseed: assert (a_u_lfsr_reseed == b_u_lfsr_reseed);
            to_u_lfsr_seed: assert (a_u_lfsr_seed == b_u_lfsr_seed);
            to_u_scanner_clk: assert (a_u_scanner_clk == b_u_scanner_clk);
            to_u_scanner_rst: assert (a_u_scanner_rst == b_u_scanner_rst);
            to_u_scanner_en: assert (a_u_scanner_en == b_u_scanner_en);
            to_u_scanner_tick: assert (a_u_scanner_tick == b_u_scanner_tick);
            to_u_scanner_width: assert (a_u_scanner_width == b_u_scanner_width);
            to_u_scanner_split: assert (a_u_scanner_split == b_u_scanner_split);
            to_u_scanner_invert: assert (a_u_scanner_invert == b_u_scanner_invert);
            to_u_scanner_flip: assert (a_u_scanner_flip == b_u_scanner_flip);
            to_u_scanner_pause: assert (a_u_scanner_pause == b_u_scanner_pause);
            to_u_synth_clk: assert (a_u_synth_clk == b_u_synth_clk);
            to_u_synth_rst: assert (a_u_synth_rst == b_u_synth_rst);
            to_u_synth_en: assert (a_u_synth_en == b_u_synth_en);
            to_u_synth_tick: assert (a_u_synth_tick == b_u_synth_tick);
            to_u_synth_note: assert (a_u_synth_note == b_u_synth_note);
            to_u_synth_gate: assert (a_u_synth_gate == b_u_synth_gate);
            to_u_synth_auto: assert (a_u_synth_auto == b_u_synth_auto);
        end
    end
endmodule
