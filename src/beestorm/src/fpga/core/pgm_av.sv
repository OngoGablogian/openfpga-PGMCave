// Pocket scaler and serial audio output for the IGS023 and ICS2115.
`default_nettype none
module pgm_av (
    input wire clk_sys, clk_74a, clk_vid, clk_vid_90,
    input wire core_hb, core_vb, core_hs, core_vs,
    input wire [7:0] core_r, core_g, core_b,
    input wire [15:0] pcm,
    input wire blank,   // black picture (while a Memory is being loaded)
    input wire mute,    // silence (while paused or saving/loading a Memory)
    input wire [3:0] audio_filter,  // clk_74a: 0 = off, 1-8 = low-pass (see below)
    output wire video_rgb_clock, video_rgb_clock_90, video_skip,
    output reg video_de = 0, video_hs = 0, video_vs = 0,
    output reg [23:0] video_rgb = 0,
    output reg audio_mclk = 0, audio_dac = 0, audio_lrck = 0
);
    assign video_rgb_clock = clk_vid;
    assign video_rgb_clock_90 = clk_vid_90;
    assign video_skip = 0;

    // Both clocks come from the same PLL. Move the PGM outputs halfway
    // between system rising edges, then capture one pixel every 5 cycles.
    reg [27:0] pixel = 0;
    always @(negedge clk_sys)
        pixel <= {core_vs, core_hs, core_vb, core_hb, blank ? 24'h0 : {core_r, core_g, core_b}};

    reg hs_last = 0, vs_last = 0;
    always @(posedge clk_vid) begin
        hs_last <= pixel[26];
        vs_last <= pixel[27];
        video_vs <= pixel[27] && !vs_last;
        video_hs <= pixel[26] && !hs_last;
        video_de <= !pixel[25] && !pixel[24];
        video_rgb <= (pixel[25] || pixel[24]) ? 24'h0 : pixel[23:0];
    end

    // Hold one signed PCM word stable across the domain crossing. The 74 MHz
    // side asks for a new word every 192 clocks (~386.7 kHz), the rate the
    // low-pass filter runs at; the I2S frame takes the latest word (or the
    // filter's output) and duplicates it into both channels.
    reg request = 0, ack = 0;
    reg [2:0] request_sync = 0, ack_sync = 0;
    reg [15:0] held_sample = 0, next_sample = 0, frame_sample = 0;
    always @(posedge clk_sys) begin
        request_sync <= {request_sync[1:0], request};
        if (request_sync[2] != ack) begin
            held_sample <= mute ? 16'h0 : pcm;
            ack <= request_sync[2];
        end
    end

    // Low-pass filter: MiSTer's "Arcade LPF" set (Filters_MiSTer), redesigned
    // for 386.7 kHz from the same analog filters (poles mapped back from
    // MiSTer's 7.056 MHz coefficients, prewarped bilinear), unity gain at DC.
    // "1st" = 1st order at the cutoff plus 2nd order at 20 kHz (3rd order in
    // all), "2nd" = 2nd order. Direct form: y = G*(x + 3x1 + 3x2 + x3)
    // + a1*y1 + a2*y2 + a3*y3 (2nd order: x + 2x1 + x2, a3 = 0). G has 34
    // fractional bits, a1-a3 (stored negated) 24, y 10; one multiplier does
    // the four products in turn.
    reg signed [26:0] coef_g, coef_a1, coef_a2, coef_a3;
    reg third;
    always @* begin
        coef_g = 0; coef_a1 = 0; coef_a2 = 0; coef_a3 = 0; third = 0;
        case (audio_filter)
            4'd1: begin coef_g = 27'sd5863877; coef_a1 = 27'sd42182714; coef_a2 = -27'sd35709801; coef_a3 = 27'sd10258492; third = 1; end // 2 kHz 1st
            4'd2: begin coef_g = 27'sd4432887; coef_a1 = 27'sd32783572; coef_a2 = -27'sd16023672; coef_a3 = 27'sd0; third = 0; end // 2 kHz 2nd
            4'd3: begin coef_g = 27'sd11546141; coef_a1 = 27'sd41662826; coef_a2 = -27'sd34905918; coef_a3 = 27'sd9930104; third = 1; end // 4 kHz 1st
            4'd4: begin coef_g = 27'sd17337913; coef_a1 = 27'sd32013463; coef_a2 = -27'sd15303973; coef_a3 = 27'sd0; third = 0; end // 4 kHz 2nd
            4'd5: begin coef_g = 27'sd17057967; coef_a1 = 27'sd41158533; coef_a2 = -27'sd34126147; coef_a3 = 27'sd9611565; third = 1; end // 6 kHz 1st
            4'd6: begin coef_g = 27'sd38157678; coef_a1 = 27'sd31244766; coef_a2 = -27'sd14616603; coef_a3 = 27'sd0; third = 0; end // 6 kHz 2nd
            4'd7: begin coef_g = 27'sd22409694; coef_a1 = 27'sd40668887; coef_a2 = -27'sd33369026; coef_a3 = 27'sd9302279; third = 1; end // 8 kHz 1st
            4'd8: begin coef_g = 27'sd66376427; coef_a1 = 27'sd30478049; coef_a2 = -27'sd13960116; coef_a3 = 27'sd0; third = 0; end // 8 kHz 2nd
            default: ;
        endcase
    end

    reg [7:0] tick_count = 0;
    reg [3:0] filter_seen = 0;
    reg signed [15:0] fx0 = 0, fx1 = 0, fx2 = 0, fx3 = 0;
    reg signed [26:0] fy1 = 0, fy2 = 0, fy3 = 0;
    reg signed [26:0] mul_a = 0, mul_b = 0;
    reg signed [53:0] product = 0;
    reg signed [55:0] acc = 0;
    reg [2:0] step = 0;            // 0 idle, 1-4 operands, then products
    reg [2:0] step_d1 = 0, step_d2 = 0;
    reg signed [15:0] filter_out = 0;
    wire signed [19:0] sum3 = fx0 + 20'sd3 * fx1 + 20'sd3 * fx2 + fx3;
    wire signed [19:0] sum2 = fx0 + 20'sd2 * fx1 + fx2;
    wire signed [55:0] acc_round = acc + 56'sd8388608;   // + 2^23
    wire signed [31:0] y_new_raw = acc_round[55:24];
    wire signed [26:0] y_new = (y_new_raw > 32'sd67108863) ? 27'sd67108863 :
                               (y_new_raw < -32'sd67108864) ? -27'sd67108864 : y_new_raw[26:0];
    wire signed [27:0] y_round = y_new + 28'sd512;
    wire signed [17:0] y_out = y_round[27:10];
    wire signed [15:0] y_sat = (y_out > 18'sd32767) ? 16'sh7fff :
                               (y_out < -18'sd32768) ? 16'sh8000 : y_out[15:0];

    always @(posedge clk_74a) begin
        product <= mul_a * mul_b;
        step_d1 <= step;
        step_d2 <= step_d1;
        // Products arrive two clocks after their operands.
        if (step_d2 == 3'd1) acc <= product;
        else if (step_d2 != 3'd0) acc <= acc + product;
        case (step)
            3'd1: begin mul_a <= coef_g;  mul_b <= third ? sum3 : sum2; step <= 3'd2; end
            3'd2: begin mul_a <= coef_a1; mul_b <= fy1; step <= 3'd3; end
            3'd3: begin mul_a <= coef_a2; mul_b <= fy2; step <= 3'd4; end
            3'd4: begin mul_a <= coef_a3; mul_b <= fy3; step <= 3'd5; end
            3'd5, 3'd6: step <= step + 3'd1;     // wait for the last product
            3'd7: begin
                // acc holds this sample's sum: shift the history along.
                fy3 <= fy2; fy2 <= fy1; fy1 <= y_new;
                fx3 <= fx2; fx2 <= fx1; fx1 <= fx0;
                filter_out <= y_sat;
                step <= 3'd0;
            end
            default: ;
        endcase

        tick_count <= (tick_count == 8'd191) ? 8'd0 : tick_count + 8'd1;
        if (tick_count == 8'd0) begin
            request <= !request;
            fx0 <= next_sample;
            filter_seen <= audio_filter;
            if (audio_filter != filter_seen) begin
                // New setting: start settled on the current sample.
                fx1 <= next_sample; fx2 <= next_sample; fx3 <= next_sample;
                fy1 <= {{1{next_sample[15]}}, next_sample, 10'd0};
                fy2 <= {{1{next_sample[15]}}, next_sample, 10'd0};
                fy3 <= {{1{next_sample[15]}}, next_sample, 10'd0};
                filter_out <= next_sample;
            end else if (audio_filter != 4'd0)
                step <= 3'd1;
        end
    end

    // 74.25 MHz -> 12.288 MHz MCLK; 64 serial bits per 48 kHz frame.
    wire [15:0] out_sample = (audio_filter == 4'd0) ? next_sample : filter_out;
    reg [16:0] phase = 0;
    reg [1:0] divider = 0;
    reg [4:0] bit_count = 0;
    reg [15:0] shift = 0;
    always @(posedge clk_74a) begin
        ack_sync <= {ack_sync[1:0], ack};
        if (ack_sync[2] != ack_sync[1])
            next_sample <= held_sample;
        if (phase >= 17'd49674) begin
            phase <= phase - 17'd49674;
            audio_mclk <= !audio_mclk;
            if (!audio_mclk) begin
                divider <= divider + 1'b1;
                if (&divider) begin
                    bit_count <= bit_count + 1'b1;
                    audio_dac <= shift[15];
                    shift <= {shift[14:0], 1'b0};
                    if (&bit_count) begin
                        audio_lrck <= !audio_lrck;
                        if (audio_lrck) begin
                            frame_sample <= out_sample;
                            shift <= out_sample;
                        end else
                            shift <= frame_sample;
                    end
                end
            end
        end else
            phase <= phase + 17'd24576;
    end
endmodule
`default_nettype wire
