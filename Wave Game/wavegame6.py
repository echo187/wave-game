import pygame
import math
import random
import colorsys

# --- Constants ---
WIDTH, HEIGHT = 800, 600
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
BASE_PLAYER_DIST = 50 

# --- Setup ---
pygame.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V8 - Neon Flow")
clock = pygame.time.Clock()

# --- Helper Functions ---
def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def get_background_color():
    hue = (pygame.time.get_ticks() / 5000) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 0.6, 0.15) 
    return (int(r*255), int(g*255), int(b*255))

def draw_sierpinski(surface, x, y, size, angle, color, depth):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)

    if depth == 0:
        pygame.draw.polygon(surface, color, [p1, p2, p3], 1)
        # Fill with low opacity for "body"
        s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
        fill_color = (*color, 50)
        pygame.draw.polygon(s, fill_color, [p1, p2, p3])
        surface.blit(s, (0,0))
    else:
        new_size = size / 2
        draw_sierpinski(surface, x + math.cos(rad) * new_size, y + math.sin(rad) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 2.094) * new_size, y + math.sin(rad + 2.094) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 4.188) * new_size, y + math.sin(rad + 4.188) * new_size, new_size, angle, color, depth - 1)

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
        # Track the last gap to create "tunnels"
        self.last_gap_angle = 0 

    def update(self):
        self.camera_angle += self.rotation_speed
        self.difficulty_multiplier += 0.0005 
        if self.difficulty_multiplier > 3.5:
            self.difficulty_multiplier = 3.5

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
        self.radius = 850 # Start further out
        self.speed = 4 * difficulty
        self.gap_size = max(30, 70 - (difficulty * 5))
        
        # --- SNAKE LOGIC ---
        # Instead of random 0-360, we deviate from the last wall
        # This creates a "tunnel" feeling
        deviation = random.randint(-60, 60)
        self.gap_angle = (last_gap_angle + deviation) % 360
        
        self.frequency = random.choice([3, 5, 8, 13]) 
        self.amplitude = random.randint(15, 30) 
        self.phase = 0 
        self.phase_speed = random.choice([-0.05, 0.05]) # Slower phase for smoother look
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.phase += self.phase_speed 

    def draw(self, surface, camera_angle):
        points = []
        
        # Base color
        base_c = get_rainbow_color(self.color_offset)
        # Darker outline color
        dark_c = (max(0, base_c[0]-100), max(0, base_c[1]-100), max(0, base_c[2]-100))
        
        step = 3 # Optimization: step 3 is smoother for lines than 2
        for angle in range(0, 360, step):
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2:
                continue 

            visual_angle = angle + camera_angle
            rad = math.radians(visual_angle)
            
            # --- TIDAL FORCE VARIABLE ---
            # As wall gets closer (radius < 200), amplitude increases
            # This makes it feel like the wave is "crashing" on you
            proximity_mult = 1.0
            if self.radius < 300:
                proximity_mult = 1 + ((300 - self.radius) / 300)
            
            wave_offset = math.sin((math.radians(angle) * self.frequency) + self.phase) * (self.amplitude * proximity_mult)
            current_radius = self.radius + wave_offset

            x = CENTER[0] + math.cos(rad) * current_radius
            y = CENTER[1] + math.sin(rad) * current_radius
            points.append((x, y))

        # --- MULTI-LAYER DRAWING FOR DIMENSION ---
        if len(points) > 1:
            # We break the drawing into segments to handle the gap correctly
            # (If we just draw one line, it might connect across the gap)
            
            # Simple grouping to draw continuous lines
            segment = []
            for i in range(len(points) - 1):
                p1 = points[i]
                p2 = points[i+1]
                
                # If distance is too big, it's a gap jump
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) > 50:
                    self.draw_segment(surface, segment, base_c, dark_c)
                    segment = []
                else:
                    segment.append(p1)
                    if i == len(points) - 2: # Last point
                        segment.append(p2)
                        self.draw_segment(surface, segment, base_c, dark_c)

    def draw_segment(self, surface, points, base_c, dark_c):
        if len(points) < 2: return
        
        # 1. Thick dark outline (Glow/Shadow)
        pygame.draw.lines(surface, dark_c, False, points, 9)
        
        # 2. Main Body
        pygame.draw.lines(surface, base_c, False, points, 5)
        
        # 3. White Core (Hot center)
        pygame.draw.lines(surface, (255, 255, 255), False, points, 2)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed:
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) > self.gap_size // 2:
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
    walls = []
    particles = [] 
    game_state = GameState()
    
    score = 0
    font = pygame.font.SysFont("consolas", 30, bold=True)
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
            game_state.update()

            particle_timer += 1
            if particle_timer > 2: 
                px, py = player.get_tip_position(game_state.camera_angle)
                particles.append(Particle(px, py, get_rainbow_color(0.5)))
                particle_timer = 0

            spawn_timer += 1
            spawn_threshold = max(20, 80 / game_state.difficulty_multiplier)
            if spawn_timer > spawn_threshold:
                # PASS THE LAST GAP ANGLE TO THE NEW WALL
                walls.append(WaveWall(game_state.difficulty_multiplier, game_state.last_gap_angle))
                # Update the state with the new wall's angle so the NEXT one can follow it
                game_state.last_gap_angle = walls[-1].gap_angle
                
                spawn_timer = 0
                score += 1

            for wall in walls[:]:
                wall.update()
                if wall.check_collision(player.angle):
                    game_over = True
                    px, py = player.get_tip_position(game_state.camera_angle)
                    for _ in range(50):
                        particles.append(Particle(px, py, (255, 255, 255)))
                if wall.radius < 0:
                    walls.remove(wall)

        for p in particles[:]:
            p.update()
            if p.life <= 0:
                particles.remove(p)

        # --- DRAWING ---
        bg_color = get_background_color()
        screen.fill(bg_color)
        
        draw_metatrons_cube(screen, game_state.camera_angle, bg_color)
        
        for p in particles:
            p.draw(screen)

        for wall in walls:
            wall.draw(screen, game_state.camera_angle)
        
        if not game_over:
            player.draw(screen, game_state.camera_angle)

        ui_color = get_rainbow_color()
        score_text = font.render(f"{score}", True, ui_color)
        screen.blit(score_text, (WIDTH//2 - score_text.get_width()//2, 20))

        if game_over:
            over_text = font.render("GEOMETRY FRACTURED", True, (255, 50, 50))
            restart_text = font.render("PRESS SPACE TO REALIGN", True, (200, 200, 200))
            
            screen.blit(over_text, over_text.get_rect(center=(WIDTH//2, HEIGHT//2 - 20)))
            screen.blit(restart_text, restart_text.get_rect(center=(WIDTH//2, HEIGHT//2 + 20)))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()