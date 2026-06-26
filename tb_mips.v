`timescale 1ns/10ps
// ============================================================
// Self-checking testbench for Tiny MIPS CPU
// Covers: lb, sb, add, sub, and, or, slt, addi, beq, j
//
// IMPORTANT: RAM is loaded directly in this testbench.
// No ram.dat file is required at runtime.
//
// Instruction byte order (big-endian, MSB at lowest address):
//   mem[PC+0] = instr[31:24]   (contains opcode)
//   mem[PC+1] = instr[23:16]
//   mem[PC+2] = instr[15:8]
//   mem[PC+3] = instr[7:0]
//
// Register map (3-bit index used in field positions):
//   $s0=000  $s1=001  $s2=010  $s3=011
//   $s4=100  $s5=101  $s6=110  $s7=111
//   $zero is hardwired 0 (address 0)
//
// Field positions inside the 32-bit instruction word:
//   op    [31:26]
//   rs    [23:21]   (3-bit, tiny MIPS)
//   rt    [18:16]   (3-bit)
//   rd    [13:11]   (3-bit, R-type destination)
//   imm   [7:0]     (I-type / J-type)
//   funct [5:0]     (R-type)
// ============================================================
module tb_mips;

    // -----------------------------------------------------------
    // DUT signals
    // -----------------------------------------------------------
    reg        clk, reset;
    wire       memread, memwrite;
    wire [7:0] adr, writedata, memdata;

    // -----------------------------------------------------------
    // Instantiate CPU
    // -----------------------------------------------------------
    mips cpu (
        .clk      (clk),
        .reset    (reset),
        .memdata  (memdata),
        .memread  (memread),
        .memwrite (memwrite),
        .adr      (adr),
        .writedata(writedata)
    );

    // -----------------------------------------------------------
    // Instantiate RAM  (ram.v reads ram.dat on startup, but we
    // overwrite the array contents in each test task below, so
    // ram.dat does not need to exist for the testbench to work.)
    // -----------------------------------------------------------
    ram memory (
        .memdata  (memdata),
        .memwrite (memwrite),
        .adr      (adr),
        .writedata(writedata),
        .clk      (clk)
    );

    // -----------------------------------------------------------
    // Clock: 20 ns period
    // -----------------------------------------------------------
    initial clk = 0;
    always  #10 clk = ~clk;

    // -----------------------------------------------------------
    // Cycle counter
    // -----------------------------------------------------------
    integer cycle;
    initial cycle = 0;
    always @(posedge clk) cycle = cycle + 1;

    // -----------------------------------------------------------
    // Waveform dump
    // -----------------------------------------------------------
    initial begin
        $dumpfile("tb_mips.vcd");
        $dumpvars(0, tb_mips);
    end

    // -----------------------------------------------------------
    // Error counter + check helper
    // -----------------------------------------------------------
    integer errors;

    task check_mem;
        input [7:0] addr;
        input [7:0] expected;
        input [8*12:1] label;
        begin
            if (memory.mips_ram[addr] === expected)
                $display("  PASS  %-12s  mem[%0d] = %0d (0x%02h)",
                         label, addr, expected, expected);
            else begin
                $display("  FAIL  %-12s  mem[%0d] = %0d (0x%02h), expected %0d (0x%02h)",
                         label, addr,
                         memory.mips_ram[addr], memory.mips_ram[addr],
                         expected, expected);
                errors = errors + 1;
            end
        end
    endtask

    // -----------------------------------------------------------
    // Utility: clear all 256 RAM bytes to 0
    // -----------------------------------------------------------
    integer _i;
    task clear_ram;
        begin
            for (_i = 0; _i < 256; _i = _i + 1)
                memory.mips_ram[_i] = 8'h00;
        end
    endtask

    // -----------------------------------------------------------
    // Utility: apply reset for 3 cycles then release
    // -----------------------------------------------------------
    task do_reset;
        begin
            reset = 1;
            repeat(3) @(posedge clk); #1;
            reset = 0;
        end
    endtask

    // ===========================================================
    // MAIN STIMULUS
    // ===========================================================
    initial begin
        errors = 0;
        reset  = 1;
        clk    = 0;

        // -------------------------------------------------------
        // TEST GROUP 1 – PROVIDED PROGRAM
        //
        // Assembly:
        //   0:  lb  $s2, 20($0)   -> $s2 = mem[20] = 1
        //   8:  lb  $s3, 21($0)   -> $s3 = mem[21] = 2
        //  16:  add $s1, $s2, $s3 -> $s1 = 3
        //  24:  sb  $s1, 255($0)  -> mem[255] = 3
        //  32:  j   0             -> loop
        //  60:  data = 0x01       (mem[20] in the original = byte 20 here shifted)
        //
        // NOTE: The original ram.dat uses addresses 0-3, 4-7, etc. per
        //       instruction (4 bytes each, fetched one byte per cycle).
        //       Data bytes sit at addresses 20 and 21.
        // -------------------------------------------------------
        $display("\n====================================================");
        $display(" TEST GROUP 1: lb / add / sb / j  (provided program)");
        $display("====================================================");

        clear_ram;

        // 0-3:  lb $s2, 20($0)
        //   [31:24]=10000000 op=100000, rs=000
        //   [23:16]=00000010 rt=010=$s2
        //   [15:8] =00000000
        //   [7:0]  =00010100 imm=20
        memory.mips_ram[0]  = 8'b10000000;
        memory.mips_ram[1]  = 8'b00000010;
        memory.mips_ram[2]  = 8'b00000000;
        memory.mips_ram[3]  = 8'b00010100;

        // 4-7:  lb $s3, 21($0)
        //   rt=011=$s3, imm=21
        memory.mips_ram[4]  = 8'b10000000;
        memory.mips_ram[5]  = 8'b00000011;
        memory.mips_ram[6]  = 8'b00000000;
        memory.mips_ram[7]  = 8'b00010101;

        // 8-11: add $s1, $s2, $s3
        //   op=000000, rs=010=$s2@[23:21], rt=011=$s3@[18:16],
        //   rd=001=$s1@[13:11], funct=100000
        //   [31:24]=00000000
        //   [23:16]=01000011  (rs=010, rt=011)
        //   [15:8] =00001000  (rd=001 at bits[13:11])
        //   [7:0]  =00100000  funct=100000
        memory.mips_ram[8]  = 8'b00000000;
        memory.mips_ram[9]  = 8'b01000011;
        memory.mips_ram[10] = 8'b00001000;
        memory.mips_ram[11] = 8'b00100000;

        // 12-15: sb $s1, 255($0)
        //   op=110000, rs=000, rt=001=$s1, imm=255
        //   [31:24]=11000000, [23:16]=00000001, [15:8]=00000000, [7:0]=11111111
        memory.mips_ram[12] = 8'b10100000;  // op=101000 (sb)
        memory.mips_ram[13] = 8'b00000001;
        memory.mips_ram[14] = 8'b00000000;
        memory.mips_ram[15] = 8'b11111111;

        // 16-19: j 0
        //   op=000010, target=0
        //   [31:24]=00001000, [23:16]=00000000, [15:8]=00000000, [7:0]=00000000
        memory.mips_ram[16] = 8'b00001000;
        memory.mips_ram[17] = 8'b00000000;
        memory.mips_ram[18] = 8'b00000000;
        memory.mips_ram[19] = 8'b00000000;

        // Data bytes (addresses 20 and 21)
        memory.mips_ram[20] = 8'd1;
        memory.mips_ram[21] = 8'd2;

        do_reset;
        $display("Reset released at cycle %0d. Running...", cycle);

        // Each instruction: fetch(4) + decode(1) + execute stages
        // lb=8 cycles, add=7, sb=7, j=6 → first pass ~32 cycles
        // Run 120 cycles for safety
        repeat(120) @(posedge clk);

        $display("Checking after %0d cycles:", cycle);
        check_mem(8'd255, 8'd3, "sb result");
        check_mem(8'd20,  8'd1, "data[20]");
        check_mem(8'd21,  8'd2, "data[21]");

        // -------------------------------------------------------
        // TEST GROUP 2 – EXTENDED PROGRAM
        //
        // Assembly (each instruction = 4 bytes, PC steps by 4):
        //   0:  lb   $s1, 90($0)      -> $s1 = 10
        //   4:  lb   $s2, 91($0)      -> $s2 =  7
        //   8:  add  $s3, $s1, $s2    -> $s3 = 17  -> sb mem[200]
        //  12:  sb   $s3, 200($0)
        //  16:  sub  $s4, $s1, $s2    -> $s4 =  3  -> sb mem[201]
        //  20:  sb   $s4, 201($0)
        //  24:  and  $s5, $s1, $s2    -> $s5 =  2  -> sb mem[202]
        //  28:  sb   $s5, 202($0)
        //  32:  or   $s6, $s1, $s2    -> $s6 = 15  -> sb mem[203]
        //  36:  sb   $s6, 203($0)
        //  40:  slt  $s7, $s2, $s1    -> $s7 =  1  -> sb mem[204]
        //  44:  sb   $s7, 204($0)
        //  48:  addi $s1, $s1, 5      -> $s1 = 15  -> sb mem[205]
        //  52:  sb   $s1, 205($0)
        //  56:  beq  $s2, $s2, +2     -> taken, skip instr at 64
        //  60:  sb   $s1, 210($0)     -> SKIPPED
        //  64:  beq  $s1, $s2, +2     -> NOT taken ($s1≠$s2)
        //  68:  sb   $s1, 211($0)     -> executed, mem[211]=15
        //  72:  j    76               -> jump to 76
        //  76:  sb   $s1, 212($0)     -> mem[212]=15
        //  80:  j    0                -> infinite loop
        //  Data (at safe addresses not overwritten by instructions):
        //  90: 0x0A=10
        //  91: 0x07=7
        // -------------------------------------------------------
        $display("\n====================================================");
        $display(" TEST GROUP 2: sub/and/or/slt/addi/beq/j (extended)");
        $display("====================================================");

        clear_ram;

        // ---- Data bytes at addresses 90,91 (safe from instruction overwrites) ----
        memory.mips_ram[90] = 8'd10;
        memory.mips_ram[91] = 8'd7;

        // 0-3: lb $s1, 90($0)   op=100000 rs=000 rt=001=$s1 imm=90
        memory.mips_ram[0]  = 8'b10000000; // [31:24] op=100000,rs=000
        memory.mips_ram[1]  = 8'b00000001; // [23:16] rt=001=$s1
        memory.mips_ram[2]  = 8'b00000000;
        memory.mips_ram[3]  = 8'd90;       // imm=90

        // 4-7: lb $s2, 91($0)   rt=010=$s2 imm=91
        memory.mips_ram[4]  = 8'b10000000;
        memory.mips_ram[5]  = 8'b00000010; // rt=010=$s2
        memory.mips_ram[6]  = 8'b00000000;
        memory.mips_ram[7]  = 8'd91;

        // 8-11: add $s3, $s1, $s2
        //  rs=$s1=001@[23:21], rt=$s2=010@[18:16], rd=$s3=011@[13:11]
        //  [23:16]: 001_00_010 = 00100010 = 0x22
        //  [15:8]:  00_011_000 = 00011000 = 0x18   (rd=011 at bits[13:11])
        //  [7:0]:   funct=100000 → 00100000 = 0x20
        memory.mips_ram[8]  = 8'h00;
        memory.mips_ram[9]  = 8'h22;
        memory.mips_ram[10] = 8'h18;
        memory.mips_ram[11] = 8'h20;

        // 12-15: sb $s3, 200($0)  op=101000 rs=000 rt=011=$s3 imm=200
        memory.mips_ram[12] = 8'b10100000;
        memory.mips_ram[13] = 8'b00000011;
        memory.mips_ram[14] = 8'b00000000;
        memory.mips_ram[15] = 8'd200;

        // 16-19: sub $s4, $s1, $s2
        //  rs=$s1=001, rt=$s2=010, rd=$s4=100, funct=100010
        //  [23:16]=0x22, [15:8]: rd=100@[13:11] → 00_100_000=0x20
        //  [7:0]: funct=100010 → 0x22
        memory.mips_ram[16] = 8'h00;
        memory.mips_ram[17] = 8'h22;
        memory.mips_ram[18] = 8'h20;
        memory.mips_ram[19] = 8'h22;

        // 20-23: sb $s4, 201($0)  rt=100=$s4
        memory.mips_ram[20] = 8'b10100000;
        memory.mips_ram[21] = 8'b00000100;
        memory.mips_ram[22] = 8'b00000000;
        memory.mips_ram[23] = 8'd201;

        // 24-27: and $s5, $s1, $s2
        //  rs=$s1=001, rt=$s2=010, rd=$s5=101, funct=100100
        //  [15:8]: rd=101@[13:11] → 00_101_000=0x28
        //  [7:0]: funct=100100 → 0x24
        memory.mips_ram[24] = 8'h00;
        memory.mips_ram[25] = 8'h22;
        memory.mips_ram[26] = 8'h28;
        memory.mips_ram[27] = 8'h24;

        // 28-31: sb $s5, 202($0)  rt=101=$s5
        memory.mips_ram[28] = 8'b10100000;
        memory.mips_ram[29] = 8'b00000101;
        memory.mips_ram[30] = 8'b00000000;
        memory.mips_ram[31] = 8'd202;

        // 32-35: or $s6, $s1, $s2
        //  rs=$s1=001, rt=$s2=010, rd=$s6=110, funct=100101
        //  [15:8]: rd=110@[13:11] → 00_110_000=0x30
        //  [7:0]: funct=100101 → 0x25
        memory.mips_ram[32] = 8'h00;
        memory.mips_ram[33] = 8'h22;
        memory.mips_ram[34] = 8'h30;
        memory.mips_ram[35] = 8'h25;

        // 36-39: sb $s6, 203($0)  rt=110=$s6
        memory.mips_ram[36] = 8'b10100000;
        memory.mips_ram[37] = 8'b00000110;
        memory.mips_ram[38] = 8'b00000000;
        memory.mips_ram[39] = 8'd203;

        // 40-43: slt $s7, $s2, $s1   ($s2=7 < $s1=10 → 1)
        //  rs=$s2=010@[23:21], rt=$s1=001@[18:16], rd=$s7=111@[13:11], funct=101010
        //  [23:16]: 010_00_001 = 01000001 = 0x41
        //  [15:8]:  00_111_000 = 00111000 = 0x38
        //  [7:0]:   funct=101010 → 0x2A
        memory.mips_ram[40] = 8'h00;
        memory.mips_ram[41] = 8'h41;
        memory.mips_ram[42] = 8'h38;
        memory.mips_ram[43] = 8'h2A;

        // 44-47: sb $s7, 204($0)  rt=111=$s7
        memory.mips_ram[44] = 8'b10100000;
        memory.mips_ram[45] = 8'b00000111;
        memory.mips_ram[46] = 8'b00000000;
        memory.mips_ram[47] = 8'd204;

        // 48-51: addi $s1, $s1, 5    $s1 = 10+5 = 15
        //  op=001000, rs=$s1=001@[23:21], rt=$s1=001@[18:16], imm=5
        //  [31:24]: op=001000,bits[25:24]=rs[bits]=00 → 00100000=0x20
        //  [23:16]: rs=001 at [23:21], rt=001 at [18:16]
        //           0,0,1,0,0,0,0,1 = 0x21
        memory.mips_ram[48] = 8'h20;
        memory.mips_ram[49] = 8'h21;
        memory.mips_ram[50] = 8'h00;
        memory.mips_ram[51] = 8'd5;

        // 52-55: sb $s1, 205($0)  rt=001=$s1
        memory.mips_ram[52] = 8'b10100000;
        memory.mips_ram[53] = 8'b00000001;
        memory.mips_ram[54] = 8'b00000000;
        memory.mips_ram[55] = 8'd205;

        // 56-59: beq $s2, $s2, +2   (taken; skip instruction at 64)
        //  op=000100, rs=$s2=010@[23:21], rt=$s2=010@[18:16], imm=2
        //  branch target = (PC after fetch) + imm*4
        //  After 4-byte fetch PC=60; target = 60 + 2*4 = 68 → skips instr at 60-63
        //  [31:24]: op=000100,bits[25:24]=00 → 00010000=0x10
        //  [23:16]: rs=010 at [23:21], rt=010 at [18:16]
        //           0,1,0,0,0,0,1,0 = 0x42
        memory.mips_ram[56] = 8'h10;
        memory.mips_ram[57] = 8'h42;
        memory.mips_ram[58] = 8'h00;
        memory.mips_ram[59] = 8'd2;

        // 60-63: sb $s1, 210($0)   ← SKIPPED by beq above
        memory.mips_ram[60] = 8'b10100000;
        memory.mips_ram[61] = 8'b00000001;
        memory.mips_ram[62] = 8'b00000000;
        memory.mips_ram[63] = 8'd210;
        // NOTE: this overwrites the data bytes we set earlier — that's OK because
        // by the time this runs the lb instructions have already loaded $s1/$s2.

        // 64-67: beq $s1, $s2, +2   ($s1=15 ≠ $s2=7, NOT taken → falls through to 68)
        //  rs=$s1=001@[23:21], rt=$s2=010@[18:16]
        //  [23:16]: 0,0,1,0,0,0,1,0 = 0x22
        memory.mips_ram[64] = 8'h10;
        memory.mips_ram[65] = 8'h22;
        memory.mips_ram[66] = 8'h00;
        memory.mips_ram[67] = 8'd2;

        // 68-71: sb $s1, 211($0)   ← executed because beq above NOT taken
        memory.mips_ram[68] = 8'b10100000;
        memory.mips_ram[69] = 8'b00000001;
        memory.mips_ram[70] = 8'b00000000;
        memory.mips_ram[71] = 8'd211;

        // 72-75: j 76   (jump to byte address 76)
        //  constx4 = {instr[5:0], 2'b00}; target=76 → instr[5:0]=76>>2=19
        //  [31:24]=00001000=0x08, imm[7:0]=19
        memory.mips_ram[72] = 8'h08;
        memory.mips_ram[73] = 8'h00;
        memory.mips_ram[74] = 8'h00;
        memory.mips_ram[75] = 8'd19;

        // 76-79: sb $s1, 212($0)   ← j lands here
        memory.mips_ram[76] = 8'b10100000;
        memory.mips_ram[77] = 8'b00000001;
        memory.mips_ram[78] = 8'b00000000;
        memory.mips_ram[79] = 8'd212;

        // 80-83: j 0   (infinite loop)
        memory.mips_ram[80] = 8'h08;
        memory.mips_ram[81] = 8'h00;
        memory.mips_ram[82] = 8'h00;
        memory.mips_ram[83] = 8'h00;

        do_reset;
        $display("Reset released at cycle %0d. Running...", cycle);

        // ~20 instructions × ~7 cycles each = ~140 cycles; 350 for margin
        repeat(350) @(posedge clk);

        $display("Checking after %0d cycles:", cycle);

        // Arithmetic / Logic
        check_mem(8'd200, 8'd17, "add:$s3=17");   // 10+7
        check_mem(8'd201, 8'd3,  "sub:$s4=3 ");   // 10-7
        check_mem(8'd202, 8'd2,  "and:$s5=2 ");   // 10&7=0b1010&0b0111=0b0010
        check_mem(8'd203, 8'd15, "or:$s6=15 ");   // 10|7=0b1010|0b0111=0b1111
        check_mem(8'd204, 8'd1,  "slt:$s7=1 ");   // 7<10 → 1
        check_mem(8'd205, 8'd15, "addi:$s1=15");  // 10+5

        // Branch (taken) — sb at address 60 should be skipped
        check_mem(8'd210, 8'd0,  "beq-taken ");   // must stay 0

        // Branch (not taken) — sb at address 68 should execute
        check_mem(8'd211, 8'd15, "beq-ntaken");   // $s1=15

        // Jump — sb at address 76 (j target) should execute
        check_mem(8'd212, 8'd15, "j target  ");   // $s1=15

        // -------------------------------------------------------
        // Summary
        // -------------------------------------------------------
        $display("\n====================================================");
        if (errors == 0)
            $display(" ALL CHECKS PASSED");
        else
            $display(" %0d CHECK(S) FAILED", errors);
        $display("====================================================\n");

        $finish;
    end

    // -----------------------------------------------------------
    // Timeout watchdog
    // -----------------------------------------------------------
    initial begin
        #500000;
        $display("TIMEOUT at %0t ns", $time);
        $finish;
    end

endmodule

