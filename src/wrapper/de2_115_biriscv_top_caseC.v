module de2_115_biriscv_top_caseC (
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    output wire [17:0] LEDR,
    output wire [8:0]  LEDG
);
    // ------------------------------------------------------------
    // PLL: 50 MHz board clock -> 25 MHz CPU clock
    // ------------------------------------------------------------
    wire cpu_clk_w;
    wire pll_locked_w;

    pll_25m u_pll_25m (
        .areset (~KEY[0]),
        .inclk0 (CLOCK_50),
        .c0     (cpu_clk_w),
        .locked (pll_locked_w)
    );

    // Reset
    // DE2-115 KEY is active-low.
    // Reset asserted when KEY[0] is pressed or PLL is not locked.
    // ------------------------------------------------------------
    wire rst_async_w = (~KEY[0]) | (~pll_locked_w);

    reg [3:0] rst_sync;

    always @(posedge cpu_clk_w or posedge rst_async_w) begin
        if (rst_async_w)
            rst_sync <= 4'b1111;
        else
            rst_sync <= {rst_sync[2:0], 1'b0};
    end

    wire rst_w = rst_sync[3];

    // ------------------------------------------------------------
    // Simple heartbeat counter.
    // This only proves that FPGA clock/reset are alive.
    // CPU execution will be checked in a later step.
    // ------------------------------------------------------------
    reg [31:0] heartbeat_q;

    always @(posedge cpu_clk_w or posedge rst_w) begin
        if (rst_w)
            heartbeat_q <= 32'd0;
        else
            heartbeat_q <= heartbeat_q + 32'd1;
    end

    // ------------------------------------------------------------
    // Wires for unused AXI outputs from riscv_tcm_top
    // ------------------------------------------------------------
    wire        axi_i_awvalid_w;
    wire [31:0] axi_i_awaddr_w;
    wire        axi_i_wvalid_w;
    wire [31:0] axi_i_wdata_w;
    wire [3:0]  axi_i_wstrb_w;
    wire        axi_i_bready_w;
    wire        axi_i_arvalid_w;
    wire [31:0] axi_i_araddr_w;
    wire        axi_i_rready_w;

    wire        axi_t_awready_w;
    wire        axi_t_wready_w;
    wire        axi_t_bvalid_w;
    wire [1:0]  axi_t_bresp_w;
    wire [3:0]  axi_t_bid_w;
    wire        axi_t_arready_w;
    wire        axi_t_rvalid_w;
    wire [31:0] axi_t_rdata_w;
    wire [1:0]  axi_t_rresp_w;
    wire [3:0]  axi_t_rid_w;
    wire        axi_t_rlast_w;

    // ------------------------------------------------------------
    // biRISC-V TCM top
    // Initial bring-up:
    // - No external AXI memory.
    // - No AXI loader.
    // - No interrupt.
    // - TCM content/program will be handled in later steps.
    // ------------------------------------------------------------
    riscv_tcm_top #(
        .BOOT_VECTOR(32'h00000000),
        .CORE_ID(0),
        .TCM_MEM_BASE(32'h00000000),

        // Start with the real dual-issue configuration.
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
        .rst_cpu_i(rst_w),

        // External AXI master response inputs: no external memory for now.
        .axi_i_awready_i(1'b0),
        .axi_i_wready_i(1'b0),
        .axi_i_bvalid_i(1'b0),
        .axi_i_bresp_i(2'b00),
        .axi_i_arready_i(1'b0),
        .axi_i_rvalid_i(1'b0),
        .axi_i_rdata_i(32'h00000000),
        .axi_i_rresp_i(2'b00),

        // AXI TCM slave input: no loader yet.
        .axi_t_awvalid_i(1'b0),
        .axi_t_awaddr_i(32'h00000000),
        .axi_t_awid_i(4'h0),
        .axi_t_awlen_i(8'h00),
        .axi_t_awburst_i(2'b01),
        .axi_t_wvalid_i(1'b0),
        .axi_t_wdata_i(32'h00000000),
        .axi_t_wstrb_i(4'h0),
        .axi_t_wlast_i(1'b0),
        .axi_t_bready_i(1'b1),
        .axi_t_arvalid_i(1'b0),
        .axi_t_araddr_i(32'h00000000),
        .axi_t_arid_i(4'h0),
        .axi_t_arlen_i(8'h00),
        .axi_t_arburst_i(2'b01),
        .axi_t_rready_i(1'b1),

        .intr_i(32'h00000000),

        // External AXI master outputs
        .axi_i_awvalid_o(axi_i_awvalid_w),
        .axi_i_awaddr_o(axi_i_awaddr_w),
        .axi_i_wvalid_o(axi_i_wvalid_w),
        .axi_i_wdata_o(axi_i_wdata_w),
        .axi_i_wstrb_o(axi_i_wstrb_w),
        .axi_i_bready_o(axi_i_bready_w),
        .axi_i_arvalid_o(axi_i_arvalid_w),
        .axi_i_araddr_o(axi_i_araddr_w),
        .axi_i_rready_o(axi_i_rready_w),

        // AXI TCM slave outputs
        .axi_t_awready_o(axi_t_awready_w),
        .axi_t_wready_o(axi_t_wready_w),
        .axi_t_bvalid_o(axi_t_bvalid_w),
        .axi_t_bresp_o(axi_t_bresp_w),
        .axi_t_bid_o(axi_t_bid_w),
        .axi_t_arready_o(axi_t_arready_w),
        .axi_t_rvalid_o(axi_t_rvalid_w),
        .axi_t_rdata_o(axi_t_rdata_w),
        .axi_t_rresp_o(axi_t_rresp_w),
        .axi_t_rid_o(axi_t_rid_w),
        .axi_t_rlast_o(axi_t_rlast_w)
    );

    // ------------------------------------------------------------
    // Temporary debug LEDs
    // ------------------------------------------------------------
    assign LEDR[0]  = heartbeat_q[24];   // slow blink at 50 MHz
    assign LEDR[1]  = rst_w;             // reset status
    assign LEDR[2]  = axi_i_awvalid_w;
    assign LEDR[3]  = axi_i_wvalid_w;
    assign LEDR[4]  = axi_i_arvalid_w;
    assign LEDR[5]  = axi_i_bready_w;
    assign LEDR[6]  = axi_i_rready_w;
    assign LEDR[17:7] = 11'b0;

    assign LEDG[0] = pll_locked_w;             // CPU released from reset
    assign LEDG[1] = heartbeat_q[23];
    assign LEDG[2] = axi_t_awready_w;
    assign LEDG[3] = axi_t_wready_w;
    assign LEDG[4] = axi_t_bvalid_w;
    assign LEDG[5] = axi_t_arready_w;
    assign LEDG[6] = axi_t_rvalid_w;
    assign LEDG[7] = axi_t_rlast_w;
    assign LEDG[8] = 1'b0;

endmodule