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
pygame.display.set_caption("Super Wave V5 - Deep Color Cycle")
clock = pygame.time.Clock()

# --- Helper Functions ---
def get_rainbow_color(offset=0):
    # Foreground Neon: High Brightness (1.0)
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def get_background_color():
    # Background Fog: Medium Saturation (0.6), LOW Brightness (0.15)
    # Cycles slower (divide by 5000 instead of 2000)
    hue = (pygame.time.get_ticks() / 5000) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 0.6, 0.15) 
    return (int(r*255), int(g*255), int(b*255))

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

    def update(self):
        self.camera_angle += self.rotation_speed
        self.difficulty_multiplier += 0.0005 
        if self.difficulty_multiplier > 3.5:
            self.difficulty_multiplier = 3.5

class Player:
    def __init__(self):
        self.angle = 0 
        self.trail_timer = 0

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
        
        # Player color is slightly offset for contrast
        player_color = get_rainbow_color(0.5) 

        tip_x = CENTER[0] + math.cos(rad_angle) * BASE_PLAYER_DIST
        tip_y = CENTER[1] + math.sin(rad_angle) * BASE_PLAYER_DIST
        
        left_angle = rad_angle + 2.5 
        right_angle = rad_angle - 2.5
        
        left_x = CENTER[0] + math.cos(left_angle) * (BASE_PLAYER_DIST - 10)
        left_y = CENTER[1] + math.sin(left_angle) * (BASE_PLAYER_DIST - 10)
        
        right_x = CENTER[0] + math.cos(right_angle) * (BASE_PLAYER_DIST - 10)
        right_y = CENTER[1] + math.sin(right_angle) * (BASE_PLAYER_DIST - 10)

        pygame.draw.polygon(surface, player_color, [(tip_x, tip_y), (left_x, left_y), (right_x, right_y)])

class WaveWall:
    def __init__(self, difficulty):
        self.radius = 800
        self.speed = 4 * difficulty
        self.gap_size = max(30, 70 - (difficulty * 5))
        self.gap_angle = random.randint(0, 360)
        
        self.frequency = random.randint(4, 12)
        self.amplitude = random.randint(10, 25) 
        self.phase = 0 
        self.phase_speed = random.choice([-0.1, 0.1]) 
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.phase += self.phase_speed 

    def draw(self, surface, camera_angle):
        points = []
        wall_color = get_rainbow_color(self.color_offset)
        
        step = 2
        for angle in range(0, 360, step):
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2:
                continue 

            visual_angle = angle + camera_angle
            rad = math.radians(visual_angle)
            
            wave_offset = math.sin((math.radians(angle) * self.frequency) + self.phase) * self.amplitude
            current_radius = self.radius + wave_offset

            x = CENTER[0] + math.cos(rad) * current_radius
            y = CENTER[1] + math.sin(rad) * current_radius
            points.append((x, y))

        if len(points) > 1:
            for i in range(len(points) - 1):
                p1 = points[i]
                p2 = points[i+1]
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) < 50: 
                    pygame.draw.line(surface, wall_color, p1, p2, 4)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed:
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) > self.gap_size // 2:
                return True
        return False

def draw_background_grid(surface, camera_angle, bg_color):
    # Make grid slightly brighter than the background so it's visible
    grid_r = min(255, bg_color[0] + 30)
    grid_g = min(255, bg_color[1] + 30)
    grid_b = min(255, bg_color[2] + 30)
    grid_color = (grid_r, grid_g, grid_b)

    for i in range(0, 360, 45): 
        rad = math.radians(i + camera_angle)
        end_x = CENTER[0] + math.cos(rad) * 1000
        end_y = CENTER[1] + math.sin(rad) * 1000
        pygame.draw.line(surface, grid_color, CENTER, (end_x, end_y), 2)
    
    pulse = 20 + math.sin(pygame.time.get_ticks() * 0.01) * 5
    hex_points = []
    for i in range(0, 360, 60):
        rad = math.radians(i - camera_angle) 
        x = CENTER[0] + math.cos(rad) * pulse
        y = CENTER[1] + math.sin(rad) * pulse
        hex_points.append((x, y))
    pygame.draw.lines(surface, grid_color, True, hex_points, 2)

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

            # Particles
            particle_timer += 1
            if particle_timer > 2: 
                px, py = player.get_tip_position(game_state.camera_angle)
                particles.append(Particle(px, py, get_rainbow_color(0.5)))
                particle_timer = 0

            # Spawning
            spawn_timer += 1
            spawn_threshold = max(20, 80 / game_state.difficulty_multiplier)
            if spawn_timer > spawn_threshold:
                walls.append(WaveWall(game_state.difficulty_multiplier))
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

        # Update Particles
        for p in particles[:]:
            p.update()
            if p.life <= 0:
                particles.remove(p)

        # --- DRAWING ---
        # 1. Fill Dynamic Background
        bg_color = get_background_color()
        screen.fill(bg_color)
        
        # 2. Draw Grid (Using dynamic color)
        draw_background_grid(screen, game_state.camera_angle, bg_color)
        
        for p in particles:
            p.draw(screen)

        for wall in walls:
            wall.draw(screen, game_state.camera_angle)
        
        if not game_over:
            player.draw(screen, game_state.camera_angle)

        # UI
        ui_color = get_rainbow_color()
        score_text = font.render(f"{score}", True, ui_color)
        screen.blit(score_text, (WIDTH//2 - score_text.get_width()//2, 20))

        if game_over:
            over_text = font.render("CRITICAL FAILURE", True, (255, 50, 50))
            restart_text = font.render("PRESS SPACE TO REBOOT", True, (200, 200, 200))
            
            screen.blit(over_text, over_text.get_rect(center=(WIDTH//2, HEIGHT//2 - 20)))
            screen.blit(restart_text, restart_text.get_rect(center=(WIDTH//2, HEIGHT//2 + 20)))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()