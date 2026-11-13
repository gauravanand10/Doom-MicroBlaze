`timescale 1ns/1ps
module adv7511_i2c_model (
    input wire scl,
    inout wire sda,
    output reg [7:0] mux_value,
    output integer register_write_count,
    output reg protocol_error,
    output reg [7:0] written_regs [0:63],
    output reg [7:0] written_values [0:63]
);
    localparam ST_WAIT=2'd0, ST_RX=2'd1, ST_ACK=2'd2;
    reg slave_drive_low=0;
    reg [1:0] state=ST_WAIT;
    reg expect_address=1;
    reg [6:0] selected_address=0;
    reg [7:0] shift_byte=0;
    reg [7:0] register_latch=0;
    reg have_register=0;
    reg ack_allowed=0;
    reg ack_phase=0;
    integer bit_count=0;
    assign sda = slave_drive_low ? 1'b0 : 1'bz;

    initial begin
        mux_value=0;
        register_write_count=0;
        protocol_error=0;
    end

    always @(negedge sda) begin
        if (scl === 1'b1) begin
            state <= ST_RX;
            expect_address <= 1;
            have_register <= 0;
            bit_count <= 0;
            ack_phase <= 0;
            slave_drive_low <= 0;
        end
    end

    always @(posedge sda) begin
        if (scl === 1'b1) begin
            state <= ST_WAIT;
            expect_address <= 1;
            have_register <= 0;
            bit_count <= 0;
            ack_phase <= 0;
            slave_drive_low <= 0;
        end
    end

    always @(posedge scl) begin
        if (state == ST_RX) begin
            shift_byte <= {shift_byte[6:0],sda};
            if (bit_count == 7) begin
                bit_count <= 0;
                state <= ST_ACK;
                ack_phase <= 0;
                if (expect_address) begin
                    selected_address <= {shift_byte[6:0],sda} >> 1;
                    expect_address <= 0;
                    if (({shift_byte[6:0],sda} >> 1) == 7'h74)
                        ack_allowed <= 1;
                    else if (({shift_byte[6:0],sda} >> 1) == 7'h39 && mux_value == 8'h20)
                        ack_allowed <= 1;
                    else begin ack_allowed <= 0; protocol_error <= 1; end
                end else if (selected_address == 7'h74) begin
                    mux_value <= {shift_byte[6:0],sda};
                    ack_allowed <= 1;
                end else if (selected_address == 7'h39) begin
                    ack_allowed <= 1;
                    if (!have_register) begin
                        register_latch <= {shift_byte[6:0],sda};
                        have_register <= 1;
                    end else begin
                        if (register_write_count < 64) begin
                            written_regs[register_write_count] <= register_latch;
                            written_values[register_write_count] <= {shift_byte[6:0],sda};
                        end else protocol_error <= 1;
                        register_write_count <= register_write_count + 1;
                        have_register <= 0;
                    end
                end else begin
                    ack_allowed <= 0;
                    protocol_error <= 1;
                end
            end else bit_count <= bit_count + 1;
        end
    end

    always @(negedge scl) begin
        if (state == ST_ACK) begin
            if (!ack_phase) begin
                slave_drive_low <= ack_allowed;
                ack_phase <= 1;
            end else begin
                slave_drive_low <= 0;
                ack_phase <= 0;
                state <= ST_RX;
            end
        end
    end
endmodule

module tb_adv7511_i2c;
    reg scl=1;
    reg master_drive_low=0;
    tri1 sda;
    wire [7:0] mux_value;
    wire protocol_error;
    integer register_write_count;
    wire [7:0] written_regs [0:63];
    wire [7:0] written_values [0:63];
    integer fd, scan_count, count, address_byte, byte0, byte1;
    integer tx_count=0, adv_count=0, i;
    reg [7:0] expected_regs [0:63];
    reg [7:0] expected_values [0:63];

    assign sda = master_drive_low ? 1'b0 : 1'bz;
    adv7511_i2c_model slave(.scl(scl),.sda(sda),.mux_value(mux_value),
        .register_write_count(register_write_count),.protocol_error(protocol_error),
        .written_regs(written_regs),.written_values(written_values));

    task start_condition;
        begin master_drive_low=0; scl=1; #5; master_drive_low=1; #5; scl=0; #5; end
    endtask
    task stop_condition;
        begin master_drive_low=1; scl=0; #5; scl=1; #5; master_drive_low=0; #5; end
    endtask
    task send_byte(input [7:0] value);
        integer b;
        begin
            for (b=7;b>=0;b=b-1) begin
                master_drive_low = !value[b];
                #5; scl=1; #5; scl=0; #5;
            end
            master_drive_low=0; #5; scl=1; #2;
            if (sda !== 1'b0) $fatal(1,"I2C byte %02h was not ACKed",value);
            #3; scl=0; #5;
        end
    endtask
    task transaction(input integer byte_count,input [7:0] address,
                     input [7:0] first_byte,input [7:0] second_byte);
        begin
            start_condition();
            send_byte(address);
            send_byte(first_byte);
            if (byte_count == 2) send_byte(second_byte);
            stop_condition();
            tx_count=tx_count+1;
        end
    endtask

    initial begin
        fd=$fopen("adv7511_packets.hex","r");
        if (fd==0) $fatal(1,"Could not open generated adv7511_packets.hex");
        while (!$feof(fd)) begin
            scan_count=$fscanf(fd,"%h %h %h %h\n",count,address_byte,byte0,byte1);
            if (scan_count==4) begin
                if (tx_count>0) begin
                    expected_regs[adv_count]=byte0[7:0];
                    expected_values[adv_count]=byte1[7:0];
                    adv_count=adv_count+1;
                end
                transaction(count,address_byte[7:0],byte0[7:0],byte1[7:0]);
            end
        end
        $fclose(fd);
        #10;
        if (tx_count != adv_count+1) $fatal(1,"packet count mismatch tx=%0d adv=%0d",tx_count,adv_count);
        if (mux_value !== 8'h20) $fatal(1,"PCA9548 channel select got %02h",mux_value);
        if (register_write_count != adv_count) $fatal(1,"ADV7511 register count got %0d expected %0d",register_write_count,adv_count);
        if (protocol_error) $fatal(1,"I2C slave observed an invalid address or write sequence");
        for (i=0;i<adv_count;i=i+1)
            if (written_regs[i] !== expected_regs[i] || written_values[i] !== expected_values[i])
                $fatal(1,"ADV7511 write[%0d] got %02h=%02h expected %02h=%02h",i,
                    written_regs[i],written_values[i],expected_regs[i],expected_values[i]);
        if (adv_count<3 || expected_regs[0]!==8'h98 || expected_values[0]!==8'h03 ||
            expected_regs[adv_count-1]!==8'haf || expected_values[adv_count-1]!==8'h02)
            $fatal(1,"ADV7511 table endpoints are unexpected");
        $display("PASS tb_adv7511_i2c PCA9548 channel select and %0d ADV7511 writes ACKed and ordered",adv_count);
        $finish;
    end
endmodule
