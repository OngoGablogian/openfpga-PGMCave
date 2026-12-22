module tb;
reg clk_sys=0,clk_74a=0,clk_vid=0,clk_vid_90=0;
always #10 clk_sys=~clk_sys;
always #7 clk_74a=~clk_74a;
always #50 clk_vid=~clk_vid;
initial begin #25; forever #50 clk_vid_90=~clk_vid_90; end
integer x=0,y=0;
reg core_hb=1,core_vb=1,core_hs=0,core_vs=0;
reg [7:0] core_r=0,core_g=0,core_b=0;
wire video_rgb_clock,video_rgb_clock_90,video_skip,video_de,video_hs,video_vs;
wire [23:0] video_rgb;
wire audio_mclk,audio_dac,audio_lrck;
reg [15:0] pcm=16'h5aa5;
pgm_av dut(.*);
always @(negedge clk_vid) begin
    core_hb=(x<192); core_vb=(y<40); core_hs=(x>=63 && x<126); core_vs=(y>=14 && y<22);
    core_r=x[7:0]; core_g=y[7:0]; core_b=8'hce;
    if (x==639) begin x=0; y=(y+1)%264; end else x=x+1;
end
integer frames=0,lines=0,pixels=0,active_lines=0,audio_frames=0;
reg last_de=0;
always @(negedge clk_vid) begin
    if(video_de) pixels=pixels+1;
    if(last_de && !video_de) begin
        if(pixels!=448) $fatal(1,"line width %d",pixels);
        active_lines=active_lines+1; pixels=0;
    end
    last_de=video_de;
    if(video_vs) begin
        if(frames==1) begin
            if(lines!=264 || active_lines!=224 || audio_frames<50) $fatal(1,"frame counts %d %d %d",lines,active_lines,audio_frames);
            $display("PASS AV: 448x224 active, 264 lines, both I2S slots carry PCM"); $finish;
        end
        frames=frames+1; lines=0; active_lines=0;
    end
    if(video_hs) lines=lines+1;
    if(!video_de && video_rgb!==0) $fatal(1,"nonzero scaler control word");
end
// Observe the DAC wire following each MCLK rising edge; I2S shifts once every
// fourth MCLK. The sender changes LRCK one serial bit ahead of each MSB.
integer mclks=0,serial_bits=0,slot_count=0;
reg old_lr=0; reg [15:0] word=0;
always @(posedge audio_mclk) begin
    #1; mclks=mclks+1;
    if(mclks==4) begin
        mclks=0;
        if(audio_lrck!=old_lr) begin
            if(slot_count>5 && (word!==pcm || serial_bits!=31)) $fatal(1,"bad I2S %h %d",word,serial_bits);
            slot_count=slot_count+1;old_lr=audio_lrck;serial_bits=0;
            if(!audio_lrck) audio_frames=audio_frames+1;
        end else begin if(serial_bits<16) word={word[14:0],audio_dac}; serial_bits=serial_bits+1; end
    end
end
initial begin #36000000; $fatal(1,"timeout"); end
endmodule
