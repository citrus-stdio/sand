#[compute]
#version 450

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba32f, binding = 0) uniform image2D current_grid;
layout(rgba32f, binding = 1) uniform image2D next_grid;

void main () {
    ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
    ivec2 size = imageSize(current_grid);
    
    if (uv.x >= size.x || uv.y >= size.y) return;
    
    // 1. Peek at our own current state
    vec4 current_cell = imageLoad(current_grid, uv);
    float my_type = current_cell.r;
    
    // Prepare what we will output by default (empty air)
    vec4 next_cell = vec4(0.0, 0.0, 0.0, 0.0);
    
    // --- CASE A: WE ARE AN EMPTY CELL (AIR) ---
    // We need to look UP and see if sand or water is falling into us.
    if (my_type < 0.5) {
        ivec2 above = uv + ivec2(0, -1);
        ivec2 above_left = uv + ivec2(1, -1);  // Falling diagonally right means coming from left
        ivec2 above_right = uv + ivec2(-1, -1); // Falling diagonally left means coming from right
        
        // Is a particle directly above us falling down?
        if (above.y >= 0) {
            vec4 cell_above = imageLoad(current_grid, above);
            if (cell_above.r > 0.5) { 
                // A particle is there! Let's check if its velocity wants it to fall into us.
                float vel_y = min(cell_above.b + 0.2, 5.0);
                if (int(floor(vel_y)) >= 1) {
                    next_cell = vec4(cell_above.r, cell_above.g, vel_y, 1.0);
                }
            }
        }
        
        // If nothing fell straight down, check if something is sliding in diagonally
        if (next_cell.r < 0.5) {
            if (above_left.x < size.x && above_left.y >= 0) {
                vec4 cell_l = imageLoad(current_grid, above_left);
                // If it's sand/water, and it was blocked below, it wants to slide diagonally
                if (cell_l.r > 0.5 && imageLoad(current_grid, above_left + ivec2(0,1)).r > 0.5) {
                    next_cell = vec4(cell_l.r, cell_l.g, 1.0, 1.0);
                }
            }
        }
        if (next_cell.r < 0.5) {
            if (above_right.x >= 0 && above_right.y >= 0) {
                vec4 cell_r = imageLoad(current_grid, above_right);
                if (cell_r.r > 0.5 && imageLoad(current_grid, above_right + ivec2(0,1)).r > 0.5) {
                    next_cell = vec4(cell_r.r, cell_r.g, 1.0, 1.0);
                }
            }
        }
    } 
    // --- CASE B: WE ARE CURRENTLY AN ACTIVE PARTICLE ---
    // We need to look DOWN to see if we are able to move out of our current tile.
    else {
        float vel_x = current_cell.g;
        float vel_y = min(current_cell.b + 0.2, 5.0);
        int move_dist = int(floor(vel_y));
        
        bool can_move_down = false;
        ivec2 check_pos = uv + ivec2(0, 1);
        
        if (check_pos.y < size.y && imageLoad(current_grid, check_pos).r < 0.5) {
            can_move_down = true;
        }
        
        // If we can't move down, can we slide diagonally?
        bool can_slide_diag = false;
        if (!can_move_down) {
            ivec2 diag_left = uv + ivec2(-1, 1);
            ivec2 diag_right = uv + ivec2(1, 1);
            if ((diag_left.x >= 0 && imageLoad(current_grid, diag_left).r < 0.5) ||
                (diag_right.x < size.x && imageLoad(current_grid, diag_right).r < 0.5)) {
                can_slide_diag = true;
            }
        }
        
        // If we CANNOT move anywhere, we stay right here!
        if (!can_move_down && !can_slide_diag) {
            next_cell = vec4(my_type, vel_x, 0.0, 1.0); // Reset velocity since we hit the floor
        }
        // If we CAN move away, we let our default 'vec4(0.0)' state clear this pixel out!
    }
    
    // 2. Each thread exclusively writes ONLY to its own personal coordinate.
    // Zero race conditions, zero visual stomping!
    imageStore(next_grid, uv, next_cell);
}
