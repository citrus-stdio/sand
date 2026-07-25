#[compute]
#version 450

// defining thread groups
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

// input texture
layout(rgba32f, binding = 0) uniform image2D current_grid;

// output texture
layout(rgba32f, binding = 1) uniform image2D next_grid;

void main (){
    ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
    ivec2 size = imageSize(current_grid);
    
    // boundary call
    if (uv.x >= size.x || uv.y >= size.y) return;
    
    // loading the current cell for this thread
    vec4 cell = imageLoad(current_grid, uv);
    
    // default state - no changes
    imageStore(next_grid, uv, cell);
    
    // logic encoder
    float type = cell.r;
    float vel_x = cell.g;
    float vel_y = cell.b;
    
    if (type > 0.5) {

        // calculate velocity
        float terminal_velocity = 5.0;
        float gravity = 0.2;
        vel_y += gravity;
        vel_y = min(vel_y, terminal_velocity);

        int move_dist = int(floor(vel_y));

        ivec2 target_pos = uv;

        // downwards movement
        for (int i =1; i <= move_dist; i++){
            ivec2 check_pos = uv + ivec2(0,i);
            // loop until solid
            if (check_pos.y >= size.y || imageLoad(current_grid, check_pos).r > 0.5) {
                vel_y = 0.0;
                break;
            }
            target_pos = check_pos;
        }

        // diagonal sliding
        if (target_pos == uv) {
            ivec2 diag_left = uv + ivec2(-1,1);
            ivec2 diag_right = uv + ivec2(1,1);

            if (diag_left.x >= 0 && diag_left.y < size.y && imageLoad(current_grid, diag_left).r < 0.5) {
                target_pos = diag_left;
                vel_y = 1.0;
            } else if (diag_right.x < size.x && diag_right.y < size.y && imageLoad(current_grid, diag_right).r < 0.5) {
                target_pos = diag_right;
                vel_y = 1.0;
            }
        }

        // horizontal movement
        if (type > 1.5 && target_pos == uv) {
            ivec2 flat_left = uv + ivec2(-1,0);
            ivec2 flat_right = uv + ivec2(1,0);

            bool left_empty = (flat_left.x >= 0 && imageLoad(current_grid, flat_left).r < 0.5);
            bool right_empty = (flat_right.x < size.x && imageLoad(current_grid, flat_right).r < 0.5);

            if (left_empty) {
                target_pos = flat_left;
            } else if (right_empty) {
                target_pos = flat_right;
            }
        }

       // write output
      if (target_pos == uv) {
            imageStore(next_grid, uv, vec4(type, vel_x, vel_y, 1.0));
        } else {
            imageStore(next_grid, uv, vec4(0,0,0,0));
            imageStore(next_grid, target_pos, vec4(type, vel_x, vel_y, 1));
        }
    } else {
        if (imageLoad(next_grid, uv).r < 0.5) {
            imageStore(next_grid, uv, vec4(0,0,0,0));
        }
    }
}

