// Sound effects, jingles and the secret disco remix loop
module sound_seq #(
    parameter [ 3:0] VOL              = 4'd6,
    parameter [ 6:0] GAP_TICKS        = 7'd1,
    parameter [17:0] CLKS_PER_TICK    = 18'd240000,
    parameter [10:0] IDLE_WAIT_TICKS  = 11'd1000,
    parameter [10:0] INTER_WAIT_TICKS = 11'd1000,
    parameter [10:0] LOOP_WAIT_TICKS  = 11'd1000
) (
    input  logic        clk,
    input  logic [ 7:0] btn,
    input  logic        btn_any,
    input  logic        ev_death,
    input  logic        ev_eat_ghost,
    input  logic        ev_win,
    input  logic        power_pellet,
    input  logic        start_screen,
    input  logic        disco_music,
    output logic [19:0] freq_word,
    output logic [ 3:0] volume,
    output logic        game_go,
    output logic        busy
);
  localparam [0:0] MORE = 1'b0, LAST = 1'b1;
  localparam [0:0] DN = 1'b0, UP = 1'b1;
  localparam [0:0] SLOW = 1'b0, FAST = 1'b1;

  // Song start addresses, two ROM words per note
  localparam [8:0] PC_UP        = 9'd0,
                   PC_DOWN      = 9'd2,
                   PC_LEFT      = 9'd4,
                   PC_RIGHT     = 9'd6,
                   PC_A         = 9'd8,
                   PC_B         = 9'd16,
                   PC_DEATH     = 9'd26,
                   PC_INTRO     = 9'd52,
                   PC_INTER     = 9'd158,
                   PC_POWER     = 9'd282,
                   PC_EAT_GHOST = 9'd286,
                   PC_WIN       = 9'd294,
                   PC_DISCO     = 9'd312;

  // Note ROM: frequency word, then {slide speed, slide up, slide step, length, last}
  logic [15:0] rom_lead[0:511];

  integer i;
  initial begin
    for (i = 0; i < 512; i = i + 1) rom_lead[i] = 16'd0;

    // Direction beeps
    rom_lead[0]   = 16'd4384;
    rom_lead[1]   = {1'b0, SLOW, DN, 6'd0, 6'd18, LAST};
    rom_lead[2]   = 16'd2192;
    rom_lead[3]   = {1'b0, SLOW, DN, 6'd0, 6'd18, LAST};
    rom_lead[4]   = 16'd2926;
    rom_lead[5]   = {1'b0, SLOW, DN, 6'd0, 6'd18, LAST};
    rom_lead[6]   = 16'd3687;
    rom_lead[7]   = {1'b0, SLOW, DN, 6'd0, 6'd18, LAST};

    // A button waka
    rom_lead[8]   = 16'd2461;
    rom_lead[9]   = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[10]  = 16'd3687;
    rom_lead[11]  = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[12]  = 16'd2461;
    rom_lead[13]  = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[14]  = 16'd3687;
    rom_lead[15]  = {1'b0, SLOW, DN, 6'd0, 6'd11, LAST};

    // B button rising sweep
    rom_lead[16]  = 16'd2926;
    rom_lead[17]  = {1'b0, SLOW, DN, 6'd0, 6'd9, MORE};
    rom_lead[18]  = 16'd3285;
    rom_lead[19]  = {1'b0, SLOW, DN, 6'd0, 6'd9, MORE};
    rom_lead[20]  = 16'd3687;
    rom_lead[21]  = {1'b0, SLOW, DN, 6'd0, 6'd9, MORE};
    rom_lead[22]  = 16'd4384;
    rom_lead[23]  = {1'b0, SLOW, DN, 6'd0, 6'd9, MORE};
    rom_lead[24]  = 16'd5852;
    rom_lead[25]  = {1'b0, SLOW, DN, 6'd0, 6'd9, LAST};

    // Death
    rom_lead[26]  = 16'd5033;
    rom_lead[27]  = {1'b0, SLOW, DN, 6'd45, 6'd40, MORE};
    rom_lead[28]  = 16'd0;
    rom_lead[29]  = {1'b0, SLOW, DN, 6'd0, 6'd2, MORE};
    rom_lead[30]  = 16'd4474;
    rom_lead[31]  = {1'b0, SLOW, DN, 6'd40, 6'd40, MORE};
    rom_lead[32]  = 16'd0;
    rom_lead[33]  = {1'b0, SLOW, DN, 6'd0, 6'd2, MORE};
    rom_lead[34]  = 16'd3915;
    rom_lead[35]  = {1'b0, SLOW, DN, 6'd35, 6'd40, MORE};
    rom_lead[36]  = 16'd0;
    rom_lead[37]  = {1'b0, SLOW, DN, 6'd0, 6'd2, MORE};
    rom_lead[38]  = 16'd3355;
    rom_lead[39]  = {1'b0, SLOW, DN, 6'd30, 6'd40, MORE};
    rom_lead[40]  = 16'd0;
    rom_lead[41]  = {1'b0, SLOW, DN, 6'd0, 6'd2, MORE};
    rom_lead[42]  = 16'd2796;
    rom_lead[43]  = {1'b0, SLOW, DN, 6'd25, 6'd40, MORE};
    rom_lead[44]  = 16'd0;
    rom_lead[45]  = {1'b0, SLOW, DN, 6'd0, 6'd2, MORE};
    rom_lead[46]  = 16'd8389;
    rom_lead[47]  = {1'b0, SLOW, DN, 6'd0, 6'd8, MORE};
    rom_lead[48]  = 16'd0;
    rom_lead[49]  = {1'b0, SLOW, DN, 6'd0, 6'd12, MORE};
    rom_lead[50]  = 16'd8389;
    rom_lead[51]  = {1'b0, SLOW, DN, 6'd0, 6'd8, LAST};

    // Intro
    rom_lead[52]  = 16'd2762;
    rom_lead[53]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[54]  = 16'd0;
    rom_lead[55]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[56]  = 16'd5524;
    rom_lead[57]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[58]  = 16'd0;
    rom_lead[59]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[60]  = 16'd4143;
    rom_lead[61]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[62]  = 16'd0;
    rom_lead[63]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[64]  = 16'd3483;
    rom_lead[65]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[66]  = 16'd0;
    rom_lead[67]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[68]  = 16'd5524;
    rom_lead[69]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[70]  = 16'd4143;
    rom_lead[71]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[72]  = 16'd0;
    rom_lead[73]  = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[74]  = 16'd3483;
    rom_lead[75]  = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[76]  = 16'd0;
    rom_lead[77]  = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[78]  = 16'd2912;
    rom_lead[79]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[80]  = 16'd0;
    rom_lead[81]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[82]  = 16'd5854;
    rom_lead[83]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[84]  = 16'd0;
    rom_lead[85]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[86]  = 16'd4383;
    rom_lead[87]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[88]  = 16'd0;
    rom_lead[89]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[90]  = 16'd3693;
    rom_lead[91]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[92]  = 16'd0;
    rom_lead[93]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[94]  = 16'd5854;
    rom_lead[95]  = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[96]  = 16'd4383;
    rom_lead[97]  = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[98]  = 16'd0;
    rom_lead[99]  = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[100] = 16'd3693;
    rom_lead[101] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[102] = 16'd0;
    rom_lead[103] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[104] = 16'd2762;
    rom_lead[105] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[106] = 16'd0;
    rom_lead[107] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[108] = 16'd5524;
    rom_lead[109] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[110] = 16'd0;
    rom_lead[111] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[112] = 16'd4143;
    rom_lead[113] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[114] = 16'd0;
    rom_lead[115] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[116] = 16'd3483;
    rom_lead[117] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[118] = 16'd0;
    rom_lead[119] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[120] = 16'd5524;
    rom_lead[121] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[122] = 16'd4143;
    rom_lead[123] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[124] = 16'd0;
    rom_lead[125] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[126] = 16'd3483;
    rom_lead[127] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[128] = 16'd0;
    rom_lead[129] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[130] = 16'd3272;
    rom_lead[131] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[132] = 16'd3483;
    rom_lead[133] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[134] = 16'd3693;
    rom_lead[135] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[136] = 16'd0;
    rom_lead[137] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[138] = 16'd3693;
    rom_lead[139] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[140] = 16'd3903;
    rom_lead[141] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[142] = 16'd4143;
    rom_lead[143] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[144] = 16'd0;
    rom_lead[145] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[146] = 16'd4143;
    rom_lead[147] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[148] = 16'd4383;
    rom_lead[149] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[150] = 16'd4623;
    rom_lead[151] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[152] = 16'd0;
    rom_lead[153] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[154] = 16'd5524;
    rom_lead[155] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[156] = 16'd0;
    rom_lead[157] = {1'b0, SLOW, DN, 6'd0, 6'd26, LAST};

    // Intermission
    rom_lead[158] = 16'd1741;
    rom_lead[159] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[160] = 16'd1846;
    rom_lead[161] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[162] = 16'd1741;
    rom_lead[163] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[164] = 16'd1846;
    rom_lead[165] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[166] = 16'd1741;
    rom_lead[167] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[168] = 16'd1846;
    rom_lead[169] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[170] = 16'd1456;
    rom_lead[171] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[172] = 16'd1546;
    rom_lead[173] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[174] = 16'd1381;
    rom_lead[175] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[176] = 16'd1846;
    rom_lead[177] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[178] = 16'd0;
    rom_lead[179] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[180] = 16'd1846;
    rom_lead[181] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[182] = 16'd2192;
    rom_lead[183] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[184] = 16'd2312;
    rom_lead[185] = {1'b0, SLOW, DN, 6'd0, 6'd53, MORE};
    rom_lead[186] = 16'd0;
    rom_lead[187] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[188] = 16'd1741;
    rom_lead[189] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[190] = 16'd1846;
    rom_lead[191] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[192] = 16'd1741;
    rom_lead[193] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[194] = 16'd1846;
    rom_lead[195] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[196] = 16'd1741;
    rom_lead[197] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[198] = 16'd1846;
    rom_lead[199] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[200] = 16'd1456;
    rom_lead[201] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[202] = 16'd1546;
    rom_lead[203] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[204] = 16'd1381;
    rom_lead[205] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[206] = 16'd1846;
    rom_lead[207] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[208] = 16'd0;
    rom_lead[209] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[210] = 16'd1846;
    rom_lead[211] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[212] = 16'd1456;
    rom_lead[213] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[214] = 16'd1546;
    rom_lead[215] = {1'b0, SLOW, DN, 6'd0, 6'd54, MORE};
    rom_lead[216] = 16'd0;
    rom_lead[217] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[218] = 16'd1741;
    rom_lead[219] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[220] = 16'd1846;
    rom_lead[221] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[222] = 16'd1741;
    rom_lead[223] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[224] = 16'd1846;
    rom_lead[225] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[226] = 16'd1741;
    rom_lead[227] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[228] = 16'd1846;
    rom_lead[229] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[230] = 16'd1456;
    rom_lead[231] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[232] = 16'd1546;
    rom_lead[233] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[234] = 16'd1381;
    rom_lead[235] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[236] = 16'd1846;
    rom_lead[237] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[238] = 16'd0;
    rom_lead[239] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[240] = 16'd1846;
    rom_lead[241] = {1'b0, SLOW, DN, 6'd0, 6'd26, MORE};
    rom_lead[242] = 16'd2071;
    rom_lead[243] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[244] = 16'd2192;
    rom_lead[245] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[246] = 16'd2312;
    rom_lead[247] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[248] = 16'd2447;
    rom_lead[249] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[250] = 16'd0;
    rom_lead[251] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[252] = 16'd2447;
    rom_lead[253] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[254] = 16'd2597;
    rom_lead[255] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[256] = 16'd0;
    rom_lead[257] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[258] = 16'd2312;
    rom_lead[259] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[260] = 16'd2447;
    rom_lead[261] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[262] = 16'd2071;
    rom_lead[263] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[264] = 16'd2192;
    rom_lead[265] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[266] = 16'd1846;
    rom_lead[267] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[268] = 16'd0;
    rom_lead[269] = {1'b0, SLOW, DN, 6'd0, 6'd6, MORE};
    rom_lead[270] = 16'd2071;
    rom_lead[271] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[272] = 16'd2192;
    rom_lead[273] = {1'b0, SLOW, DN, 6'd0, 6'd27, MORE};
    rom_lead[274] = 16'd0;
    rom_lead[275] = {1'b0, SLOW, DN, 6'd0, 6'd13, MORE};
    rom_lead[276] = 16'd1741;
    rom_lead[277] = {1'b0, SLOW, DN, 6'd0, 6'd7, MORE};
    rom_lead[278] = 16'd1846;
    rom_lead[279] = {1'b0, SLOW, DN, 6'd0, 6'd53, MORE};
    rom_lead[280] = 16'd0;
    rom_lead[281] = {1'b0, SLOW, DN, 6'd0, 6'd27, LAST};

    // Power pellet siren
    rom_lead[282] = 16'd1700;
    rom_lead[283] = {1'b0, FAST, UP, 6'd35, 6'd19, MORE};
    rom_lead[284] = 16'd4360;
    rom_lead[285] = {1'b0, FAST, DN, 6'd35, 6'd19, LAST};

    // Eat ghost
    rom_lead[286] = 16'd1300;
    rom_lead[287] = {1'b0, FAST, UP, 6'd20, 6'd26, MORE};
    rom_lead[288] = 16'd2400;
    rom_lead[289] = {1'b0, FAST, UP, 6'd25, 6'd28, MORE};
    rom_lead[290] = 16'd3800;
    rom_lead[291] = {1'b0, FAST, UP, 6'd30, 6'd32, MORE};
    rom_lead[292] = 16'd7640;
    rom_lead[293] = {1'b0, SLOW, DN, 6'd0, 6'd6, LAST};

    // Stage clear
    rom_lead[294] = 16'd2762;
    rom_lead[295] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[296] = 16'd3483;
    rom_lead[297] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[298] = 16'd4143;
    rom_lead[299] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[300] = 16'd5524;
    rom_lead[301] = {1'b0, SLOW, DN, 6'd0, 6'd28, MORE};
    rom_lead[302] = 16'd0;
    rom_lead[303] = {1'b0, SLOW, DN, 6'd0, 6'd8, MORE};
    rom_lead[304] = 16'd4143;
    rom_lead[305] = {1'b0, SLOW, DN, 6'd0, 6'd12, MORE};
    rom_lead[306] = 16'd4623;
    rom_lead[307] = {1'b0, SLOW, DN, 6'd0, 6'd12, MORE};
    rom_lead[308] = 16'd5200;
    rom_lead[309] = {1'b0, SLOW, DN, 6'd0, 6'd12, MORE};
    rom_lead[310] = 16'd5524;
    rom_lead[311] = {1'b0, SLOW, DN, 6'd0, 6'd48, LAST};

    // Secret mode remix loop
    rom_lead[312] = 16'd2926;
    rom_lead[313] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[314] = 16'd5852;
    rom_lead[315] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[316] = 16'd4384;
    rom_lead[317] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[318] = 16'd3687;
    rom_lead[319] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[320] = 16'd5852;
    rom_lead[321] = {1'b0, SLOW, DN, 6'd0, 6'd16, MORE};
    rom_lead[322] = 16'd4384;
    rom_lead[323] = {1'b0, SLOW, DN, 6'd0, 6'd28, MORE};
    rom_lead[324] = 16'd3687;
    rom_lead[325] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[326] = 16'd3100;
    rom_lead[327] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[328] = 16'd6200;
    rom_lead[329] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[330] = 16'd4645;
    rom_lead[331] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[332] = 16'd3906;
    rom_lead[333] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[334] = 16'd6200;
    rom_lead[335] = {1'b0, SLOW, DN, 6'd0, 6'd16, MORE};
    rom_lead[336] = 16'd4645;
    rom_lead[337] = {1'b0, SLOW, DN, 6'd0, 6'd28, MORE};
    rom_lead[338] = 16'd3906;
    rom_lead[339] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[340] = 16'd2926;
    rom_lead[341] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[342] = 16'd5852;
    rom_lead[343] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[344] = 16'd4384;
    rom_lead[345] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[346] = 16'd3687;
    rom_lead[347] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[348] = 16'd5852;
    rom_lead[349] = {1'b0, SLOW, DN, 6'd0, 6'd16, MORE};
    rom_lead[350] = 16'd4384;
    rom_lead[351] = {1'b0, SLOW, DN, 6'd0, 6'd28, MORE};
    rom_lead[352] = 16'd3687;
    rom_lead[353] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[354] = 16'd3687;
    rom_lead[355] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[356] = 16'd3906;
    rom_lead[357] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[358] = 16'd4138;
    rom_lead[359] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[360] = 16'd0;
    rom_lead[361] = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[362] = 16'd4138;
    rom_lead[363] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[364] = 16'd4384;
    rom_lead[365] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[366] = 16'd4645;
    rom_lead[367] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[368] = 16'd0;
    rom_lead[369] = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[370] = 16'd4645;
    rom_lead[371] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[372] = 16'd4921;
    rom_lead[373] = {1'b0, SLOW, DN, 6'd0, 6'd15, MORE};
    rom_lead[374] = 16'd5214;
    rom_lead[375] = {1'b0, SLOW, DN, 6'd0, 6'd14, MORE};
    rom_lead[376] = 16'd0;
    rom_lead[377] = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[378] = 16'd5852;
    rom_lead[379] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[380] = 16'd0;
    rom_lead[381] = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[382] = 16'd2926;
    rom_lead[383] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[384] = 16'd5852;
    rom_lead[385] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[386] = 16'd4384;
    rom_lead[387] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[388] = 16'd5214;
    rom_lead[389] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[390] = 16'd4921;
    rom_lead[391] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[392] = 16'd4384;
    rom_lead[393] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[394] = 16'd3687;
    rom_lead[395] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[396] = 16'd4384;
    rom_lead[397] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[398] = 16'd2926;
    rom_lead[399] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[400] = 16'd5852;
    rom_lead[401] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[402] = 16'd4384;
    rom_lead[403] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[404] = 16'd5214;
    rom_lead[405] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[406] = 16'd5852;
    rom_lead[407] = {1'b0, SLOW, DN, 6'd0, 6'd33, MORE};
    rom_lead[408] = 16'd4384;
    rom_lead[409] = {1'b0, SLOW, DN, 6'd0, 6'd11, MORE};
    rom_lead[410] = 16'd5852;
    rom_lead[411] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[412] = 16'd6960;
    rom_lead[413] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[414] = 16'd5852;
    rom_lead[415] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[416] = 16'd5214;
    rom_lead[417] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[418] = 16'd4384;
    rom_lead[419] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[420] = 16'd5214;
    rom_lead[421] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[422] = 16'd4384;
    rom_lead[423] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[424] = 16'd3906;
    rom_lead[425] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[426] = 16'd3687;
    rom_lead[427] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[428] = 16'd3285;
    rom_lead[429] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[430] = 16'd3687;
    rom_lead[431] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[432] = 16'd4384;
    rom_lead[433] = {1'b0, SLOW, DN, 6'd0, 6'd22, MORE};
    rom_lead[434] = 16'd5852;
    rom_lead[435] = {1'b0, SLOW, DN, 6'd0, 6'd44, MORE};
    rom_lead[436] = 16'd0;
    rom_lead[437] = {1'b0, SLOW, DN, 6'd0, 6'd22, LAST};
  end

  // 5 ms tick
  localparam [17:0] DIV_MAX    = CLKS_PER_TICK - 18'd1;
  localparam [ 6:0] GAP_PLUS_1 = GAP_TICKS + 7'd1;
  localparam [ 6:0] GAP_PLUS_2 = GAP_TICKS + 7'd2;

  logic [17:0] div;
  logic div_end, tick;
  initial begin
    div     = '0;
    div_end = (DIV_MAX == 18'd0);
    tick    = 1'b0;
  end
  always_ff @(posedge clk) begin
    div_end <= (div == DIV_MAX - 18'd1);
    if (div_end) begin
      div  <= '0;
      tick <= 1'b1;
    end else begin
      div  <= div + 18'd1;
      tick <= 1'b0;
    end
  end

  // Player states
  localparam int I_IDLE = 0, I_FETCH0 = 1, I_FETCH1 = 2, I_LOAD = 3, I_PREP = 4, I_PLAY = 5, I_END = 6;
  localparam [6:0] S_IDLE   = 7'b1 << I_IDLE,
                   S_FETCH0 = 7'b1 << I_FETCH0,
                   S_FETCH1 = 7'b1 << I_FETCH1,
                   S_LOAD   = 7'b1 << I_LOAD,
                   S_PREP   = 7'b1 << I_PREP,
                   S_PLAY   = 7'b1 << I_PLAY,
                   S_END    = 7'b1 << I_END;

  localparam int K_OFF = 0, K_INTRO = 1, K_WAIT_INTER = 2, K_INTER = 3, K_WAIT_LOOP = 4;
  localparam [4:0] C_OFF        = 5'b1 << K_OFF,
                   C_INTRO      = 5'b1 << K_INTRO,
                   C_WAIT_INTER = 5'b1 << K_WAIT_INTER,
                   C_INTER      = 5'b1 << K_INTER,
                   C_WAIT_LOOP  = 5'b1 << K_WAIT_LOOP;

  localparam [1:0] T_RUN = 2'd0, T_IDLE = 2'd1, T_INTER = 2'd2, T_LOOP = 2'd3;

  logic [6:0] state;
  logic [4:0] cycle_mode;
  logic in_cycle;
  logic is_start, is_power, is_disco;

  // Requests and edges
  logic [7:0] prev_btn, fresh_r, fresh_n;
  logic fresh_any;
  logic prev_death, death_edge;
  logic prev_eat, eat_edge;
  logic prev_win, win_edge;
  logic prev_start_screen, boot_done, enter_start_r;
  logic any_btn_r, power_r, disco_r, stop_bg_r;
  logic start_req, req_is_start, ovr_r, dp_r, fire_r, fire_nb_r;
  logic start_req_n, stop_bg_n, enter_start_n;
  logic [8:0] req_pc;

  logic any_req_n, high_req_n;
  assign death_edge = ev_death & ~prev_death;
  assign eat_edge = ev_eat_ghost & ~prev_eat;
  assign win_edge = ev_win & ~prev_win;
  assign any_req_n = death_edge || win_edge || eat_edge || fresh_any;
  assign high_req_n = death_edge || win_edge || eat_edge;

  assign fresh_n = disco_music ? ((btn & ~prev_btn) & 8'b0001_0000) : ((btn & ~prev_btn) & 8'b1101_1111);
  assign enter_start_n = ((!boot_done) || (start_screen && !prev_start_screen)) && !btn_any && !power_pellet && !disco_music;
  assign stop_bg_n     = (is_disco && !disco_music) || (is_power && !power_pellet) ||
                         (in_cycle && (btn_any || power_pellet || disco_music));
  assign start_req_n = any_req_n && (high_req_n || !(!state[I_IDLE] && is_start));

  initial begin
    prev_btn          = 8'd0;
    fresh_r           = 8'd0;
    fresh_any         = 1'b0;
    prev_death        = 1'b0;
    prev_eat          = 1'b0;
    prev_win          = 1'b0;
    prev_start_screen = 1'b0;
    boot_done         = 1'b0;
    enter_start_r     = 1'b0;
    any_btn_r         = 1'b0;
    power_r           = 1'b0;
    disco_r           = 1'b0;
    stop_bg_r         = 1'b0;
    start_req         = 1'b0;
    ovr_r             = 1'b0;
    dp_r              = 1'b0;
    fire_r            = 1'b0;
    fire_nb_r         = 1'b0;
    req_is_start      = 1'b0;
    req_pc            = 9'd0;
  end

  always_ff @(posedge clk) begin
    prev_btn          <= btn;
    fresh_r           <= fresh_n;
    fresh_any         <= |fresh_n;
    prev_death        <= ev_death;
    prev_eat          <= ev_eat_ghost;
    prev_win          <= ev_win;
    prev_start_screen <= start_screen;
    boot_done         <= 1'b1;
    enter_start_r     <= enter_start_n;
    any_btn_r         <= btn_any;
    power_r           <= power_pellet;
    disco_r           <= disco_music;
    dp_r              <= disco_music || power_pellet;
    stop_bg_r         <= stop_bg_n;
    start_req         <= start_req_n;
    ovr_r             <= start_req_n || stop_bg_n || enter_start_n;
    req_is_start      <= !(death_edge || win_edge || eat_edge) && fresh_r[4];

    if (death_edge) req_pc <= PC_DEATH;
    else if (win_edge) req_pc <= PC_WIN;
    else if (eat_edge) req_pc <= PC_EAT_GHOST;
    else if (fresh_r[4]) req_pc <= PC_INTRO;
    else if (fresh_r[6]) req_pc <= PC_B;
    else if (fresh_r[7]) req_pc <= PC_A;
    else if (fresh_r[3]) req_pc <= PC_UP;
    else if (fresh_r[2]) req_pc <= PC_DOWN;
    else if (fresh_r[1]) req_pc <= PC_LEFT;
    else req_pc <= PC_RIGHT;
  end

  // ROM read and pitch slide
  logic [8:0] pc, lead_raddr;
  logic [15:0] lead_rdata;

  assign lead_raddr = {pc[8:1], state[I_FETCH1]};
  always_ff @(posedge clk) lead_rdata <= rom_lead[lead_raddr];

  logic [13:0] cur, cur_nx_r;
  logic [7:0] slide_step;
  logic       slide_up;

  initial cur_nx_r = 14'd0;
  always_ff @(posedge clk) begin
    cur_nx_r <= slide_up ? (cur + {6'd0, slide_step}) : (cur - {6'd0, slide_step});
  end

  // Idle timer
  logic [ 1:0] tmr_cmd;
  logic [10:0] tmr;
  logic        tmr_done;
  logic        tmr_run;

  assign tmr_run = state[I_IDLE] && !dp_r && !(any_btn_r && !in_cycle);

  initial begin
    tmr      = IDLE_WAIT_TICKS;
    tmr_done = 1'b0;
  end

  always_ff @(posedge clk) begin
    fire_r    <= div_end && (tmr_cmd == T_RUN) && tmr_done;
    fire_nb_r <= div_end && (tmr_cmd == T_RUN) && tmr_done && !btn_any;
  end

  always_ff @(posedge clk) begin
    if (tmr_cmd == T_IDLE) begin
      tmr      <= IDLE_WAIT_TICKS;
      tmr_done <= 1'b0;
    end else if (tmr_cmd == T_INTER) begin
      tmr      <= INTER_WAIT_TICKS;
      tmr_done <= 1'b0;
    end else if (tmr_cmd == T_LOOP) begin
      tmr      <= LOOP_WAIT_TICKS;
      tmr_done <= 1'b0;
    end else if (tick && tmr_run) begin
      if (tmr_done) begin
        tmr      <= IDLE_WAIT_TICKS;
        tmr_done <= 1'b0;
      end else begin
        tmr      <= tmr - 11'd1;
        tmr_done <= (tmr <= 11'd2);
      end
    end
  end

  // Player
  logic [5:0] rem;
  logic rem_one, rem_gap;
  logic last_note, is_rest, vol_on;

  initial begin
    state      = S_IDLE;
    cycle_mode = C_OFF;
    in_cycle   = 1'b0;
    tmr_cmd    = T_RUN;
    pc         = 9'd0;
    is_start   = 1'b0;
    is_power   = 1'b0;
    is_disco   = 1'b0;
    cur        = 14'd0;
    slide_step = 8'd0;
    slide_up   = 1'b0;
    rem        = 6'd0;
    rem_one    = 1'b0;
    rem_gap    = 1'b0;
    last_note  = 1'b0;
    is_rest    = 1'b1;
    vol_on     = 1'b0;
    game_go    = 1'b0;
  end

  always_ff @(posedge clk) begin
    game_go <= 1'b0;
    tmr_cmd <= T_RUN;

    if (ovr_r) begin
      cycle_mode <= (enter_start_r && !start_req && !stop_bg_r) ? C_INTRO : C_OFF;
      in_cycle   <= enter_start_r && !start_req && !stop_bg_r;
      tmr_cmd    <= T_IDLE;
      is_power   <= 1'b0;
      is_disco   <= 1'b0;
      vol_on     <= 1'b0;
      state      <= (stop_bg_r && !start_req) ? S_IDLE : S_FETCH0;
      if (start_req) begin
        pc       <= req_pc;
        is_start <= req_is_start;
      end else if (!stop_bg_r) begin
        pc       <= PC_INTRO;
        is_start <= 1'b0;
      end
    end else begin
      (* parallel_case *)
      case (1'b1)
        state[I_IDLE]: begin
          vol_on <= 1'b0;
          if (dp_r) begin
            cycle_mode <= C_OFF;
            in_cycle   <= 1'b0;
            tmr_cmd    <= T_IDLE;
            is_start   <= 1'b0;
            is_power   <= !disco_r;
            is_disco   <= disco_r;
            pc         <= disco_r ? PC_DISCO : PC_POWER;
            state      <= S_FETCH0;
          end else if (fire_nb_r || (fire_r && in_cycle)) begin
            tmr_cmd  <= T_IDLE;
            is_power <= 1'b0;
            is_disco <= 1'b0;
            in_cycle <= 1'b1;
            if (cycle_mode[K_WAIT_INTER]) begin
              cycle_mode <= C_INTER;
              pc         <= PC_INTER;
              state      <= S_FETCH0;
            end else begin
              cycle_mode <= C_INTRO;
              pc         <= PC_INTRO;
              state      <= S_FETCH0;
            end
          end else if (!in_cycle && any_btn_r) begin
            tmr_cmd <= T_IDLE;
          end
        end

        state[I_FETCH0]: state <= S_FETCH1;

        state[I_FETCH1]: begin
          cur   <= lead_rdata[13:0];
          state <= S_LOAD;
        end

        state[I_LOAD]: begin
          slide_step <= lead_rdata[14] ? {lead_rdata[12:7], 2'b00} : {2'b00, lead_rdata[12:7]};
          slide_up   <= lead_rdata[13];
          rem        <= lead_rdata[6:1];
          last_note  <= lead_rdata[0];
          pc         <= pc + 9'd2;
          state      <= S_PREP;
        end

        state[I_PREP]: begin
          rem_one <= (rem <= 6'd1);
          rem_gap <= ({1'b0, rem} <= GAP_PLUS_1);
          is_rest <= (cur == 14'd0);
          vol_on  <= (cur != 14'd0) && ({1'b0, rem} > GAP_TICKS);
          state   <= S_PLAY;
        end

        state[I_PLAY]: begin
          if (tick) begin
            if (rem_one) begin
              if (last_note) begin
                vol_on   <= 1'b0;
                is_power <= 1'b0;
                is_disco <= 1'b0;
                state    <= S_END;
              end else begin
                state <= S_FETCH0;
              end
            end else begin
              rem     <= rem - 6'd1;
              rem_one <= (rem == 6'd2);
              rem_gap <= ({1'b0, rem} <= GAP_PLUS_2);
              if (!is_rest && (slide_step != 8'd0)) cur <= cur_nx_r;
              if (rem_gap) vol_on <= 1'b0;
            end
          end
        end

        state[I_END]: begin
          state <= S_IDLE;
          if (is_start) begin
            game_go  <= 1'b1;
            is_start <= 1'b0;
            tmr_cmd  <= T_IDLE;
          end else if (cycle_mode[K_INTRO]) begin
            cycle_mode <= C_WAIT_INTER;
            tmr_cmd    <= T_INTER;
          end else if (cycle_mode[K_INTER]) begin
            cycle_mode <= C_WAIT_LOOP;
            tmr_cmd    <= T_LOOP;
          end else begin
            tmr_cmd <= T_IDLE;
          end
        end

        default: ;
      endcase
    end
  end

  assign freq_word = {6'd0, cur};
  assign volume    = vol_on ? VOL : 4'd0;
  assign busy      = !state[I_IDLE];

endmodule
