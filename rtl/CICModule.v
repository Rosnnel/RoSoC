module CICModule #(parameter CTRLADDR = 16'h0450,STATUSADDR = 16'h0451,DATAINADDR = 16'h0452,DATAOUTADDR = 16'h0453)
(clk,reset,RespReady,Address,ReceivedData,ResponseData,Busy,RdWr);

    localparam N    = 4;
    localparam R    = 2;
    localparam WADC = 31;

    localparam G       = $clog2(R);
    localparam TGROWTH = N*G;
    localparam TOTALW  = WADC + TGROWTH;

    input clk,reset;
    input Busy,RdWr;

    input [31:0] ReceivedData;
    input [15:0] Address;

    output reg [31:0] ResponseData;
    output reg RespReady;

    reg [31:0] CICControl;
    reg [31:0] CICStatus;

    reg signed [WADC-1:0] CICDataIn;
    reg signed [TOTALW-1:0] CICDataOut;

    reg CICBusy;


    localparam Idle       = 4'b0000,
               WrControl  = 4'b0001,
               RdControl  = 4'b0010,
               RdStatus   = 4'b0011,
               WrDataIn   = 4'b0100,
               RdDataIn   = 4'b0101,
               RdDataOut  = 4'b0110,
               Return0    = 4'b0111,
               Return1    = 4'b1000,
               Return2    = 4'b1001;

    reg [3:0] CS,NS;
    always @(posedge clk or posedge reset)
    begin
        if(reset)
            CS <= Idle;
        else
            CS <= NS;
    end

    always @(*)
    begin
        case(CS)
            Idle:
            begin

                if(Busy && !RdWr && Address == CTRLADDR)
                    NS = RdControl;

                else if(Busy && RdWr && Address == CTRLADDR)
                    NS = WrControl;

                else if(Busy && !RdWr && Address == STATUSADDR)
                    NS = RdStatus;

                else if(Busy && RdWr && Address == DATAINADDR)
                    NS = WrDataIn;

                else if(Busy && !RdWr && Address == DATAINADDR)
                    NS = RdDataIn;

                else if(Busy && !RdWr && Address == DATAOUTADDR)
                    NS = RdDataOut;

                else
                    NS = Idle;

            end
            WrControl:
                NS = Return0;

            RdControl:
                NS = Return0;

            RdStatus:
                NS = Return0;

            WrDataIn:
                NS = Return0;

            RdDataIn:
                NS = Return0;

            RdDataOut:
                NS = Return0;
            Return0:
            begin
                if(CICBusy)
                    NS = Return0;
                else
                    NS = Return1;
            end

            Return1:
                NS = Return2;

            Return2:
                NS = Idle;

            default:
                NS = Idle;

        endcase

    end

    always @(*)
    begin

        case(CS)

            Return2:
                RespReady = 1'b1;

            default:
                RespReady = 1'b0;

        endcase

    end

    always @(posedge clk)
    begin

        if(reset)
        begin
            CICControl <= 32'b0;
            CICDataIn  <= {WADC{1'b0}};
        end
        else
        begin

            if(CS == WrControl)
                CICControl <= ReceivedData;

            else if(CS == WrDataIn)
                CICDataIn <= ReceivedData[WADC-1:0];

        end

    end

    always @(posedge clk)
    begin

        if(CS == RdControl)
            ResponseData <= CICControl;

        else if(CS == RdStatus)
            ResponseData <= CICStatus;

        else if(CS == RdDataIn)
            ResponseData <= CICDataIn;

        else if(CS == RdDataOut)
            ResponseData <= CICDataOut;

    end

    ////////////////////////////////////////////////////////////
    // CONTROL BITS
    ////////////////////////////////////////////////////////////

    /*
        CIC CONTROL REGISTER

        bit 0 -> ENABLE
        bit 1 -> CLEAR
        bit 2 -> START

        CIC STATUS REGISTER

        bit 0 -> DONE
        bit 1 -> BUSY
    */

    reg start_d;

    always @(posedge clk)
        start_d <= CICControl[2];

    wire start_pulse = CICControl[2] & ~start_d;

    wire CICEnable = CICControl[0];
    wire CICClear  = CICControl[1];

    wire signed [TOTALW-1:0] CICOutWire;
    wire SampleFlg;

    CICFilter #(
        .N(N),
        .R(R),
        .WADC(WADC)
    )
    CICFilter_inst
    (
        .clk(clk),
        .reset(reset | CICClear),

        .En(start_pulse & CICEnable),

        .Xn(CICDataIn),

        .Yn(CICOutWire),

        .SampleFlg(SampleFlg)
    );

    always @(posedge clk)
    begin

        if(reset)
        begin
            CICStatus  <= 32'b0;
            CICDataOut <= {TOTALW{1'b0}};

            CICBusy <= 1'b0;
        end
        else
        begin
            if(CICClear)
            begin
                CICStatus  <= 32'b0;
                CICDataOut <= {TOTALW{1'b0}};

                CICBusy <= 1'b0;
            end
            else if(start_pulse && !CICBusy)
            begin

                CICStatus[0] <= 1'b0; // DONE = 0
                CICStatus[1] <= 1'b1; // BUSY = 1

                CICBusy <= 1'b1;

            end
            else if(SampleFlg)
            begin

                CICDataOut <= CICOutWire;

                CICStatus[0] <= 1'b1; // DONE
                CICStatus[1] <= 1'b0; // BUSY

                CICBusy <= 1'b0;

            end
        end
    end

endmodule