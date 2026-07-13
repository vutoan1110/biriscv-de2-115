// -----------------------------------------------------------------------------
// Simple single-clock AXI4 RAM for biRISC-V cache backing memory.
// - 32-bit data bus, 4-bit AXI ID.
// - Supports INCR/FIXED bursts, byte write strobes and one outstanding
//   read plus one outstanding write transaction.
// - Intended for FPGA bring-up and cache refill/write-back testing.
// - Address space is mirrored using the low ADDR_WIDTH address bits.
// -----------------------------------------------------------------------------
module axi_ram_32 #(
    parameter ADDR_WIDTH = 16,                  // 64 KiB when ADDR_WIDTH = 16
    parameter INIT_FILE  = ""
)(
    input  wire        clk_i,
    input  wire        rst_i,

    // AXI write address channel
    input  wire        axi_awvalid_i,
    input  wire [31:0] axi_awaddr_i,
    input  wire [3:0]  axi_awid_i,
    input  wire [7:0]  axi_awlen_i,
    input  wire [1:0]  axi_awburst_i,
    output wire        axi_awready_o,

    // AXI write data channel
    input  wire        axi_wvalid_i,
    input  wire [31:0] axi_wdata_i,
    input  wire [3:0]  axi_wstrb_i,
    input  wire        axi_wlast_i,
    output wire        axi_wready_o,

    // AXI write response channel
    output wire        axi_bvalid_o,
    output wire [1:0]  axi_bresp_o,
    output wire [3:0]  axi_bid_o,
    input  wire        axi_bready_i,

    // AXI read address channel
    input  wire        axi_arvalid_i,
    input  wire [31:0] axi_araddr_i,
    input  wire [3:0]  axi_arid_i,
    input  wire [7:0]  axi_arlen_i,
    input  wire [1:0]  axi_arburst_i,
    output wire        axi_arready_o,

    // AXI read data channel
    output wire        axi_rvalid_o,
    output wire [31:0] axi_rdata_o,
    output wire [1:0]  axi_rresp_o,
    output wire [3:0]  axi_rid_o,
    output wire        axi_rlast_o,
    input  wire        axi_rready_i
);

    localparam WORDS = (1 << (ADDR_WIDTH - 2));

    reg [31:0] mem [0:WORDS-1];

    // integer init_idx;
    // initial begin
    //     // RISC-V NOP: addi x0, x0, 0
    //     for (init_idx = 0; init_idx < WORDS; init_idx = init_idx + 1)
    //         mem[init_idx] = 32'h00000013;

    //     if (INIT_FILE != "")
    //         $readmemh(INIT_FILE, mem);
    // end
    
    // Optional memory initialization from a HEX file.
    // Do not initialize all words using a procedural loop because
    // Quartus 20.1 limits elaboration loops to 5000 iterations.
    initial begin
        if (INIT_FILE != "")
            $readmemh(INIT_FILE, mem);
    end

    // -------------------------------------------------------------------------
    // Write transaction state
    // -------------------------------------------------------------------------
    reg        wr_active_q;
    reg [31:0] wr_addr_q;
    reg [7:0]  wr_beats_left_q;
    reg [1:0]  wr_burst_q;
    reg [3:0]  wr_id_q;

    reg        bvalid_q;
    reg [3:0]  bid_q;

    assign axi_awready_o = ~wr_active_q & ~bvalid_q;
    assign axi_wready_o  =  wr_active_q & ~bvalid_q;

    assign axi_bvalid_o  = bvalid_q;
    assign axi_bresp_o   = 2'b00; // OKAY
    assign axi_bid_o     = bid_q;

    // -------------------------------------------------------------------------
    // Read transaction state
    // -------------------------------------------------------------------------
    reg        rd_active_q;
    reg [31:0] rd_addr_q;
    reg [7:0]  rd_beats_left_q;
    reg [1:0]  rd_burst_q;
    reg [3:0]  rd_id_q;

    reg        rvalid_q;
    reg [31:0] rdata_q;
    reg        rlast_q;

    assign axi_arready_o = ~rd_active_q & ~rvalid_q;

    assign axi_rvalid_o  = rvalid_q;
    assign axi_rdata_o   = rdata_q;
    assign axi_rresp_o   = 2'b00; // OKAY
    assign axi_rid_o     = rd_id_q;
    assign axi_rlast_o   = rlast_q;

    // -------------------------------------------------------------------------
    // AXI state machines and RAM accesses
    // -------------------------------------------------------------------------
    always @(posedge clk_i or posedge rst_i) begin
        if (rst_i) begin
            wr_active_q     <= 1'b0;
            wr_addr_q       <= 32'b0;
            wr_beats_left_q <= 8'b0;
            wr_burst_q      <= 2'b01;
            wr_id_q         <= 4'b0;
            bvalid_q        <= 1'b0;
            bid_q           <= 4'b0;

            rd_active_q     <= 1'b0;
            rd_addr_q       <= 32'b0;
            rd_beats_left_q <= 8'b0;
            rd_burst_q      <= 2'b01;
            rd_id_q         <= 4'b0;
            rvalid_q        <= 1'b0;
            rdata_q         <= 32'b0;
            rlast_q         <= 1'b0;
        end else begin
            // -----------------------------
            // Capture a write address burst
            // -----------------------------
            if (axi_awvalid_i && axi_awready_o) begin
                wr_active_q     <= 1'b1;
                wr_addr_q       <= axi_awaddr_i;
                wr_beats_left_q <= axi_awlen_i;
                wr_burst_q      <= axi_awburst_i;
                wr_id_q         <= axi_awid_i;
            end

            // -----------------------------
            // Accept one write data beat
            // -----------------------------
            if (axi_wvalid_i && axi_wready_o) begin
                if (axi_wstrb_i[0])
                    mem[wr_addr_q[ADDR_WIDTH-1:2]][7:0] <= axi_wdata_i[7:0];
                if (axi_wstrb_i[1])
                    mem[wr_addr_q[ADDR_WIDTH-1:2]][15:8] <= axi_wdata_i[15:8];
                if (axi_wstrb_i[2])
                    mem[wr_addr_q[ADDR_WIDTH-1:2]][23:16] <= axi_wdata_i[23:16];
                if (axi_wstrb_i[3])
                    mem[wr_addr_q[ADDR_WIDTH-1:2]][31:24] <= axi_wdata_i[31:24];

                // Complete on the expected final beat. axi_wlast_i is also
                // accepted as an early termination guard.
                if ((wr_beats_left_q == 8'd0) || axi_wlast_i) begin
                    wr_active_q <= 1'b0;
                    bvalid_q    <= 1'b1;
                    bid_q       <= wr_id_q;
                end else begin
                    wr_beats_left_q <= wr_beats_left_q - 8'd1;
                    if (wr_burst_q == 2'b01) // INCR
                        wr_addr_q <= wr_addr_q + 32'd4;
                end
            end

            if (bvalid_q && axi_bready_i)
                bvalid_q <= 1'b0;

            // -----------------------------
            // Capture a read address burst
            // -----------------------------
            if (axi_arvalid_i && axi_arready_o) begin
                rd_active_q     <= 1'b1;
                rd_addr_q       <= axi_araddr_i;
                rd_beats_left_q <= axi_arlen_i;
                rd_burst_q      <= axi_arburst_i;
                rd_id_q         <= axi_arid_i;
            end

            // Synchronous RAM read. This implementation intentionally inserts
            // a bubble between beats; it is functionally correct for cache
            // refill and simplifies RAM inference on Cyclone IV.
            if (rd_active_q && !rvalid_q) begin
                rdata_q  <= mem[rd_addr_q[ADDR_WIDTH-1:2]];
                rlast_q  <= (rd_beats_left_q == 8'd0);
                rvalid_q <= 1'b1;
            end

            if (rvalid_q && axi_rready_i) begin
                rvalid_q <= 1'b0;

                if (rlast_q) begin
                    rd_active_q <= 1'b0;
                    rlast_q     <= 1'b0;
                end else begin
                    rd_beats_left_q <= rd_beats_left_q - 8'd1;
                    if (rd_burst_q == 2'b01) // INCR
                        rd_addr_q <= rd_addr_q + 32'd4;
                end
            end
        end
    end

endmodule
