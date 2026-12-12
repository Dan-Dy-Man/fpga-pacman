// David
// Tile grid movement for Pac-Man and the ghosts (0 up, 1 down, 2 left, 3 right)
module movement #(
    parameter [4:0] START_X   = 5'd13,
    parameter [4:0] START_Y   = 5'd23,
    parameter [1:0] START_DIR = 2'd2,
    parameter       EATS      = 1
) (
    input logic       clk,
    input logic       tick,
    input logic       en,
    input logic       load,
    input logic [1:0] dir_req,
    input logic       dir_valid,
    input logic       can_door,

    output logic       q_req,
    input  logic       q_gnt,
    output logic [4:0] q_x,
    output logic [4:0] q_y,
    input  logic       q_wall,
    input  logic       q_door,
    input  logic       q_pellet,
    input  logic       q_power,

    output logic       eat_en,
    output logic       eat_power,
    output logic [4:0] eat_x,
    output logic [4:0] eat_y,

    output logic [7:0] x_px,
    output logic [7:0] y_px,
    output logic [4:0] tile_x,
    output logic [4:0] tile_y,
    output logic [1:0] dir,
    output logic       moving,
    output logic       ready,
    output logic [3:0] open_mask
);

  localparam [2:0] S_REQ = 3'd0, S_SET = 3'd1, S_WAIT = 3'd2, S_SAMP = 3'd3, S_READY = 3'd4, S_MOVE = 3'd5;
  localparam [2:0] K_FIRST = EATS ? 3'd0 : 3'd1;

  logic [2:0] state;
  logic [2:0] k;
  logic       pend;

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

  // Position and next step
  wire [4:0] tx = x_px[7:3];
  wire [4:0] ty = y_px[7:3];
  wire [7:0] cx = x_px + 8'd4;
  wire [7:0] cy = y_px + 8'd4;
  assign tile_x = cx[7:3];
  assign tile_y = cy[7:3];

  assign q_req  = (state == S_REQ) || (state == S_SET) || (state == S_WAIT) || (state == S_SAMP);
  assign ready  = (state == S_READY);

  wire  [1:0] want = dir_valid ? dir_req : dir;

  logic [1:0] nd;
  logic [7:0] nx, ny;
  always_comb begin
    if (state == S_READY) nd = open_mask[want] ? want : dir;
    else nd = (want == (dir ^ 2'd1)) ? want : dir;
    nx = x_px;
    ny = y_px;
    case (nd)
      2'd0: ny = y_px - 8'd1;
      2'd1: ny = y_px + 8'd1;
      2'd2: nx = (x_px == 8'd0) ? 8'd216 : (x_px - 8'd1);
      default: nx = (x_px == 8'd216) ? 8'd0 : (x_px + 8'd1);
    endcase
  end

  wire step = en && (tick || pend) && ((state == S_READY) || (state == S_MOVE));
  wire aligned_next = (nx[2:0] == 3'd0) && (ny[2:0] == 3'd0);

  // Maze lookups and stepping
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

        S_SET: begin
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

        S_WAIT: state <= S_SAMP;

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

        S_READY: begin
          if (step) begin
            if (open_mask[nd]) begin
              dir    <= nd;
              moving <= 1'b1;
              x_px   <= nx;
              y_px   <= ny;
              state  <= aligned_next ? S_REQ : S_MOVE;
            end else begin
              moving <= 1'b0;
            end
          end
        end

        S_MOVE: begin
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
