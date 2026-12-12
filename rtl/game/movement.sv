// David
// Tile-grid mover. One instance per character (Pac-Man now, the four ghosts in Phase 3).
// Directions everywhere: 0 = up, 1 = down, 2 = left, 3 = right (same as joystick.sv)
// x_px / y_px = top-left pixel of the character's 8x8 box, measured from the top-left of the
// MAZE, not the screen. Screen y = y_px + 8*MAZE_ROW0.
//
// How it works: at every tile-aligned position it asks the maze about the 4 neighbor tiles
// (and the tile it stands on, if EATS), then waits for tick. Each tick it moves 1 pixel.
module movement #(
    parameter [4:0] START_X   = 5'd13,
    parameter [4:0] START_Y   = 5'd23,
    parameter [1:0] START_DIR = 2'd2,
    parameter       EATS      = 1       // 1 = Pac-Man (eats pellets), 0 = ghost
) (
    input logic       clk,
    input logic       tick,       // one-clock pulse = move 1 pixel (sets the speed)
    input logic       en,         // 0 = frozen
    input logic       load,       // pulse: back to start tile (wait for maze busy = 0 first)
    input logic [1:0] dir_req,    // from joystick, or from the ghost AI
    input logic       dir_valid,  // 1 = dir_req counts; 0 = keep going straight
    input logic       can_door,   // 1 = the ghost door is passable (ghosts only)

    // maze game port (maze_map)
    output logic       q_req,     // high while this mover needs the maze port
    input  logic       q_gnt,     // arbiter says the port is yours (tie to q_req if alone)
    output logic [4:0] q_x,
    output logic [4:0] q_y,
    input  logic       q_wall,
    input  logic       q_door,
    input  logic       q_pellet,
    input  logic       q_power,

    // pellet eaten -> maze_map clear_en / clear_x / clear_y
    output logic       eat_en,
    output logic       eat_power,
    output logic [4:0] eat_x,
    output logic [4:0] eat_y,

    // state for video, collisions and the ghost AI
    output logic [7:0] x_px,
    output logic [7:0] y_px,
    output logic [4:0] tile_x,    // tile the character is mostly in (for collisions)
    output logic [4:0] tile_y,
    output logic [1:0] dir,       // facing direction (keeps its value when stopped)
    output logic       moving,
    output logic       ready,     // at a tile center with open_mask valid (ghost AI decides now)
    output logic [3:0] open_mask  // bit d = 1 if the neighbor in direction d is passable
);

  localparam [2:0] S_REQ = 3'd0, S_SET = 3'd1, S_WAIT = 3'd2, S_SAMP = 3'd3, S_READY = 3'd4, S_MOVE = 3'd5;
  localparam [2:0] K_FIRST = EATS ? 3'd0 : 3'd1;

  logic [2:0] state;
  logic [2:0] k;  // 0 = my own tile, 1..4 = up, down, left, right
  logic       pend;  // a tick arrived while I was busy looking

  initial begin
    x_px      = {START_X, 3'b000};
    y_px      = {START_Y, 3'b000};
    dir       = START_DIR;
    moving    = 1'b0;
    open_mask = 4'b0000;
    state     = S_REQ;
    k         = K_FIRST;
    pend      = 1'b0;
    eat_en    = 1'b0;
    eat_power = 1'b0;
    eat_x     = 5'd0;
    eat_y     = 5'd0;
    q_x       = 5'd0;
    q_y       = 5'd0;
  end

  wire [4:0] tx = x_px[7:3];  // only meaningful when aligned
  wire [4:0] ty = y_px[7:3];
  wire [7:0] cx = x_px + 8'd4;
  wire [7:0] cy = y_px + 8'd4;
  assign tile_x = cx[7:3];
  assign tile_y = cy[7:3];

  assign q_req  = (state == S_REQ) || (state == S_SET) || (state == S_WAIT) || (state == S_SAMP);
  assign ready  = (state == S_READY);

  wire  [1:0] want = dir_valid ? dir_req : dir;

  // which way and where to if a step happens now
  logic [1:0] nd;
  logic [7:0] nx, ny;
  always_comb begin
    if (state == S_READY) nd = open_mask[want] ? want : dir;
    else
      nd = (want == (dir ^ 2'd1)) ? want : dir;  // while between tiles, reversing is always allowed
    nx = x_px;
    ny = y_px;
    case (nd)
      2'd0: ny = y_px - 8'd1;
      2'd1: ny = y_px + 8'd1;
      2'd2: nx = (x_px == 8'd0) ? 8'd216 : (x_px - 8'd1);  // tunnel wrap
      default: nx = (x_px == 8'd216) ? 8'd0 : (x_px + 8'd1);
    endcase
  end

  wire step = en && (tick || pend) && ((state == S_READY) || (state == S_MOVE));
  wire aligned_next = (nx[2:0] == 3'd0) && (ny[2:0] == 3'd0);

  always_ff @(posedge clk) begin
    eat_en    <= 1'b0;
    eat_power <= 1'b0;

    if (load) begin
      x_px      <= {START_X, 3'b000};
      y_px      <= {START_Y, 3'b000};
      dir       <= START_DIR;
      moving    <= 1'b0;
      open_mask <= 4'b0000;
      pend      <= 1'b0;
      k         <= K_FIRST;
      state     <= S_REQ;
    end else begin
      if (step) pend <= 1'b0;
      else if (tick && en) pend <= 1'b1;

      case (state)
        S_REQ: if (q_gnt) state <= S_SET;

        S_SET: begin  // put the address on the maze port
          case (k)
            3'd0: begin
              q_x <= tx;
              q_y <= ty;
            end
            3'd1: begin
              q_x <= tx;
              q_y <= ty - 5'd1;
            end
            3'd2: begin
              q_x <= tx;
              q_y <= ty + 5'd1;
            end
            3'd3: begin
              q_x <= tx - 5'd1;
              q_y <= ty;
            end
            default: begin
              q_x <= tx + 5'd1;
              q_y <= ty;
            end
          endcase
          state <= S_WAIT;
        end

        S_WAIT: state <= S_SAMP;  // maze_map has 1 clock of read latency

        S_SAMP: begin
          if (k == 3'd0) begin
            if (q_pellet || q_power) begin
              eat_en    <= 1'b1;
              eat_power <= q_power;
              eat_x     <= tx;
              eat_y     <= ty;
            end
          end else begin
            open_mask[k[1:0]-2'd1] <= !q_wall && (!q_door || can_door);
          end
          if (k == 3'd4) begin
            k     <= K_FIRST;
            state <= S_READY;
          end else begin
            k     <= k + 3'd1;
            state <= S_SET;
          end
        end

        S_READY: begin  // standing on a tile center
          if (step) begin
            if (open_mask[nd]) begin
              dir    <= nd;
              moving <= 1'b1;
              x_px   <= nx;
              y_px   <= ny;
              state  <= aligned_next ? S_REQ : S_MOVE;  // only aligned at once after a tunnel wrap
            end else begin
              moving <= 1'b0;  // blocked: wait here for a new direction
            end
          end
        end

        S_MOVE: begin  // between tile centers
          if (step) begin
            dir  <= nd;
            x_px <= nx;
            y_px <= ny;
            if (aligned_next) state <= S_REQ;
          end
        end

        default: state <= S_REQ;
      endcase
    end
  end

endmodule
