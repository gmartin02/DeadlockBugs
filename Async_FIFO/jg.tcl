analyze -sv09 \
    async_fifo.sv \
    async_fifo_formal.sv \
    formal_top.sv

elaborate -top formal_top

clock wr_clk
clock rd_clk

reset -expression {!rd_rst_n}
reset -expression {!wr_rst_n}

prove -all