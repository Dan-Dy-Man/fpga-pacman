// David (serial squarer for iCE40 UP5K timing)
// One ghost. Instantiate it four times, ID = 0..3.
//
//   ID 0  Blinky (red)     aims at Pac-Man's tile
//   ID 1  Pinky  (pink)    aims 4 tiles ahead of Pac-Man
//   ID 2  Inky   (cyan)    aims at the point that mirrors Blinky around "2 tiles ahead of Pac-Man"
//   ID 3  Clyde  (orange)  aims at Pac-Man when far away, goes home to his corner when close
//
// mode output for the sprite renderer: 0 = normal, 1 = frightened, 2 = eaten (eyes only)
module ghost #(
    parameter [1:0] ID = 2'd0
) (
    input logic clk,
    input logic tick,        // 1 pixel per tick (a frightened ghost uses every other tick)
    input logic en,          // 0 = frozen
    input logic load,        // pulse: back to the start (wait for maze busy = 0 first)
    input logic go_out,      // pulse: leave the house (Blinky starts outside and ignores it)
    input logic frightened,  // level: a power pellet is active
    input logic scatter,     // level: 1 = scatter, 0 = chase

    // what the ghost needs to know about Pac-Man (and Blinky, for Inky)
    input logic [7:0] pac_x_px,
    input logic [7:0] pac_y_px,
    input logic [1:0] pac_dir,
    input logic [4:0] blinky_tx,
    input logic [4:0] blinky_ty,

    // maze game port (goes through the arbiter, same as Pac-Man's)
    output wire        q_req,
    input  logic       q_gnt,
    output wire  [4:0] q_x,
    output wire  [4:0] q_y,
    input  logic       q_wall,
    input  logic       q_door,
    input  logic       q_pellet,
    input  logic       q_power,

    // for the sprite renderer and the game FSM
    output wire  [7:0] x_px,        // maze pixels, add 8*MAZE_ROW0 to y for the screen
    output wire  [7:0] y_px,
    output wire  [4:0] tile_x,
    output wire  [4:0] tile_y,
    output wire  [1:0] dir,
    output wire  [1:0] mode,
    output wire        moving,
    output logic       hit_pacman,  // one-clock pulse: a dangerous ghost touched Pac-Man
    output logic       got_eaten    // one-clock pulse: Pac-Man ate this ghost
);

  // ---------------- names for the states ----------------
  localparam [2:0] M_HOUSE = 3'd0, M_LEAVE = 3'd1, M_NORMAL = 3'd2, M_EATEN = 3'd3, M_ENTER = 3'd4;
  localparam [2:0] A_IDLE  = 3'd0, A_PREP  = 3'd1, A_INIT   = 3'd2, A_J     = 3'd3,
                   A_MUL   = 3'd4, A_CMP   = 3'd5, A_DONE   = 3'd6;

  // ---------------- where this ghost starts ----------------
  localparam [4:0] SX = (ID == 2'd2) ? 5'd11 : (ID == 2'd3) ? 5'd16 : 5'd13;
  localparam [4:0] SY = (ID == 2'd0) ? 5'd11 : 5'd14;
  localparam [1:0] SD = (ID == 2'd0) ? 2'd2 : 2'd0;
  localparam [2:0] START_STATE = (ID == 2'd0) ? M_NORMAL : M_HOUSE;

  logic [ 2:0] state;  // which mode
  logic [ 2:0] ai_st;  // where the brain is in its thinking steps
  logic        decided;  // a direction is ready for this tile
  logic        rev_pend;  // a mode flipped: turn around at the next tile center
  logic [ 1:0] ai_dir;  // the direction the brain picked
  logic [ 1:0] j;  // which neighbor is being measured (0..3)
  logic [ 3:0] cand;  // neighbors the brain is allowed to pick
  logic [ 1:0] best_dir;
  logic [14:0] best_d2;
  logic [14:0] acc;
  logic [6:0] sq_m, abs_y_r;
  logic [12:0] sq_s;
  logic [ 2:0] sq_cnt;
  logic        sq_ph;
  logic signed [7:0] t_x, t_y;  // target tile, latched for the measuring steps
  logic signed [7:0] cdx_r, cdy_r;
  logic [7:0] lfsr;  // random numbers for frightened mode
  logic half, near_d, fr_d, sc_d;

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
    lfsr       = 8'h5A + (ID * 8'd37);
    half       = 1'b0;
    near_d     = 1'b0;
    fr_d       = 1'b0;
    sc_d       = 1'b0;
    hit_pacman = 1'b0;
    got_eaten  = 1'b0;
  end

  wire       door_ok = (state == M_LEAVE) || (state == M_EATEN) || (state == M_ENTER);
  wire       fright = frightened && (state == M_NORMAL);

  // ---------------- the mover ----------------
  wire       m_ready;
  wire [3:0] m_open;
  wire       m_en = en && (state != M_HOUSE) && (!m_ready || decided);  // wait for the brain
  wire       tick_m = tick && (!fright || half);  // frightened = half speed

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

  // ---------------- tiles as signed numbers ----------------
  wire [4:0] ax = x_px[7:3];
  wire [4:0] ay = y_px[7:3];
  wire signed [7:0] sax = {3'b000, ax};
  wire signed [7:0] say = {3'b000, ay};
  wire [7:0] pcx = pac_x_px + 8'd4;
  wire [7:0] pcy = pac_y_px + 8'd4;
  wire signed [7:0] ptx = {3'b000, pcx[7:3]};
  wire signed [7:0] pty = {3'b000, pcy[7:3]};

  // ---------------- where do I want to go? ----------------
  logic signed [7:0] vx, vy, cor_x, cor_y, ch_x, ch_y, ahead_x, ahead_y, tgt_x, tgt_y, cdx, cdy;
  logic clyde_far;

  always_comb begin
    case (pac_dir)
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
        ch_x = ptx;
        ch_y = pty;
      end
      2'd1: begin
        ch_x = ptx + (vx <<< 2);
        ch_y = pty + (vy <<< 2);
      end
      2'd2: begin
        ahead_x = ptx + (vx <<< 1);
        ahead_y = pty + (vy <<< 1);
        ch_x    = (ahead_x <<< 1) - $signed({3'b000, blinky_tx});
        ch_y    = (ahead_y <<< 1) - $signed({3'b000, blinky_ty});
      end
      default: begin
        ch_x = clyde_far ? ptx : cor_x;
        ch_y = clyde_far ? pty : cor_y;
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

  // ---------------- which neighbors may I pick? ----------------
  wire [3:0] no_rev = m_open & ~(4'd1 << (dir ^ 2'd1));
  wire [3:0] cand_c = (no_rev != 4'd0) ? no_rev : m_open;

  // measuring step j looks at: up, left, down, right (ties go that way)
  wire [1:0] jdir = (j == 2'd0) ? 2'd0 : (j == 2'd1) ? 2'd2 : (j == 2'd2) ? 2'd1 : 2'd3;

  logic signed [7:0] nbx, nby;
  logic signed [8:0] dx, dy;
  logic [8:0] dx_abs, dy_abs;
  always_comb begin
    case (jdir)
      2'd0: begin
        nbx = sax;
        nby = say - 8'sd1;
      end
      2'd1: begin
        nbx = sax;
        nby = say + 8'sd1;
      end
      2'd2: begin
        nbx = sax - 8'sd1;
        nby = say;
      end
      default: begin
        nbx = sax + 8'sd1;
        nby = say;
      end
    endcase
    dx     = nbx - t_x;
    dy     = nby - t_y;
    dx_abs = dx[8] ? -dx : dx;
    dy_abs = dy[8] ? -dy : dy;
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

  // ---------------- touching Pac-Man ----------------
  wire signed [8:0] ddx = $signed({1'b0, x_px}) - $signed({1'b0, pac_x_px});
  wire signed [8:0] ddy = $signed({1'b0, y_px}) - $signed({1'b0, pac_y_px});
  wire near = (ddx > -9'sd6) && (ddx < 9'sd6) && (ddy > -9'sd6) && (ddy < 9'sd6);
  wire touch = near && !near_d && en;

  // ---------------- the brain ----------------
  always_ff @(posedge clk) begin
    hit_pacman <= 1'b0;
    got_eaten  <= 1'b0;
    lfsr       <= {lfsr[6:0], lfsr[7] ^ lfsr[5] ^ lfsr[4] ^ lfsr[3]};
    near_d     <= near;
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
          ai_st <= A_INIT;
        end

        A_INIT: begin
          t_x      <= tgt_x;
          t_y      <= tgt_y;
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
            best_dir <= pick_dir(cand_c, lfsr[1:0]);
            ai_st    <= A_DONE;
          end else begin
            ai_st <= A_J;
          end
        end

        // load |dx| and |dy| for neighbor j (skip if not an allowed candidate)
        A_J: begin
          if (!cand[jdir]) begin
            if (j == 2'd3) ai_st <= A_DONE;
            else j <= j + 2'd1;
          end else begin
            sq_m    <= dx_abs[6:0];
            sq_s    <= {6'd0, dx_abs[6:0]};
            abs_y_r <= dy_abs[6:0];
            acc     <= 15'd0;
            sq_cnt  <= 3'd0;
            sq_ph   <= 1'b0;
            ai_st   <= A_MUL;
          end
        end

        // serial shift-and-add: 7 clocks for |dx|^2, then 7 clocks for |dy|^2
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

        // compare squared distance and move to next neighbor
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
