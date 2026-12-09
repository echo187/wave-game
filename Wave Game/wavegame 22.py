import pygame
import math
import random
import colorsys

# --- Constants ---
WIDTH, HEIGHT = 1000, 800
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
BASE_PLAYER_DIST = 50 
FOV = 800 

# --- Setup ---
pygame.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V23 - Rainbow Glitch Seam")
clock = pygame.time.Clock()

# --- Helper Functions ---
def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def get_level_color(level):
    time_val = pygame.time.get_ticks() / 5000
    if level == 1:
        hue = (time_val % 0.3) + 0.5 
        saturation = 0.7
        brightness = 0.1
    else:
        hue = (time_val % 0.15) 
        saturation = 0.9
        brightness = 0.12
    r, g, b = colorsys.hsv_to_rgb(hue, saturation, brightness) 
    return (int(r*255), int(g*255), int(b*255))

# --- 3D MATH HELPERS ---
def rotate_x(x, y, z, angle):
    c = math.cos(angle)
    s = math.sin(angle)
    ny = y * c - z * s
    nz = y * s + z * c
    return x, ny, nz

def rotate_z(x, y, z, angle):
    c = math.cos(angle)
    s = math.sin(angle)
    nx = x * c - y * s
    ny = x * s + y * c
    return nx, ny, z

def project_3d_point(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: 
        return None, None, None
    
    scale = FOV / z_depth
    screen_x = CENTER[0] + x * scale
    screen_y = CENTER[1] + y * scale
    
    if abs(screen_x) > 5000 or abs(screen_y) > 5000:
        return None, None, None

    return (int(screen_x), int(screen_y)), scale, z_depth

# --- Fractal Player ---
def draw_sierpinski(surface, x, y, size, angle, color, depth, solid=False):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)

    if depth == 0:
        if solid:
            pygame.draw.polygon(surface, color, [p1, p2, p3])
        else:
            pygame.draw.polygon(surface, color, [p1, p2, p3], 1)
            s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
            fill_color = (*color, 50)
            pygame.draw.polygon(s, fill_color, [p1, p2, p3])
            surface.blit(s, (0,0))
    else:
        new_size = size / 2
        draw_sierpinski(surface, x + math.cos(rad) * new_size, y + math.sin(rad) * new_size, new_size, angle, color, depth - 1, solid)
        draw_sierpinski(surface, x + math.cos(rad + 2.094) * new_size, y + math.sin(rad + 2.094) * new_size, new_size, angle, color, depth - 1, solid)
        draw_sierpinski(surface, x + math.cos(rad + 4.188) * new_size, y + math.sin(rad + 4.188) * new_size, new_size, angle, color, depth - 1, solid)

