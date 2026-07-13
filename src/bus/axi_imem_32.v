// -----------------------------------------------------------------------------
// Explicit Intel altsyncram AXI backing RAM for Cyclone IV E.
// Port A: AXI write channel with byte enable.
// Port B: AXI read channel.
// -----------------------------------------------------------------------------
module axi_imem_32 #(
    parameter ADDR_WIDTH = 16
)(
    input  wire        clk_i,
    input  wire        rst_i,

    input  wire        axi_awvalid_i,
    input  wire [31:0] axi_awaddr_i,
    input  wire [3:0]  axi_awid_i,
    input  wire [7:0]  axi_awlen_i,
    input  wire [1:0]  axi_awburst_i,
    output wire        axi_awready_o,

    input  wire        axi_wvalid_i,
    input  wire [31:0] axi_wdata_i,
    input  wire [3:0]  axi_wstrb_i,
    input  wire        axi_wlast_i,
    output wire        axi_wready_o,

    output wire        axi_bvalid_o,
    output wire [1:0]  axi_bresp_o,
    output wire [3:0]  axi_bid_o,
    input  wire        axi_bready_i,

    input  wire        axi_arvalid_i,
    input  wire [31:0] axi_araddr_i,
    input  wire [3:0]  axi_arid_i,
    input  wire [7:0]  axi_arlen_i,
    input  wire [1:0]  axi_arburst_i,
    output wire        axi_arready_o,

    output wire        axi_rvalid_o,
    output wire [31:0] axi_rdata_o,
    output wire [1:0]  axi_rresp_o,
    output wire [3:0]  axi_rid_o,
    output wire        axi_rlast_o,
    input  wire        axi_rready_i
);

    localparam integer RAM_ADDR_WIDTH = ADDR_WIDTH - 2;
    localparam integer RAM_WORDS      = (1 << RAM_ADDR_WIDTH);

    // -------------------------------------------------------------------------
    // AXI write channel state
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
    assign axi_bresp_o   = 2'b00;
    assign axi_bid_o     = bid_q;

    wire write_fire_w = axi_wvalid_i & axi_wready_o;

    // -------------------------------------------------------------------------
    // AXI read channel state
    // -------------------------------------------------------------------------
    reg        rd_active_q;
    reg [31:0] rd_addr_q;
    reg [7:0]  rd_beats_left_q;
    reg [1:0]  rd_burst_q;
    reg [3:0]  rd_id_q;

    reg        rd_pending_q;
    reg        rd_pending_last_q;

    reg        rvalid_q;
    reg [31:0] rdata_q;
    reg        rlast_q;

    assign axi_arready_o = ~rd_active_q & ~rd_pending_q & ~rvalid_q;
    assign axi_rvalid_o  = rvalid_q;
    assign axi_rdata_o   = rdata_q;
    assign axi_rresp_o   = 2'b00;
    assign axi_rid_o     = rd_id_q;
    assign axi_rlast_o   = rlast_q;

    wire read_issue_w = rd_active_q & ~rd_pending_q & ~rvalid_q;

    // -------------------------------------------------------------------------
    // Explicit Cyclone IV M9K memory
    // -------------------------------------------------------------------------
    wire [31:0] ram_q_b_w;

    altsyncram #(
        .operation_mode                     ("DUAL_PORT"),
        .intended_device_family             ("Cyclone IV E"),
        .ram_block_type                     ("M9K"),

        .width_a                            (32),
        .widthad_a                          (RAM_ADDR_WIDTH),
        .numwords_a                         (RAM_WORDS),
        .width_byteena_a                    (4),

        .width_b                            (32),
        .widthad_b                          (RAM_ADDR_WIDTH),
        .numwords_b                         (RAM_WORDS),

        .address_reg_b                      ("CLOCK0"),
        .rdcontrol_reg_b                    ("CLOCK0"),
        .outdata_reg_b                      ("UNREGISTERED"),

        .read_during_write_mode_mixed_ports ("DONT_CARE"),

        .init_file                          ("firmware_cache.mif"),
        .init_file_layout                   ("PORT_B"),
        .power_up_uninitialized             ("FALSE"),

        .lpm_type                           ("altsyncram")
    ) u_ram (
        .clock0         (clk_i),

        .address_a      (wr_addr_q[ADDR_WIDTH-1:2]),
        .data_a         (axi_wdata_i),
        .wren_a         (write_fire_w),
        .byteena_a      (axi_wstrb_i),

        .address_b      (rd_addr_q[ADDR_WIDTH-1:2]),
        .data_b         (32'b0),
        .wren_b         (1'b0),
        .rden_b         (read_issue_w),
        .byteena_b      (1'b1),
        .q_b            (ram_q_b_w),

        .rden_a         (1'b1),
        .q_a            (),

        .aclr0          (1'b0),
        .addressstall_a (1'b0),
        .addressstall_b (1'b0),
        .clocken0       (1'b1),
        .eccstatus      ()
    );

    // -------------------------------------------------------------------------
    // AXI control
    // -------------------------------------------------------------------------
    always @(posedge clk_i or posedge rst_i) begin
        if (rst_i) begin
            wr_active_q       <= 1'b0;
            wr_addr_q         <= 32'b0;
            wr_beats_left_q   <= 8'b0;
            wr_burst_q        <= 2'b01;
            wr_id_q           <= 4'b0;
            bvalid_q          <= 1'b0;
            bid_q             <= 4'b0;

            rd_active_q       <= 1'b0;
            rd_addr_q         <= 32'b0;
            rd_beats_left_q   <= 8'b0;
            rd_burst_q        <= 2'b01;
            rd_id_q           <= 4'b0;
            rd_pending_q      <= 1'b0;
            rd_pending_last_q <= 1'b0;

            rvalid_q          <= 1'b0;
            rdata_q           <= 32'b0;
            rlast_q           <= 1'b0;
        end
        else begin
            // Write address handshake
            if (axi_awvalid_i && axi_awready_o) begin
                wr_active_q     <= 1'b1;
                wr_addr_q       <= axi_awaddr_i;
                wr_beats_left_q <= axi_awlen_i;
                wr_burst_q      <= axi_awburst_i;
                wr_id_q         <= axi_awid_i;
            end

            // Write data handshake
            if (write_fire_w) begin
                if ((wr_beats_left_q == 8'd0) || axi_wlast_i) begin
                    wr_active_q <= 1'b0;
                    bvalid_q    <= 1'b1;
                    bid_q       <= wr_id_q;
                end
                else begin
                    wr_beats_left_q <= wr_beats_left_q - 8'd1;
                    if (wr_burst_q == 2'b01)
                        wr_addr_q <= wr_addr_q + 32'd4;
                end
            end

            if (bvalid_q && axi_bready_i)
                bvalid_q <= 1'b0;

            // Read address handshake
            if (axi_arvalid_i && axi_arready_o) begin
                rd_active_q     <= 1'b1;
                rd_addr_q       <= axi_araddr_i;
                rd_beats_left_q <= axi_arlen_i;
                rd_burst_q      <= axi_arburst_i;
                rd_id_q         <= axi_arid_i;
            end

            // Launch one synchronous M9K read
            if (read_issue_w) begin
                rd_pending_q      <= 1'b1;
                rd_pending_last_q <= (rd_beats_left_q == 8'd0);
            end

            // Port B data is available after the registered read address
            if (rd_pending_q) begin
                rdata_q      <= ram_q_b_w;
                rlast_q      <= rd_pending_last_q;
                rvalid_q     <= 1'b1;
                rd_pending_q <= 1'b0;
            end

            // Read response handshake
            if (rvalid_q && axi_rready_i) begin
                rvalid_q <= 1'b0;

                if (rlast_q) begin
                    rd_active_q <= 1'b0;
                    rlast_q     <= 1'b0;
                end
                else begin
                    rd_beats_left_q <= rd_beats_left_q - 8'd1;
                    if (rd_burst_q == 2'b01)
                        rd_addr_q <= rd_addr_q + 32'd4;
                end
            end
        end
    end

endmodule
