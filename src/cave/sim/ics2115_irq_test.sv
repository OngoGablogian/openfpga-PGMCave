module tb;
    logic [31:0] osc,vol;
    logic [4:0] last,active;
    wire [31:0] grant;
    wire [4:0] voice;
    wire found,os,vs;
    ics2115_irq_arbiter dut(osc,vol,last,active,grant,voice,found,os,vs);
    integer tested=0;
    task check;
        reg [31:0] expected;
        reg [4:0] index,chosen;
        begin
            #1; expected=0; chosen=0;
            for (int j=1;j<=32;j++) begin
                index=last+j;
                if (!expected && index<=active && (osc[index] || vol[index])) begin
                    expected[index]=1; chosen=index;
                end
            end
            if (grant !== expected || found !== (|expected) || voice !== chosen ||
                os !== (|(expected & osc)) || vs !== (|(expected & vol))) $fatal(1,"IRQV mismatch");
            tested=tested+1;
        end
    endtask
    initial begin
        for(int l=0;l<32;l++) for(int a=0;a<32;a++) begin
            last=l; active=a; osc=0;vol=0;check();
            osc='1;vol='1;check();
            for(int i=0;i<32;i++) begin osc=32'd1 << i;vol=0;check();end
            for(int r=0;r<16;r++) begin osc=$random;vol=$random;check();end
        end
        $display("PASS IRQV %d cases",tested); $finish;
    end
endmodule