# --- Sacred Torus (Glitch Edition) ---
class SacredTorus:
    def __init__(self):
        self.major_radius = 580 
        self.minor_radius = 280 
        self.num_strands = 8     
        self.wraps_per_torus = 5  
        self.points_per_strand = 100 

    # New parameter: strand_hue (0.0 to 1.0 representing position in draw order)
    def draw_strand(self, surface, start_theta, direction, rot_z, tilt_x, flow_offset, strand_hue, morph_value):
        points_2d = []
        colors = []
        radii = [] 

        for i in range(self.points_per_strand + 1):
            t = i / self.points_per_strand
            theta = start_theta + (t * math.pi * 2) + rot_z
            phi = (t * math.pi * 2 * self.wraps_per_torus * direction) + flow_offset

            # Torus Math
            x = (self.major_radius + self.minor_radius * math.cos(phi)) * math.cos(theta)
            y = (self.major_radius + self.minor_radius * math.cos(phi)) * math.sin(theta)
            z = self.minor_radius * math.sin(phi)
            
            x, y, z = rotate_x(x, y, z, tilt_x)
            screen_pos, scale, z_depth = project_3d_point(x, y, z)
            
            if screen_pos is None: 
                if len(points_2d) > 1:
                    self.render_hybrid(surface, points_2d, colors, radii, morph_value)
                points_2d = []
                colors = []
                radii = []
                continue

            # --- NEW COLOR LOGIC ---
            # Brightness based on depth
            norm_z = (z_depth + 200) / 800
            brightness = max(0.2, min(1.0, 1.0 - norm_z*0.7)) # Brighter up close
            
            # Use the strand_hue (based on draw order index) to pick color
            # Add a slow rotation to the whole rainbow over time
            final_hue = (strand_hue + pygame.time.get_ticks() * 0.0001) % 1.0
            r, g, b = colorsys.hsv_to_rgb(final_hue, 1.0, brightness)
            
            final_color = (int(r*255), int(g*255), int(b*255))
            
            r_dot = max(1, int(1.5 * scale))

            points_2d.append(screen_pos)
            colors.append(final_color)
            radii.append(r_dot)
            
        if len(points_2d) > 1:
             self.render_hybrid(surface, points_2d, colors, radii, morph_value)

    def render_hybrid(self, surface, points, colors, radii, morph):
        # 1. DRAW LINES
        if morph > 0.1:
            for i in range(len(points) - 1):
                c = colors[i]
                line_c = (int(c[0] * morph), int(c[1] * morph), int(c[2] * morph))
                # Slightly thicker lines for more impact
                thickness = 3 if line_c[1] > 100 else 1
                pygame.draw.line(surface, line_c, points[i], points[i+1], thickness)

        # 2. DRAW DOTS
        dot_intensity = 1.0 - morph
        if dot_intensity > 0.1:
            for i in range(len(points)):
                c = colors[i]
                r = radii[i]
                dot_c = (int(c[0] * dot_intensity), int(c[1] * dot_intensity), int(c[2] * dot_intensity))
                pygame.draw.circle(surface, dot_c, points[i], r+1) # Slightly bigger dots


    def draw(self, surface, camera_angle):
        rot_z = math.radians(camera_angle * 0.5)
        flow_offset = pygame.time.get_ticks() * 0.0003
        tilt_x = 0.4 
        
        # Phase Shift
        time_factor = pygame.time.get_ticks() * 0.0003 
        morph_value = (math.sin(time_factor) + 1) / 2
        if morph_value > 0.8: morph_value = 1.0
        if morph_value < 0.2: morph_value = 0.0

        # Draw strands sequentially (Painter's Algorithm)
        for i in range(self.num_strands):
            start_theta = (math.pi * 2 * i) / self.num_strands
            
            # Calculate Hue based on index (0.0 to 1.0 around the ring)
            strand_hue = i / self.num_strands
            
            # Draw direction 1
            self.draw_strand(surface, start_theta, 1, rot_z, tilt_x, flow_offset, strand_hue, morph_value)
            # Draw direction 2 (slightly offset hue for contrast)
            self.draw_strand(surface, start_theta + 0.1, -1, rot_z, tilt_x, flow_offset, (strand_hue + 0.5)%1.0, morph_value)

# --- Classes ---
class Particle:
    def __init__(self, x, y, color):
        self.x = x
        self.y = y
        self.color = color
        angle = random.uniform(0, 6.28)
        speed = random.uniform(0.5, 3.0)
        self.vx = math.cos(angle) * speed
        self.vy = math.sin(angle) * speed
        self.life = 255 
        self.decay = random.randint(4, 10) 

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= self.decay

    def draw(self, surface):
        if self.life > 0:
            fade_factor = self.life / 255
            current_color = (
                int(self.color[0] * fade_factor),
                int(self.color[1] * fade_factor),
                int(self.color[2] * fade_factor)
            )
            pygame.draw.rect(surface, current_color, (self.x, self.y, 3, 3))

class GameState:
    def __init__(self):
        self.camera_angle = 0
        self.rotation_speed = 1.0
        self.difficulty_multiplier = 1.0
        self.last_gap_angle = 0
        self.level = 1 

    def update(self, score):
        self.camera_angle += self.rotation_speed
        self.difficulty_multiplier += 0.0005 
        if self.difficulty_multiplier > 3.5:
            self.difficulty_multiplier = 3.5
            
        if score >= 20:
            self.level = 2
        else:
            self.level = 1

class Player:
    def __init__(self):
        self.angle = 0 

    def update(self, direction, focus_mode):
        speed = 5 if not focus_mode else 2
        self.angle += direction * speed
        self.angle %= 360 

    def get_tip_position(self, camera_angle):
        visual_angle = (self.angle + camera_angle)
        rad_angle = math.radians(visual_angle)
        x = CENTER[0] + math.cos(rad_angle) * BASE_PLAYER_DIST
        y = CENTER[1] + math.sin(rad_angle) * BASE_PLAYER_DIST
        return x, y

    def draw(self, surface, camera_angle):
        visual_angle = (self.angle + camera_angle)
        rad_angle = math.radians(visual_angle)
        player_x = CENTER[0] + math.cos(rad_angle) * BASE_PLAYER_DIST
        player_y = CENTER[1] + math.sin(rad_angle) * BASE_PLAYER_DIST
        
        player_color = get_rainbow_color(0.5) 
        draw_sierpinski(surface, player_x, player_y, 20, visual_angle, player_color, 2)

