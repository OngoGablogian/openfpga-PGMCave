// Slot 1 is deferred. Each APF request fills one 16 KiB dual-clock RAM,
// and the next request waits until rom_loader has consumed this whole block.
module pgm_slot_stream (
    input wire bridge_clk, sys_clk, pll_locked, all_complete,
    input wire [31:0] slot_size,
    input wire bridge_wr,
    input wire [31:0] bridge_addr, bridge_data,
    output reg target_read = 0,
    output reg [31:0] file_offset = 0, target_length = 0,
    input wire target_ack, target_done,
    input wire [2:0] target_error,
    output reg stream_loaded = 0,
    output reg read_error = 0,
    output wire byte_strobe,
    output reg [7:0] byte_data,
    input wire byte_wait
);
    localparam BLOCK_BYTES = 16384;
    reg [31:0] buffer [0:4095];
    reg [31:0] remaining = 0;
    reg [2:0] bridge_state = 0;
    reg [1:0] read_retries = 0;
    reg block_toggle = 0;
    reg block_last = 0;
    reg [14:0] block_bytes = 0;
    reg consumed_toggle = 0;
    (* async_reg = "true" *) reg [2:0] consumed_sync = 0;
    always @(posedge bridge_clk) begin
        consumed_sync <= {consumed_sync[1:0], consumed_toggle};
        target_read <= 0;
        if (bridge_wr && bridge_addr[31:14] == 0)
            buffer[bridge_addr[13:2]] <= bridge_data;
        if (!pll_locked) begin
            bridge_state <= 0;
            read_error <= 0;
            file_offset <= 0;
            target_length <= 0;
            remaining <= 0;
            block_bytes <= 0;
            block_last <= 0;
            block_toggle <= 0;
            consumed_sync <= 0;
            read_retries <= 0;
        end else case (bridge_state)
            0: if (all_complete && slot_size != 0) begin
                remaining <= slot_size;
                file_offset <= 0;
                bridge_state <= 1;
            end
            1: begin
                target_length <= remaining > BLOCK_BYTES ? BLOCK_BYTES : remaining;
                target_read <= 1;
                bridge_state <= 2;
            end
            // DONE remains high from the previous request until the command
            // bridge starts this one. Its falling level also proves acceptance
            // when the host finishes without exposing an intermediate BUSY.
            2: if (target_ack || !target_done) bridge_state <= 3;
            3: if (target_done) begin
                if (target_error != 0) begin
                    // Nothing in a failed block is visible to the consumer.
                    // Reissue from the same offset before publishing its toggle.
                    if (read_retries == 2) begin
                        read_error <= 1;
                        bridge_state <= 5;
                    end else begin
                        read_retries <= read_retries + 1'b1;
                        bridge_state <= 1;
                    end
                end else begin
                    read_retries <= 0;
                    block_bytes <= target_length[14:0];
                    block_last <= remaining == target_length;
                    block_toggle <= ~block_toggle;
                    bridge_state <= 4;
                end
            end
            4: if (consumed_sync[2] == block_toggle) begin
                file_offset <= file_offset + target_length;
                remaining <= remaining - target_length;
                bridge_state <= block_last ? 5 : 1;
            end
            default: ;  // One game per core boot
        endcase
    end

    (* async_reg = "true" *) reg [2:0] block_sync = 0;
    reg [2:0] sys_state = 0;
    reg [13:0] byte_index = 0;
    reg [14:0] bytes_left = 0;
    reg [31:0] word_data;
    // Memory-ready is generated on the APF clock. Hold the consumer reset
    // until its clock is running and memory-ready has crossed the boundary.
    (* async_reg = "true" *) reg [1:0] sys_ready = 0;
    always @(posedge sys_clk or negedge pll_locked)
        if (!pll_locked) sys_ready <= 0;
        else sys_ready <= {sys_ready[0], 1'b1};

    always @(posedge sys_clk) begin
        block_sync <= {block_sync[1:0], block_toggle};
        word_data <= buffer[byte_index[13:2]];
        if (!sys_ready[1]) begin
            sys_state <= 0;
            stream_loaded <= 0;
            consumed_toggle <= 0;
            block_sync <= 0;
            byte_index <= 0;
            bytes_left <= 0;
        end else case (sys_state)
            0: if (block_sync[2] != consumed_toggle) begin
                byte_index <= 0;
                bytes_left <= block_bytes;
                sys_state <= 1;
            end
            1: sys_state <= 2; // synchronous RAM fetch
            2: if (!byte_wait) begin
                bytes_left <= bytes_left - 1'b1;
                byte_index <= byte_index + 1'b1;
                sys_state <= bytes_left == 1 ? 3 : 1;
            end
            3: if (!byte_wait) begin
                consumed_toggle <= block_sync[2];
                if (block_last) stream_loaded <= 1;
                sys_state <= 0;
            end
        endcase
    end
    assign byte_strobe = sys_state == 2 && !byte_wait;
    always @* case (byte_index[1:0])
        0: byte_data = word_data[31:24];
        1: byte_data = word_data[23:16];
        2: byte_data = word_data[15:8];
        3: byte_data = word_data[7:0];
    endcase
endmodule
