// David
// Ghost movement and chase AI, one instance per ghost (ID 0 Blinky, 1 Pinky, 2 Inky, 3 Clyde)
module ghost #(
    parameter [1:0] ID = 2'd0
) (
    input logic clk,
    input logic tick,
    input logic en,
    input logic load,
    input logic go_out,
    input logic frightened,
    input logic scatter,

    input logic [7:0] pac_x_px,
    input logic [7:0] pac_y_px,
    input logic [1:0] pac_dir,
    input logic [4:0] blinky_tx,
    input logic [4:0] blinky_ty,

    output wire        q_req,
    input  logic       q_gnt,
    output wire  [4:0] q_x,
    output wire  [4:0] q_y,
    input  logic       q_wall,
    input  logic       q_door,
    input  logic       q_pellet,
    input  logic       q_power,

    output wire  [7:0] x_px,
    output wire  [7:0] y_px,
    output wire  [4:0] tile_x,
    output wire  [4:0] tile_y,
    output wire  [1:0] dir,
    output wire  [1:0] mode,
    output wire        moving,
    output logic       hit_pacman,
    output logic       got_eaten
);

  // States
  localparam [2:0] M_HOUSE = 3'd0, M_LEAVE = 3'd1, M_NORMAL = 3'd2, M_EATEN = 3'd3, M_ENTER = 3'd4;
  localparam [3:0] A_IDLE = 4'd0, A_PREP = 4'd1, A_FAR = 4'd2, A_TGT = 4'd3, A_INIT = 4'd4,
                   A_J = 4'd5, A_ABS = 4'd6, A_MUL = 4'd7, A_CMP = 4'd8, A_DONE = 4'd9;

  localparam [4:0] SX = (ID == 2'd2) ? 5'd11 : (ID == 2'd3) ? 5'd16 : 5'd13;
  localparam [4:0] SY = (ID == 2'd0) ? 5'd11 : 5'd14;
  localparam [1:0] SD = (ID == 2'd0) ? 2'd2 : 2'd0;
  localparam [2:0] START_STATE = (ID == 2'd0) ? M_NORMAL : M_HOUSE;

  logic [ 2:0] state;
  logic [ 3:0] ai_st;
  logic        decided;
  logic        rev_pend;
  logic [ 1:0] ai_dir;
  logic [ 1:0] j;
  logic [ 3:0] cand;
  logic [ 1:0] best_dir;
  logic [14:0] best_d2;
  logic [14:0] acc;
  logic [6:0] sq_m, abs_y_r;
  logic [12:0] sq_s;
  logic [ 2:0] sq_cnt;
  logic        sq_ph;
  logic signed [7:0] t_x, t_y;
  logic signed [7:0] cdx_r, cdy_r, p_tx, p_ty, b_tx, b_ty;
  logic [1:0] p_dir;
  logic signed [8:0] bdx, bdy, dx_r, dy_r;
  logic [7:0] lfsr;
  logic [1:0] rnd;
  logic half, near_d, fr_d, sc_d, far_r;

  initial begin
    state      = START_STATE;
    ai_st      = A_IDLE;
    decided    = 1'b0;
    rev_pend   = 1'b0;
    ai_dir     = SD;
    j          = 2'd0;
    cand       = 4'd0;
    best_dir   = SD;
    best_d2    = 15'h7FFF;
    acc        = 15'd0;
    sq_m       = 7'd0;
    abs_y_r    = 7'd0;
    sq_s       = 13'd0;
    sq_cnt     = 3'd0;
    sq_ph      = 1'b0;
    t_x        = 8'sd0;
    t_y        = 8'sd0;
    cdx_r      = 8'sd0;
    cdy_r      = 8'sd0;
    p_tx       = 8'sd0;
    p_ty       = 8'sd0;
    b_tx       = 8'sd0;
    b_ty       = 8'sd0;
    p_dir      = 2'd0;
    bdx        = 9'sd0;
    bdy        = 9'sd0;
    dx_r       = 9'sd0;
    dy_r       = 9'sd0;
    lfsr       = 8'h5A + (ID * 8'd37);
    rnd        = 2'd0;
    half       = 1'b0;
    near_d     = 1'b0;
    fr_d       = 1'b0;
    sc_d       = 1'b0;
    far_r      = 1'b0;
    hit_pacman = 1'b0;
    got_eaten  = 1'b0;
  end

  // Mover
  wire       door_ok = (state == M_LEAVE) || (state == M_EATEN) || (state == M_ENTER);
  wire       fright = frightened && (state == M_NORMAL);

  wire       m_ready;
  wire [3:0] m_open;
  wire       m_en = en && (state != M_HOUSE) && (!m_ready || decided);
  wire       tick_m = tick && (!fright || half);

  movement #(
      .START_X(SX),
      .START_Y(SY),
      .START_DIR(SD),
      .EATS(1'b0)
  ) u_move (
      .clk(clk),
      .tick(tick_m),
      .en(m_en),
      .load(load),
      .dir_req(ai_dir),
      .dir_valid(1'b1),
      .can_door(door_ok),
      .q_req(q_req),
      .q_gnt(q_gnt),
      .q_x(q_x),
      .q_y(q_y),
      .q_wall(q_wall),
      .q_door(q_door),
      .q_pellet(q_pellet),
      .q_power(q_power),
      .eat_en(),
      .eat_power(),
      .eat_x(),
      .eat_y(),
      .x_px(x_px),
      .y_px(y_px),
      .tile_x(tile_x),
      .tile_y(tile_y),
      .dir(dir),
      .moving(moving),
      .ready(m_ready),
      .open_mask(m_open)
  );

  assign mode = (state == M_EATEN || state == M_ENTER) ? 2'd2 : fright ? 2'd1 : 2'd0;

  // Target tile
  wire [4:0] ax = x_px[7:3];
  wire [4:0] ay = y_px[7:3];
  wire signed [7:0] sax = {3'b000, ax};
  wire signed [7:0] say = {3'b000, ay};
  wire [7:0] pcx = pac_x_px + 8'd4;
  wire [7:0] pcy = pac_y_px + 8'd4;
  wire signed [7:0] ptx = {3'b000, pcx[7:3]};
  wire signed [7:0] pty = {3'b000, pcy[7:3]};

  logic signed [7:0] vx, vy, cor_x, cor_y, ch_x, ch_y, ahead_x, ahead_y, tgt_x, tgt_y;
  logic clyde_far;

  always_comb begin
    case (p_dir)
      2'd0: begin
        vx = 8'sd0;
        vy = -8'sd1;
      end
      2'd1: begin
        vx = 8'sd0;
        vy = 8'sd1;
      end
      2'd2: begin
        vx = -8'sd1;
        vy = 8'sd0;
      end
      default: begin
        vx = 8'sd1;
        vy = 8'sd0;
      end
    endcase

    case (ID)
      2'd0: begin
        cor_x = 8'sd25;
        cor_y = -8'sd3;
      end
      2'd1: begin
        cor_x = 8'sd2;
        cor_y = -8'sd3;
      end
      2'd2: begin
        cor_x = 8'sd27;
        cor_y = 8'sd33;
      end
      default: begin
        cor_x = 8'sd0;
        cor_y = 8'sd33;
      end
    endcase

    clyde_far = ((cdx_r[7] ? -cdx_r : cdx_r) + (cdy_r[7] ? -cdy_r : cdy_r)) > 8'sd8;

    ahead_x   = 8'sd0;
    ahead_y   = 8'sd0;
    case (ID)
      2'd0: begin
        ch_x = p_tx;
        ch_y = p_ty;
      end
      2'd1: begin
        ch_x = p_tx + (vx <<< 2);
        ch_y = p_ty + (vy <<< 2);
      end
      2'd2: begin
        ahead_x = p_tx + (vx <<< 1);
        ahead_y = p_ty + (vy <<< 1);
        ch_x    = (ahead_x <<< 1) - b_tx;
        ch_y    = (ahead_y <<< 1) - b_ty;
      end
      default: begin
        ch_x = far_r ? p_tx : cor_x;
        ch_y = far_r ? p_ty : cor_y;
      end
    endcase

    case (state)
      M_LEAVE, M_EATEN: begin
        tgt_x = 8'sd13;
        tgt_y = 8'sd11;
      end
      M_ENTER: begin
        tgt_x = 8'sd13;
        tgt_y = 8'sd14;
      end
      default: begin
        tgt_x = scatter ? cor_x : ch_x;
        tgt_y = scatter ? cor_y : ch_y;
      end
    endcase
  end

  // Neighbor distances
  wire [3:0] no_rev = m_open & ~(4'd1 << (dir ^ 2'd1));
  wire [3:0] cand_c = (no_rev != 4'd0) ? no_rev : m_open;

  wire [1:0] jdir = (j == 2'd0) ? 2'd0 : (j == 2'd1) ? 2'd2 : (j == 2'd2) ? 2'd1 : 2'd3;

  logic signed [8:0] dx, dy;
  logic [8:0] dx_abs, dy_abs;
  always_comb begin
    case (jdir)
      2'd0: begin
        dx = bdx;
        dy = bdy - 9'sd1;
      end
      2'd1: begin
        dx = bdx;
        dy = bdy + 9'sd1;
      end
      2'd2: begin
        dx = bdx - 9'sd1;
        dy = bdy;
      end
      default: begin
        dx = bdx + 9'sd1;
        dy = bdy;
      end
    endcase
    dx_abs = dx_r[8] ? -dx_r : dx_r;
    dy_abs = dy_r[8] ? -dy_r : dy_r;
  end

  function automatic [1:0] pick_dir(input [3:0] c, input [1:0] r);
    integer n;
    reg [1:0] d;
    reg found;
    begin
      pick_dir = r;
      found    = 1'b0;
      for (n = 0; n < 4; n = n + 1) begin
        d = r + n[1:0];
        if (!found && c[d]) begin
          pick_dir = d;
          found    = 1'b1;
        end
      end
    end
  endfunction

  // Pac-Man collision
  wire signed [8:0] ddx = $signed({1'b0, x_px}) - $signed({1'b0, pac_x_px});
  wire signed [8:0] ddy = $signed({1'b0, y_px}) - $signed({1'b0, pac_y_px});
  wire near = (ddx > -9'sd6) && (ddx < 9'sd6) && (ddy > -9'sd6) && (ddy < 9'sd6);
  logic near_r;
  initial near_r = 1'b0;
  always_ff @(posedge clk) near_r <= near;
  wire touch = near_r && !near_d && en;

  // Decision state machine
  always_ff @(posedge clk) begin
    hit_pacman <= 1'b0;
    got_eaten  <= 1'b0;
    lfsr       <= {lfsr[6:0], lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3]};
    near_d     <= near_r;
    fr_d       <= frightened;
    sc_d       <= scatter;
    if (tick) half <= ~half;

    if (load) begin
      state    <= START_STATE;
      ai_st    <= A_IDLE;
      decided  <= 1'b0;
      rev_pend <= 1'b0;
      ai_dir   <= SD;
    end else begin
      if (go_out && state == M_HOUSE) state <= M_LEAVE;
      if (state == M_NORMAL && ((frightened && !fr_d) || (scatter != sc_d))) rev_pend <= 1'b1;
      if (!m_ready) decided <= 1'b0;

      case (ai_st)
        A_IDLE: if (m_ready && state != M_HOUSE && !decided) ai_st <= A_PREP;

        A_PREP: begin
          if (state == M_LEAVE && ay <= 5'd11) state <= M_NORMAL;
          else if (state == M_EATEN && ay == 5'd11 && (ax == 5'd13 || ax == 5'd14))
            state <= M_ENTER;
          else if (state == M_ENTER && ay == 5'd14) state <= M_LEAVE;
          cdx_r <= ptx - sax;
          cdy_r <= pty - say;
          rnd   <= {lfsr[0], lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3]};
          p_tx  <= ptx;
          p_ty  <= pty;
          p_dir <= pac_dir;
          b_tx  <= $signed({3'b000, blinky_tx});
          b_ty  <= $signed({3'b000, blinky_ty});
          ai_st <= A_FAR;
        end

        A_FAR: begin
          far_r <= clyde_far;
          ai_st <= A_TGT;
        end

        A_TGT: begin
          t_x   <= tgt_x;
          t_y   <= tgt_y;
          ai_st <= A_INIT;
        end

        A_INIT: begin
          bdx      <= {sax[7], sax} - {t_x[7], t_x};
          bdy      <= {say[7], say} - {t_y[7], t_y};
          cand     <= cand_c;
          best_d2  <= 15'h7FFF;
          best_dir <= dir;
          j        <= 2'd0;
          if (state != M_NORMAL) rev_pend <= 1'b0;
          if (rev_pend && state == M_NORMAL && m_open[dir^2'd1]) begin
            best_dir <= dir ^ 2'd1;
            rev_pend <= 1'b0;
            ai_st    <= A_DONE;
          end else if (fright) begin
            best_dir <= pick_dir(cand_c, rnd);
            ai_st    <= A_DONE;
          end else begin
            ai_st <= A_J;
          end
        end

        A_J: begin
          if (!cand[jdir]) begin
            if (j == 2'd3) ai_st <= A_DONE;
            else j <= j + 2'd1;
          end else begin
            dx_r  <= dx;
            dy_r  <= dy;
            ai_st <= A_ABS;
          end
        end

        A_ABS: begin
          sq_m    <= dx_abs[6:0];
          sq_s    <= {6'd0, dx_abs[6:0]};
          abs_y_r <= dy_abs[6:0];
          acc     <= 15'd0;
          sq_cnt  <= 3'd0;
          sq_ph   <= 1'b0;
          ai_st   <= A_MUL;
        end

        A_MUL: begin
          if (sq_m[0]) acc <= acc + {2'b00, sq_s};
          if (sq_cnt == 3'd6) begin
            if (!sq_ph) begin
              sq_m   <= abs_y_r;
              sq_s   <= {6'd0, abs_y_r};
              sq_cnt <= 3'd0;
              sq_ph  <= 1'b1;
            end else begin
              ai_st <= A_CMP;
            end
          end else begin
            sq_m   <= {1'b0, sq_m[6:1]};
            sq_s   <= {sq_s[11:0], 1'b0};
            sq_cnt <= sq_cnt + 3'd1;
          end
        end

        A_CMP: begin
          if (acc < best_d2) begin
            best_d2  <= acc;
            best_dir <= jdir;
          end
          if (j == 2'd3) ai_st <= A_DONE;
          else begin
            j     <= j + 2'd1;
            ai_st <= A_J;
          end
        end

        A_DONE: begin
          ai_dir  <= best_dir;
          decided <= 1'b1;
          ai_st   <= A_IDLE;
        end

        default: ai_st <= A_IDLE;
      endcase

      if (touch) begin
        if (state == M_NORMAL && frightened) begin
          state     <= M_EATEN;
          got_eaten <= 1'b1;
          ai_st     <= A_IDLE;
          decided   <= 1'b0;
        end else if (state == M_NORMAL || state == M_LEAVE) begin
          hit_pacman <= 1'b1;
        end
      end
    end
  end

endmodule