class WaveWall:
    def __init__(self, difficulty, last_gap_angle):
        self.radius = 900 
        self.speed = 4 * difficulty
        self.gap_size = max(30, 70 - (difficulty * 5))
        
        deviation = random.randint(-60, 60)
        self.gap_angle = (last_gap_angle + deviation) % 360
        
        self.frequency = random.choice([3, 5, 8, 13]) 
        self.amplitude = random.randint(15, 30) 
        self.phase = 0 
        self.phase_speed = random.choice([-0.05, 0.05]) 
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.phase += self.phase_speed 

    def draw(self, surface, camera_angle):
        points = []
        base_c = get_rainbow_color(self.color_offset)
        dark_c = (max(0, base_c[0]-100), max(0, base_c[1]-100), max(0, base_c[2]-100))
        
        step = 3 
        for angle in range(0, 360, step):
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2:
                continue 

            visual_angle = angle + camera_angle
            rad = math.radians(visual_angle)
            
            proximity_mult = 1.0
            if self.radius < 300:
                proximity_mult = 1 + ((300 - self.radius) / 300)
            
            wave_offset = math.sin((math.radians(angle) * self.frequency) + self.phase) * (self.amplitude * proximity_mult)
            current_radius = self.radius + wave_offset

            x = CENTER[0] + math.cos(rad) * current_radius
            y = CENTER[1] + math.sin(rad) * current_radius
            points.append((x, y))

        if len(points) > 1:
            segment = []
            for i in range(len(points) - 1):
                p1 = points[i]
                p2 = points[i+1]
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) > 50:
                    self.draw_segment(surface, segment, base_c, dark_c)
                    segment = []
                else:
                    segment.append(p1)
                    if i == len(points) - 2: 
                        segment.append(p2)
                        self.draw_segment(surface, segment, base_c, dark_c)

    def draw_segment(self, surface, points, base_c, dark_c):
        if len(points) < 2: return
        pygame.draw.lines(surface, dark_c, False, points, 9)
        pygame.draw.lines(surface, base_c, False, points, 5)
        pygame.draw.lines(surface, (255, 255, 255), False, points, 2)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed:
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) > self.gap_size // 2:
                return True
        return False

class AsteroidSwarm:
    def __init__(self, difficulty):
        self.radius = 900
        self.speed = 4.5 * difficulty 
        self.asteroids = [] 
        self.rotation = 0 
        
        num_rocks = random.randint(3, 5)
        for _ in range(num_rocks):
            self.asteroids.append(random.randint(0, 360))
            
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.rotation += 0.1 

    def draw(self, surface, camera_angle):
        rock_color = get_rainbow_color(self.color_offset)
        
        for angle in self.asteroids:
            visual_angle = angle + camera_angle
            rad = math.radians(visual_angle)
            
            x = CENTER[0] + math.cos(rad) * self.radius
            y = CENTER[1] + math.sin(rad) * self.radius
            
            draw_sierpinski(surface, x, y, 30, visual_angle + math.degrees(self.rotation), rock_color, 1, solid=True)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed + 10: 
            for rock_angle in self.asteroids:
                angle_diff = (player_angle - rock_angle + 180) % 360 - 180
                if abs(angle_diff) < 20: 
                    return True
        return False

# --- 3D Metatron's Cube Renderer ---
def draw_metatrons_cube_3d(surface, camera_angle, bg_color):
    r_base = min(255, bg_color[0] + 40)
    g_base = min(255, bg_color[1] + 40)
    b_base = min(255, bg_color[2] + 40)

    nodes_3d = []
    nodes_3d.append((0,0,0)) 
    pulse = 100 + math.sin(pygame.time.get_ticks() * 0.002) * 10
    
    for r_mult in [1, 2]:
        dist = pulse * r_mult
        for i in range(0, 360, 60):
            rad = math.radians(i)
            nodes_3d.append((math.cos(rad)*dist, math.sin(rad)*dist, 0))
            
    projected_nodes = []
    cam_rad = math.radians(camera_angle)
    tilt_rad = 0.5 

    for x,y,z in nodes_3d:
        rx, ry, rz = rotate_z(x, y, z, cam_rad)
        rx, ry, rz = rotate_x(rx, ry, rz, tilt_rad)
        
        screen_pos, scale, z_depth = project_3d_point(rx, ry, rz)
        if screen_pos is None: continue
        
        projected_nodes.append((screen_pos, z_depth, (x,y,z)))

    for i in range(len(projected_nodes)):
        for j in range(i + 1, len(projected_nodes)):
            p1_pos, z1, orig1 = projected_nodes[i]
            p2_pos, z2, orig2 = projected_nodes[j]
            dist = math.hypot(orig1[0]-orig2[0], orig1[1]-orig2[1])

            if dist < pulse * 2.1:
                avg_z = (z1 + z2) / 2
                brightness_factor = min(1.0, max(0.2, (avg_z + 200) / 400))
                line_color = (int(r_base*brightness_factor), int(g_base*brightness_factor), int(b_base*brightness_factor))
                thickness = 1 if avg_z < 0 else 2
                pygame.draw.line(surface, line_color, p1_pos, p2_pos, thickness)

    for pos, z, _ in projected_nodes:
        brightness_factor = min(1.0, max(0.3, (z + 200) / 400))
        node_color = (int(r_base*brightness_factor), int(g_base*brightness_factor), int(b_base*brightness_factor))
        radius = max(2, int((pulse/3) * (FOV / (z + FOV))))
        pygame.draw.circle(surface, node_color, pos, radius, 2)

