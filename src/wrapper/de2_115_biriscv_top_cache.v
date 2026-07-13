module de2_115_biriscv_top_cache (
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    output wire [17:0] LEDR,
    output wire [8:0]  LEDG
);

    // -------------------------------------------------------------------------
    // PLL: 50 MHz board clock -> 25 MHz CPU clock
    // -------------------------------------------------------------------------
    wire cpu_clk_w;
    wire pll_locked_w;

    pll_25m u_pll_25m (
        .areset (~KEY[0]),
        .inclk0 (CLOCK_50),
        .c0     (cpu_clk_w),
        .locked (pll_locked_w)
    );

    // -------------------------------------------------------------------------
    // Reset synchronizer
    // DE2-115 KEY inputs are active-low.
    // -------------------------------------------------------------------------
    wire rst_async_w = (~KEY[0]) | (~pll_locked_w);

    reg [3:0] rst_sync;

    always @(posedge cpu_clk_w or posedge rst_async_w) begin
        if (rst_async_w)
            rst_sync <= 4'b1111;
        else
            rst_sync <= {rst_sync[2:0], 1'b0};
    end

    wire rst_w = rst_sync[3];

    // -------------------------------------------------------------------------
    // Heartbeat: proves PLL clock and reset are active.
    // -------------------------------------------------------------------------
    reg [31:0] heartbeat_q;

    always @(posedge cpu_clk_w or posedge rst_w) begin
        if (rst_w)
            heartbeat_q <= 32'd0;
        else
            heartbeat_q <= heartbeat_q + 32'd1;
    end

    // =========================================================================
    // Instruction-cache AXI master bus
    // =========================================================================
    wire        axi_i_awvalid_w;
    wire [31:0] axi_i_awaddr_w;
    wire [3:0]  axi_i_awid_w;
    wire [7:0]  axi_i_awlen_w;
    wire [1:0]  axi_i_awburst_w;
    wire        axi_i_awready_w;

    wire        axi_i_wvalid_w;
    wire [31:0] axi_i_wdata_w;
    wire [3:0]  axi_i_wstrb_w;
    wire        axi_i_wlast_w;
    wire        axi_i_wready_w;

    wire        axi_i_bvalid_w;
    wire [1:0]  axi_i_bresp_w;
    wire [3:0]  axi_i_bid_w;
    wire        axi_i_bready_w;

    wire        axi_i_arvalid_w;
    wire [31:0] axi_i_araddr_w;
    wire [3:0]  axi_i_arid_w;
    wire [7:0]  axi_i_arlen_w;
    wire [1:0]  axi_i_arburst_w;
    wire        axi_i_arready_w;

    wire        axi_i_rvalid_w;
    wire [31:0] axi_i_rdata_w;
    wire [1:0]  axi_i_rresp_w;
    wire [3:0]  axi_i_rid_w;
    wire        axi_i_rlast_w;
    wire        axi_i_rready_w;

    // =========================================================================
    // Data-cache AXI master bus
    // =========================================================================
    wire        axi_d_awvalid_w;
    wire [31:0] axi_d_awaddr_w;
    wire [3:0]  axi_d_awid_w;
    wire [7:0]  axi_d_awlen_w;
    wire [1:0]  axi_d_awburst_w;
    wire        axi_d_awready_w;

    wire        axi_d_wvalid_w;
    wire [31:0] axi_d_wdata_w;
    wire [3:0]  axi_d_wstrb_w;
    wire        axi_d_wlast_w;
    wire        axi_d_wready_w;

    wire        axi_d_bvalid_w;
    wire [1:0]  axi_d_bresp_w;
    wire [3:0]  axi_d_bid_w;
    wire        axi_d_bready_w;

    wire        axi_d_arvalid_w;
    wire [31:0] axi_d_araddr_w;
    wire [3:0]  axi_d_arid_w;
    wire [7:0]  axi_d_arlen_w;
    wire [1:0]  axi_d_arburst_w;
    wire        axi_d_arready_w;

    wire        axi_d_rvalid_w;
    wire [31:0] axi_d_rdata_w;
    wire [1:0]  axi_d_rresp_w;
    wire [3:0]  axi_d_rid_w;
    wire        axi_d_rlast_w;
    wire        axi_d_rready_w;

    // -------------------------------------------------------------------------
    // biRISC-V with 16-KiB 2-way I-cache and 16-KiB 2-way D-cache.
    // CPU feature configuration is inherited from Case C.
    // -------------------------------------------------------------------------
    riscv_top #(
        .CORE_ID(0),
        .ICACHE_AXI_ID(0),
        .DCACHE_AXI_ID(1),

        .SUPPORT_BRANCH_PREDICTION(1),
        .SUPPORT_MULDIV(1),
        .SUPPORT_SUPER(0),
        .SUPPORT_MMU(0),
        .SUPPORT_DUAL_ISSUE(1),
        .SUPPORT_LOAD_BYPASS(1),
        .SUPPORT_MUL_BYPASS(1),
        .SUPPORT_REGFILE_XILINX(0),
        .EXTRA_DECODE_STAGE(0),

        .MEM_CACHE_ADDR_MIN(32'h80000000),
        .MEM_CACHE_ADDR_MAX(32'h8fffffff),
        .NUM_BTB_ENTRIES(32),
        .NUM_BTB_ENTRIES_W(5),
        .NUM_BHT_ENTRIES(512),
        .NUM_BHT_ENTRIES_W(9),
        .RAS_ENABLE(1),
        .GSHARE_ENABLE(0),
        .BHT_ENABLE(1),
        .NUM_RAS_ENTRIES(8),
        .NUM_RAS_ENTRIES_W(3)
    ) u_cpu (
        .clk_i(cpu_clk_w),
        .rst_i(rst_w),

        // Instruction AXI response inputs
        .axi_i_awready_i(axi_i_awready_w),
        .axi_i_wready_i (axi_i_wready_w),
        .axi_i_bvalid_i (axi_i_bvalid_w),
        .axi_i_bresp_i  (axi_i_bresp_w),
        .axi_i_bid_i    (axi_i_bid_w),
        .axi_i_arready_i(axi_i_arready_w),
        .axi_i_rvalid_i (axi_i_rvalid_w),
        .axi_i_rdata_i  (axi_i_rdata_w),
        .axi_i_rresp_i  (axi_i_rresp_w),
        .axi_i_rid_i    (axi_i_rid_w),
        .axi_i_rlast_i  (axi_i_rlast_w),

        // Data AXI response inputs
        .axi_d_awready_i(axi_d_awready_w),
        .axi_d_wready_i (axi_d_wready_w),
        .axi_d_bvalid_i (axi_d_bvalid_w),
        .axi_d_bresp_i  (axi_d_bresp_w),
        .axi_d_bid_i    (axi_d_bid_w),
        .axi_d_arready_i(axi_d_arready_w),
        .axi_d_rvalid_i (axi_d_rvalid_w),
        .axi_d_rdata_i  (axi_d_rdata_w),
        .axi_d_rresp_i  (axi_d_rresp_w),
        .axi_d_rid_i    (axi_d_rid_w),
        .axi_d_rlast_i  (axi_d_rlast_w),

        .intr_i(1'b0),
        .reset_vector_i(32'h00000000),

        // Instruction AXI request outputs
        .axi_i_awvalid_o(axi_i_awvalid_w),
        .axi_i_awaddr_o (axi_i_awaddr_w),
        .axi_i_awid_o   (axi_i_awid_w),
        .axi_i_awlen_o  (axi_i_awlen_w),
        .axi_i_awburst_o(axi_i_awburst_w),
        .axi_i_wvalid_o (axi_i_wvalid_w),
        .axi_i_wdata_o  (axi_i_wdata_w),
        .axi_i_wstrb_o  (axi_i_wstrb_w),
        .axi_i_wlast_o  (axi_i_wlast_w),
        .axi_i_bready_o (axi_i_bready_w),
        .axi_i_arvalid_o(axi_i_arvalid_w),
        .axi_i_araddr_o (axi_i_araddr_w),
        .axi_i_arid_o   (axi_i_arid_w),
        .axi_i_arlen_o  (axi_i_arlen_w),
        .axi_i_arburst_o(axi_i_arburst_w),
        .axi_i_rready_o (axi_i_rready_w),

        // Data AXI request outputs
        .axi_d_awvalid_o(axi_d_awvalid_w),
        .axi_d_awaddr_o (axi_d_awaddr_w),
        .axi_d_awid_o   (axi_d_awid_w),
        .axi_d_awlen_o  (axi_d_awlen_w),
        .axi_d_awburst_o(axi_d_awburst_w),
        .axi_d_wvalid_o (axi_d_wvalid_w),
        .axi_d_wdata_o  (axi_d_wdata_w),
        .axi_d_wstrb_o  (axi_d_wstrb_w),
        .axi_d_wlast_o  (axi_d_wlast_w),
        .axi_d_bready_o (axi_d_bready_w),
        .axi_d_arvalid_o(axi_d_arvalid_w),
        .axi_d_araddr_o (axi_d_araddr_w),
        .axi_d_arid_o   (axi_d_arid_w),
        .axi_d_arlen_o  (axi_d_arlen_w),
        .axi_d_arburst_o(axi_d_arburst_w),
        .axi_d_rready_o (axi_d_rready_w)
    );

    // -------------------------------------------------------------------------
    // Instruction backing RAM: 64 KiB, mirrored by low address bits.
    // The I-cache only uses the read channels but all AXI channels are connected.
    // -------------------------------------------------------------------------
    axi_imem_32 #(
        .ADDR_WIDTH(16)
    ) u_imem (
        .clk_i(cpu_clk_w),
        .rst_i(rst_w),

        .axi_awvalid_i(axi_i_awvalid_w),
        .axi_awaddr_i (axi_i_awaddr_w),
        .axi_awid_i   (axi_i_awid_w),
        .axi_awlen_i  (axi_i_awlen_w),
        .axi_awburst_i(axi_i_awburst_w),
        .axi_awready_o(axi_i_awready_w),

        .axi_wvalid_i(axi_i_wvalid_w),
        .axi_wdata_i (axi_i_wdata_w),
        .axi_wstrb_i (axi_i_wstrb_w),
        .axi_wlast_i (axi_i_wlast_w),
        .axi_wready_o(axi_i_wready_w),

        .axi_bvalid_o(axi_i_bvalid_w),
        .axi_bresp_o (axi_i_bresp_w),
        .axi_bid_o   (axi_i_bid_w),
        .axi_bready_i(axi_i_bready_w),

        .axi_arvalid_i(axi_i_arvalid_w),
        .axi_araddr_i (axi_i_araddr_w),
        .axi_arid_i   (axi_i_arid_w),
        .axi_arlen_i  (axi_i_arlen_w),
        .axi_arburst_i(axi_i_arburst_w),
        .axi_arready_o(axi_i_arready_w),

        .axi_rvalid_o(axi_i_rvalid_w),
        .axi_rdata_o (axi_i_rdata_w),
        .axi_rresp_o (axi_i_rresp_w),
        .axi_rid_o   (axi_i_rid_w),
        .axi_rlast_o (axi_i_rlast_w),
        .axi_rready_i(axi_i_rready_w)
    );

    // -------------------------------------------------------------------------
    // Data backing RAM: 64 KiB, mirrored by low address bits.
    // Addresses 0x8000_0000... map into this RAM for cacheable data tests.
    // -------------------------------------------------------------------------
    axi_dmem_32 #(
        .ADDR_WIDTH(16)
    ) u_dmem (
        .clk_i(cpu_clk_w),
        .rst_i(rst_w),

        .axi_awvalid_i(axi_d_awvalid_w),
        .axi_awaddr_i (axi_d_awaddr_w),
        .axi_awid_i   (axi_d_awid_w),
        .axi_awlen_i  (axi_d_awlen_w),
        .axi_awburst_i(axi_d_awburst_w),
        .axi_awready_o(axi_d_awready_w),

        .axi_wvalid_i(axi_d_wvalid_w),
        .axi_wdata_i (axi_d_wdata_w),
        .axi_wstrb_i (axi_d_wstrb_w),
        .axi_wlast_i (axi_d_wlast_w),
        .axi_wready_o(axi_d_wready_w),

        .axi_bvalid_o(axi_d_bvalid_w),
        .axi_bresp_o (axi_d_bresp_w),
        .axi_bid_o   (axi_d_bid_w),
        .axi_bready_i(axi_d_bready_w),

        .axi_arvalid_i(axi_d_arvalid_w),
        .axi_araddr_i (axi_d_araddr_w),
        .axi_arid_i   (axi_d_arid_w),
        .axi_arlen_i  (axi_d_arlen_w),
        .axi_arburst_i(axi_d_arburst_w),
        .axi_arready_o(axi_d_arready_w),

        .axi_rvalid_o(axi_d_rvalid_w),
        .axi_rdata_o (axi_d_rdata_w),
        .axi_rresp_o (axi_d_rresp_w),
        .axi_rid_o   (axi_d_rid_w),
        .axi_rlast_o (axi_d_rlast_w),
        .axi_rready_i(axi_d_rready_w)
    );

    // -------------------------------------------------------------------------
    // MMIO observation register
    // CPU writes to 0x9000_0000 are captured for LED display.
    //
    // The data AXI RAM still returns the normal AXI write response.
    // This logic only observes the completed AXI address/data handshakes.
    // -------------------------------------------------------------------------
    reg [31:0] mmio_awaddr_q;
    reg        mmio_aw_pending_q;
    reg [7:0]  led_mmio_q;

    always @(posedge cpu_clk_w or posedge rst_w) begin
        if (rst_w) begin
            mmio_awaddr_q    <= 32'h00000000;
            mmio_aw_pending_q <= 1'b0;
            led_mmio_q       <= 8'h00;
        end
        else begin
            // AXI write-address handshake
            if (axi_d_awvalid_w && axi_d_awready_w) begin
                mmio_awaddr_q     <= axi_d_awaddr_w;
                mmio_aw_pending_q <= 1'b1;
            end

            // AXI write-data handshake
            if (axi_d_wvalid_w &&
                axi_d_wready_w &&
                mmio_aw_pending_q) begin

                if (mmio_awaddr_q == 32'h90000000)
                    led_mmio_q <= axi_d_wdata_w[7:0];

                if (axi_d_wlast_w)
                    mmio_aw_pending_q <= 1'b0;
            end
        end
    end


    // -------------------------------------------------------------------------
    // Debug LEDs
    // -------------------------------------------------------------------------
    assign LEDR[0]    = heartbeat_q[24];
    assign LEDR[1]    = rst_w;
    assign LEDR[2]    = axi_i_arvalid_w;
    assign LEDR[3]    = axi_i_rvalid_w;
    assign LEDR[4]    = axi_i_rlast_w;
    assign LEDR[5]    = axi_d_arvalid_w;
    assign LEDR[6]    = axi_d_rvalid_w;
    assign LEDR[7]    = axi_d_awvalid_w;
    assign LEDR[8]    = axi_d_wvalid_w;
    assign LEDR[9]    = axi_d_bvalid_w;
    assign LEDR[17:10] = led_mmio_q;

    assign LEDG[0] = pll_locked_w;
    assign LEDG[1] = ~rst_w;
    assign LEDG[2] = heartbeat_q[23];
    assign LEDG[3] = axi_i_arready_w;
    assign LEDG[4] = axi_i_rready_w;
    assign LEDG[5] = axi_d_arready_w;
    assign LEDG[6] = axi_d_rready_w;
    assign LEDG[7] = axi_d_awready_w;
    assign LEDG[8] = axi_d_wready_w;

endmodule
