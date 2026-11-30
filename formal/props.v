/*
 * Formal properties for the four designs and the tile.
 *
 * Each module below wraps one design, leaves its inputs free (the solver tries every possible
 * input sequence) and states what must always be true at its pins. Nothing reaches inside a
 * design, so the same properties describe what a person at the demo board could observe.
 *
 * Run with:  sby -f properties.sby      (see README.md in this folder)
 */
`default_nettype none

// ---------------------------------------------------------------------------------------------
// Design 0: the counter
// ---------------------------------------------------------------------------------------------
module f_counter (
    input wire clk, rst, en, tick, down, hold, gray, step3, clear, setall
);
    wire [7:0] leds;
    mode_counter dut (.clk(clk), .rst(rst), .en(en), .tick(tick), .down(down), .hold(hold),
                      .gray(gray), .step3(step3), .clear(clear), .setall(setall), .leds(leds));

    function [3:0] ones; input [7:0] v; integer i;
        begin ones = 0; for (i = 0; i < 8; i = i + 1) ones = ones + v[i]; end
    endfunction

    // The binary count, read back from the pins: undo the Gray code when it is on.
    function [7:0] ungray; input [7:0] g; integer i;
        begin ungray[7] = g[7]; for (i = 6; i >= 0; i = i - 1) ungray[i] = ungray[i+1] ^ g[i]; end
    endfunction
    wire [7:0] count = gray ? ungray(leds) : leds;

    reg        past_valid = 1'b0;
    reg [7:0]  count_q;
    reg        rst_q, en_q, tick_q, down_q, hold_q, step3_q, clear_q, setall_q, gray_q;
    reg [7:0]  leds_q;
    always @(posedge clk) begin
        past_valid <= 1'b1;
        count_q <= count; leds_q <= leds; gray_q <= gray;
        rst_q <= rst; en_q <= en; tick_q <= tick; down_q <= down; hold_q <= hold;
        step3_q <= step3; clear_q <= clear; setall_q <= setall;
    end

    wire [7:0] step_q = step3_q ? 8'd3 : 8'd1;

    always @(*) if (past_valid) begin
        // Reset wins over everything.
        if (rst_q)                                   reset_clears:   assert (count == 8'd0);
        // A sleeping design keeps its value.
        else if (!en_q)                              sleep_holds:    assert (count == count_q);
        // The buttons: clear beats set-all.
        else if (clear_q)                            clear_zeroes:   assert (count == 8'd0);
        else if (setall_q)                           setall_ones:    assert (count == 8'hFF);
        // It counts on a tick, by 1 or 3, up or down, unless held.
        else if (tick_q && !hold_q && !down_q)       counts_up:      assert (count == count_q + step_q);
        else if (tick_q && !hold_q &&  down_q)       counts_down:    assert (count == count_q - step_q);
        else                                         otherwise_holds: assert (count == count_q);

        // In Gray code, a step of one changes exactly one LED.
        if (!rst_q && en_q && !clear_q && !setall_q && tick_q && !hold_q && !step3_q && gray && gray_q)
            gray_one_led: assert (ones(leds ^ leds_q) == 4'd1);
    end
endmodule

// ---------------------------------------------------------------------------------------------
// Design 1: the random LEDs
// ---------------------------------------------------------------------------------------------
module f_lfsr (
    input wire clk, rst, en, tick, freeze, reseed,
    input wire [3:0] seed
);
    wire [7:0] leds;
    mode_lfsr dut (.clk(clk), .rst(rst), .en(en), .tick(tick), .freeze(freeze), .reseed(reseed),
                   .seed(seed), .leds(leds));

    reg       past_valid = 1'b0, was_reset = 1'b0;
    reg [7:0] leds_q;
    reg [3:0] seed_q;
    reg       rst_q, en_q, tick_q, freeze_q, reseed_q;
    always @(posedge clk) begin
        past_valid <= 1'b1;
        if (rst) was_reset <= 1'b1;
        leds_q <= leds; seed_q <= seed;
        rst_q <= rst; en_q <= en; tick_q <= tick; freeze_q <= freeze; reseed_q <= reseed;
    end

    wire fb_q = leds_q[7] ^ leds_q[5] ^ leds_q[4] ^ leds_q[3];

    always @(*) if (past_valid) begin
        if (rst_q)                        reset_value:  assert (leds == 8'hA5);
        else if (!en_q)                   sleep_holds:  assert (leds == leds_q);
        else if (reseed_q)                reseed_loads: assert (leds == {seed_q, ~seed_q});
        else if (tick_q && !freeze_q)     shifts:       assert (leds == {leds_q[6:0], fb_q});
        else                              otherwise_holds: assert (leds == leds_q);
    end

    // Once reset, the register can never reach zero, whatever the inputs do: it can not lock up.
    always @(*) if (was_reset && !rst_q) never_zero: assert (leds != 8'd0);
endmodule

// The sequence is as long as it can be: left running from reset it returns to its start after
// exactly 255 ticks and not before, so it visits every one of the 255 non-zero values.
module f_lfsr_period (input wire clk);
    reg  [8:0] n = 9'd0;                 // clock number
    wire       rst = (n == 9'd0);
    wire [7:0] leds;
    mode_lfsr dut (.clk(clk), .rst(rst), .en(1'b1), .tick(1'b1), .freeze(1'b0), .reseed(1'b0),
                   .seed(4'd0), .leds(leds));
    always @(posedge clk) if (n != 9'd511) n <= n + 9'd1;

    // After the reset clock, leds is the value after (n - 1) ticks.
    always @(*) if (n >= 9'd1 && n <= 9'd300) begin
        if (n == 9'd1 || n == 9'd256) back_at_start:   assert (leds == 8'hA5);
        else                          not_before_255:  assert (leds != 8'hA5);
    end
endmodule

// ---------------------------------------------------------------------------------------------
// Design 2: the scanner
// ---------------------------------------------------------------------------------------------
module f_scanner (
    input wire clk, rst, en, tick, split, invert, flip, pause,
    input wire [1:0] width
);
    wire [7:0] leds;
    mode_scanner dut (.clk(clk), .rst(rst), .en(en), .tick(tick), .width(width), .split(split),
                      .invert(invert), .flip(flip), .pause(pause), .leds(leds));

    function [3:0] ones; input [7:0] v; integer i;
        begin ones = 0; for (i = 0; i < 8; i = i + 1) ones = ones + v[i]; end
    endfunction
    function [7:0] mirror; input [7:0] v; integer i;
        begin for (i = 0; i < 8; i = i + 1) mirror[i] = v[7-i]; end
    endfunction

    // The width switches are left alone for the whole run (any of the four widths).
    (* anyconst *) wire [1:0] the_width;
    always @(*) assume (width == the_width);

    reg       past_valid = 1'b0, was_reset = 1'b0;
    reg [7:0] leds_q;
    reg       rst_q, en_q, tick_q, split_q, invert_q, flip_q, pause_q;
    always @(posedge clk) begin
        past_valid <= 1'b1;
        if (rst) was_reset <= 1'b1;
        leds_q <= leds;
        rst_q <= rst; en_q <= en; tick_q <= tick; split_q <= split; invert_q <= invert;
        flip_q <= flip; pause_q <= pause;
    end

    wire plain   = !split && !invert;
    wire plain_q = !split_q && !invert_q;

    always @(*) if (past_valid && was_reset && !rst_q) begin
        // The lit block is whole and exactly as wide as asked: it never runs off either end.
        if (plain)   block_width:   assert (ones(leds) == {2'b00, width} + 4'd1);
        // The lit LEDs are next to each other (shifting the block down to bit 0 gives 1, 3, 7 or 15).
        if (plain)   block_solid:   assert (leds != 8'd0 && (((leds | (leds - 8'd1)) + 8'd1) & (leds | (leds - 8'd1))) == 8'd0);
        // Split shows the block and its mirror image.
        if (split && !invert) split_mirrors: assert (leds == mirror(leds));
        // There is always something to see.
        if (!invert) never_dark:    assert (leds != 8'd0);
        if (invert)  never_all_on:  assert (leds != 8'hFF);
    end

    always @(*) if (past_valid && was_reset && !rst_q && plain && plain_q) begin
        // Asleep, paused or between ticks, it stays where it is. A flip only turns it around.
        if (!en_q || flip_q || pause_q || !tick_q)
            holds: assert (leds == leds_q);
        // On a tick it moves by exactly one LED, one way or the other.
        else
            moves_one: assert (leds == (leds_q << 1) || leds == (leds_q >> 1));
    end

    always @(*) if (past_valid && rst_q && plain)
        reset_at_led0: assert (leds == ((8'd2 << width) - 8'd1));
endmodule

// ---------------------------------------------------------------------------------------------
// Design 3: the synth
// ---------------------------------------------------------------------------------------------
module f_synth (
    input wire clk, rst, en, tick, gate, auto,
    input wire [3:0] note
);
    wire       spk;
    wire [7:0] leds;
    mode_synth dut (.clk(clk), .rst(rst), .en(en), .tick(tick), .note(note), .gate(gate),
                    .auto(auto), .spk(spk), .leds(leds));

    // The pitch table, written out again here from the note frequencies: clocks per half wave.
    function [11:0] half_clocks; input [3:0] n;
        case (n)
            4'd0:  half_clocks = 12'd1911;  4'd1:  half_clocks = 12'd1703;
            4'd2:  half_clocks = 12'd1517;  4'd3:  half_clocks = 12'd1276;
            4'd4:  half_clocks = 12'd1136;  4'd5:  half_clocks = 12'd956;
            4'd6:  half_clocks = 12'd851;   4'd7:  half_clocks = 12'd758;
            4'd8:  half_clocks = 12'd638;   4'd9:  half_clocks = 12'd568;
            4'd10: half_clocks = 12'd478;   4'd11: half_clocks = 12'd426;
            4'd12: half_clocks = 12'd379;   4'd13: half_clocks = 12'd319;
            4'd14: half_clocks = 12'd284;   default: half_clocks = 12'd239;
        endcase
    endfunction

    reg        past_valid = 1'b0;
    reg        rst_q, en_q, gate_q, auto_q, spk_q;
    reg [3:0]  note_q;
    always @(posedge clk) begin
        past_valid <= 1'b1;
        rst_q <= rst; en_q <= en; gate_q <= gate; auto_q <= auto; spk_q <= spk; note_q <= note;
    end

    wire sounding_q = en_q && (gate_q || auto_q) && !rst_q;

    // How long a manual note has been held without a break, and how long since the speaker last moved.
    reg [11:0] since_edge = 12'd0;
    reg        steady = 1'b0;           // the same manual note has sounded since the last silence
    reg        was_reset = 1'b0;
    always @(posedge clk) begin
        if (rst) was_reset <= 1'b1;
        if (!(en && gate && !auto && !rst)) begin
            steady <= 1'b0;
        end else if (!steady) begin
            steady <= past_valid && was_reset && !sounding_q;   // start measuring from silence only
        end else if (note != note_q) begin
            steady <= 1'b0;
        end
        since_edge <= (!sounding_q || spk != spk_q) ? 12'd1 : since_edge + 12'd1;
    end

    always @(*) if (past_valid) begin
        // Silent whenever it is not being played, and silent while asleep.
        if (!sounding_q) silent: assert (spk == 1'b0);

        // The LEDs are always a bar from LED 0 up: 1, 3, 7 ... 255.
        bar_shape: assert (leds[0] && ((leds + 8'd1) & leds) == 8'd0);
        // With a note played by hand, the bar is the note number halved, plus one.
        if (!auto) bar_height: assert (leds == (8'hFF >> (3'd7 - note[3:1])));
    end

    // A held note has the right pitch: the speaker changes after exactly half_clocks clocks.
    always @(*) if (past_valid && steady && sounding_q) begin
        if (spk != spk_q) half_wave_exact: assert (since_edge == half_clocks(note_q));
        else              half_wave_not_late: assert (since_edge < half_clocks(note_q));
    end
endmodule

// ---------------------------------------------------------------------------------------------
// The tile: the glue with the four designs inside
// ---------------------------------------------------------------------------------------------
module f_tile (
    input wire clk, rst_n, ena,
    input wire [7:0] ui_in, uio_in
);
    wire [7:0] uo_out, uio_out, uio_oe;
    // TICK_BASE 2 only makes ticks come sooner. The properties below do not depend on it.
    tt_um_maxeland07_tiny_tiny_tapeout_macro_edition_1x1 #(.TICK_BASE(2)) dut (
        .ui_in(ui_in), .uo_out(uo_out), .uio_in(uio_in), .uio_out(uio_out), .uio_oe(uio_oe),
        .ena(ena), .clk(clk), .rst_n(rst_n));

    wire [3:0] live = uio_out[5:2];
    wire       spk  = uio_out[7];
    wire       hb   = uio_out[6];

    reg       past_valid = 1'b0;
    reg [7:0] ui_q, ui_qq, uio_out_q;
    reg       rst_n_q;
    always @(posedge clk) begin
        past_valid <= 1'b1;
        ui_q <= ui_in; ui_qq <= ui_q; uio_out_q <= uio_out; rst_n_q <= rst_n;
    end
    reg [1:0] age = 2'd0;
    always @(posedge clk) if (age != 2'd3) age <= age + 2'd1;

    always @(*) begin
        // Pin directions never change: uio[1:0] are the buttons, uio[7:2] are outputs.
        pin_directions: assert (uio_oe == 8'b11111100);
        button_pins_low: assert (uio_out[1:0] == 2'b00);
    end

    always @(*) if (age >= 2'd2) begin
        // Exactly one design is live, and it is the one the switches picked two clocks ago.
        one_live:      assert (live == 4'b0001 || live == 4'b0010 || live == 4'b0100 || live == 4'b1000);
        live_follows_switches: assert (live == (4'b0001 << ui_qq[1:0]));
    end

    always @(*) if (age == 2'd3) begin
        // Only a live design makes sound: the synth (its last note ends one clock after it goes
        // to sleep) or the random LEDs' hiss.
        quiet_unless_live: assert (!spk || uio_out_q[5] || live[1]);
        // The heartbeat is low after reset.
        if (!rst_n_q) heartbeat_resets: assert (hb == 1'b0);
    end
endmodule