def main():
    player = Player()
    obstacles = [] 
    particles = [] 
    game_state = GameState()
    
    torus = SacredTorus()
    
    score = 0
    font = pygame.font.SysFont("consolas", 30, bold=True)
    big_font = pygame.font.SysFont("consolas", 60, bold=True)
    
    running = True
    game_over = False
    spawn_timer = 0
    particle_timer = 0

    while running:
        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                running = False
            if event.type == pygame.KEYDOWN and game_over:
                if event.key == pygame.K_SPACE:
                    main()
                    return

        if not game_over:
            keys = pygame.key.get_pressed()
            direction = 0
            if keys[pygame.K_LEFT] or keys[pygame.K_a]:
                direction = -1
            if keys[pygame.K_RIGHT] or keys[pygame.K_d]:
                direction = 1
            
            focus_mode = keys[pygame.K_LSHIFT] or keys[pygame.K_RSHIFT]
            player.update(direction, focus_mode)
            game_state.update(score)

            particle_timer += 1
            if particle_timer > 2: 
                px, py = player.get_tip_position(game_state.camera_angle)
                particles.append(Particle(px, py, get_rainbow_color(0.5)))
                particle_timer = 0

            spawn_timer += 1
            spawn_threshold = max(25, 80 / game_state.difficulty_multiplier)
            
            if spawn_timer > spawn_threshold:
                if game_state.level == 1:
                    obstacles.append(WaveWall(game_state.difficulty_multiplier, game_state.last_gap_angle))
                    game_state.last_gap_angle = obstacles[-1].gap_angle
                else:
                    obstacles.append(AsteroidSwarm(game_state.difficulty_multiplier))
                spawn_timer = 0
                score += 1

            for obs in obstacles[:]:
                obs.update()
                if obs.check_collision(player.angle):
                    game_over = True
                    px, py = player.get_tip_position(game_state.camera_angle)
                    for _ in range(50):
                        particles.append(Particle(px, py, (255, 255, 255)))
                if obs.radius < 0:
                    obstacles.remove(obs)

        for p in particles[:]:
            p.update()
            if p.life <= 0:
                particles.remove(p)

        bg_color = get_level_color(game_state.level)
        screen.fill(bg_color)
        
        # --- DRAWING ORDER (Painter's Algorithm) ---
        # 1. Background Geometry
        draw_metatrons_cube_3d(screen, game_state.camera_angle, bg_color)
        
        # 2. The Torus (Drawn sequentially, creating the glitch seam)
        torus.draw(screen, game_state.camera_angle)
        
        # 3. Gameplay Elements (Always on top)
        for p in particles:
            p.draw(screen)

        for obs in obstacles:
            obs.draw(screen, game_state.camera_angle)
        
        if not game_over:
            player.draw(screen, game_state.camera_angle)

        ui_color = get_rainbow_color()
        score_text = font.render(f"SCORE: {score}", True, ui_color)
        screen.blit(score_text, (WIDTH//2 - score_text.get_width()//2, 20))

        if game_state.level == 2 and not game_over:
            level_text = font.render("⚠ ASTEROID FIELD ⚠", True, (255, 50, 50))
            screen.blit(level_text, (WIDTH//2 - level_text.get_width()//2, 60))

        if game_over:
            over_text = big_font.render("FRACTURED", True, (255, 50, 50))
            restart_text = font.render("PRESS SPACE TO REBOOT", True, (200, 200, 200))
            screen.blit(over_text, over_text.get_rect(center=(WIDTH//2, HEIGHT//2 - 20)))
            screen.blit(restart_text, restart_text.get_rect(center=(WIDTH//2, HEIGHT//2 + 40)))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()