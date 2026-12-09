import pygame
import math
import random
import colorsys

# --- Constants ---
WIDTH, HEIGHT = 1000, 800
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
BASE_PLAYER_DIST = 50 

# --- Setup ---
pygame.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V11 - 14D Manifold")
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
        saturation = 0.6
    else:
        hue = (time_val % 0.15) 
        saturation = 0.8
    r, g, b = colorsys.hsv_to_rgb(hue, saturation, 0.15) 
    return (int(r*255), int(g*255), int(b*255))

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

# --- NEW: Manifold Torus (Geometric Wireframe) ---
class ManifoldTorus:
    def __init__(self):
        # We pre-calculate ellipse shapes to save performance, 
        # but we rotate them in real-time.
        pass

    def draw_ellipse_ring(self, surface, radius_x, radius_y, count, rotation_speed, color, camera_angle):
        # Calculate dynamic rotation
        global_rot = (pygame.time.get_ticks() * 0.001 * rotation_speed) + math.radians(camera_angle * 0.5)
        
        # We draw 'count' number of ellipses rotated around the center
        for i in range(count):
            angle = (math.pi * 2 * i) / count + global_rot
            
            # To draw a rotated ellipse in Pygame without heavy lag, 
            # we manually calculate points.
            points = []
            steps = 20 # Resolution of each ellipse (lower = faster)
            
            # Rotation Matrix Precalc
            cos_a = math.cos(angle)
            sin_a = math.sin(angle)
            
            for j in range(steps):
                t = (math.pi * 2 * j) / steps
                # Original unrotated ellipse point
                ex = math.cos(t) * radius_x
                ey = math.sin(t) * radius_y
                
                # Apply Rotation
                rx = ex * cos_a - ey * sin_a
                ry = ex * sin_a + ey * cos_a
                
                # Shift to Center
                points.append((CENTER[0] + rx, CENTER[1] + ry))
            
            # Draw the loop
            pygame.draw.lines(surface, color, True, points, 1)

    def draw(self, surface, camera_angle):
        # We draw 3 Layers to create the "Manifold" depth
        
        # 1. Outer Shell (Slow, Large) - The "Event Horizon"
        # Pulsing width to simulate cascading
        pulse = 100 + math.sin(pygame.time.get_ticks() * 0.002) * 50
        self.draw_ellipse_ring(surface, 
                               radius_x=600, radius_y=150 + pulse, 
                               count=12, rotation_speed=0.2, 
                               color=(40, 40, 60), camera_angle=camera_angle)

        # 2. Middle Mesh (The dense geometry)
        # Higher count creates the "Spirograph" look
        self.draw_ellipse_ring(surface, 
                               radius_x=500, radius_y=100, 
                               count=24, rotation_speed=-0.3, 
                               color=(60, 100, 80), camera_angle=camera_angle)
        
        # 3. Inner Flux (Fast, Bright)
        self.draw_ellipse_ring(surface, 
                               radius_x=400, radius_y=50, 
                               count=8, rotation_speed=0.5, 
                               color=(100, 80, 100), camera_angle=camera_angle)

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

def draw_metatrons_cube(surface, camera_angle, bg_color):
    line_r = min(255, bg_color[0] + 30)
    line_g = min(255, bg_color[1] + 30)
    line_b = min(255, bg_color[2] + 30)
    grid_color = (line_r, line_g, line_b)
    
    nodes = []
    nodes.append(CENTER)
    pulse = 100 + math.sin(pygame.time.get_ticks() * 0.002) * 10
    
    for i in range(0, 360, 60):
        rad = math.radians(i + camera_angle) 
        x = CENTER[0] + math.cos(rad) * pulse
        y = CENTER[1] + math.sin(rad) * pulse
        nodes.append((x, y))
        
    for i in range(0, 360, 60):
        rad = math.radians(i + camera_angle) 
        x = CENTER[0] + math.cos(rad) * (pulse * 2) 
        y = CENTER[1] + math.sin(rad) * (pulse * 2)
        nodes.append((x, y))
        
    for i, start_node in enumerate(nodes):
        for j, end_node in enumerate(nodes):
            dist = math.hypot(start_node[0]-end_node[0], start_node[1]-end_node[1])
            if dist < pulse * 2.1 and i < j: 
                pygame.draw.line(surface, grid_color, start_node, end_node, 1)

    for node in nodes:
        pygame.draw.circle(surface, grid_color, (int(node[0]), int(node[1])), int(pulse/2), 1)

def main():
    player = Player()
    obstacles = [] 
    particles = [] 
    game_state = GameState()
    
    # Initialize the Manifold
    manifold = ManifoldTorus()
    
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

        # --- DRAWING ---
        bg_color = get_level_color(game_state.level)
        screen.fill(bg_color)
        
        # 1. Metatron's Cube
        draw_metatrons_cube(screen, game_state.camera_angle, bg_color)
        
        # 2. THE MANIFOLD TORUS
        # We draw this semi-transparently so it feels like a hologram
        manifold.draw(screen, game_state.camera_angle)
        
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