import pygame
import math
import random

# --- Constants ---
WIDTH, HEIGHT = 800, 600
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
BASE_PLAYER_DIST = 50 

# Colors (Neon Palette)
BLACK = (10, 10, 15) # Slightly blueish black
NEON_CYAN = (0, 255, 255)
NEON_PINK = (255, 20, 147)
NEON_GREEN = (50, 205, 50)
NEON_ORANGE = (255, 69, 0)
WHITE = (255, 255, 255)

# --- Setup ---
pygame.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V2")
clock = pygame.time.Clock()

class GameState:
    def __init__(self):
        self.camera_angle = 0
        self.rotation_speed = 0.5 # The world spins slowly
        self.difficulty_multiplier = 1.0

    def update(self):
        self.camera_angle += self.rotation_speed
        self.difficulty_multiplier += 0.0005 # Game gets harder every frame

class Player:
    def __init__(self):
        self.angle = 0  # Position on the circle (Degrees)

    def update(self, direction, focus_mode):
        speed = 5 if not focus_mode else 2 # Slow down if holding SHIFT
        self.angle += direction * speed
        self.angle %= 360 

    def draw(self, surface, camera_angle):
        # We add camera_angle to the player's angle to simulate the world spinning
        visual_angle = (self.angle + camera_angle)
        rad_angle = math.radians(visual_angle)
        
        # Tip of the triangle
        tip_x = CENTER[0] + math.cos(rad_angle) * BASE_PLAYER_DIST
        tip_y = CENTER[1] + math.sin(rad_angle) * BASE_PLAYER_DIST
        
        # Back corners
        left_angle = rad_angle + 2.5 
        right_angle = rad_angle - 2.5
        
        left_x = CENTER[0] + math.cos(left_angle) * (BASE_PLAYER_DIST - 10)
        left_y = CENTER[1] + math.sin(left_angle) * (BASE_PLAYER_DIST - 10)
        
        right_x = CENTER[0] + math.cos(right_angle) * (BASE_PLAYER_DIST - 10)
        right_y = CENTER[1] + math.sin(right_angle) * (BASE_PLAYER_DIST - 10)

        pygame.draw.polygon(surface, NEON_CYAN, [(tip_x, tip_y), (left_x, left_y), (right_x, right_y)])

class WaveWall:
    def __init__(self, difficulty):
        self.radius = 700
        # Speed increases with difficulty
        self.speed = 4 * difficulty
        self.gap_size = max(30, 70 - (difficulty * 5)) # Gaps get smaller
        self.gap_angle = random.randint(0, 360)
        
        self.frequency = random.randint(4, 12)
        self.amplitude = random.randint(5, 15)
        self.color = random.choice([NEON_PINK, NEON_GREEN, NEON_ORANGE])

    def update(self):
        self.radius -= self.speed

    def draw(self, surface, camera_angle):
        points = []
        # Optimization: Only draw points every 3 degrees
        for angle in range(0, 360, 3):
            # Check gap logic
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2:
                continue 

            # Apply camera rotation to the wall drawing
            visual_angle = angle + camera_angle
            rad = math.radians(visual_angle)
            
            # Wave Math
            wave_offset = math.sin(math.radians(angle) * self.frequency) * self.amplitude
            current_radius = self.radius + wave_offset

            x = CENTER[0] + math.cos(rad) * current_radius
            y = CENTER[1] + math.sin(rad) * current_radius
            points.append((x, y))

        if len(points) > 1:
            for i in range(len(points) - 1):
                p1 = points[i]
                p2 = points[i+1]
                # Don't draw lines across the gap
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) < 50: 
                    pygame.draw.line(surface, self.color, p1, p2, 3)

    def check_collision(self, player_angle):
        # Hitbox detection is strictly math-based (unaffected by camera rotation visuals)
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed:
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) > self.gap_size // 2:
                return True
        return False

def main():
    player = Player()
    walls = []
    game_state = GameState()
    
    score = 0
    font = pygame.font.SysFont("consolas", 30) # Changed to monospaced font
    running = True
    game_over = False
    spawn_timer = 0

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
            
            # Input Handling
            direction = 0
            if keys[pygame.K_LEFT] or keys[pygame.K_a]:
                direction = -1
            if keys[pygame.K_RIGHT] or keys[pygame.K_d]:
                direction = 1
            
            # Focus Mode (Shift)
            focus_mode = keys[pygame.K_LSHIFT] or keys[pygame.K_RSHIFT]
            
            player.update(direction, focus_mode)
            game_state.update()

            # Spawn Logic (Spawns faster as difficulty rises)
            spawn_timer += 1
            spawn_threshold = max(20, 90 / game_state.difficulty_multiplier)
            
            if spawn_timer > spawn_threshold:
                walls.append(WaveWall(game_state.difficulty_multiplier))
                spawn_timer = 0
                score += 1

            for wall in walls[:]:
                wall.update()
                if wall.check_collision(player.angle):
                    game_over = True
                if wall.radius < 0:
                    walls.remove(wall)

        # Drawing
        screen.fill(BLACK)
        
        # Draw dynamic center pivot
        pivot_size = 5 + math.sin(pygame.time.get_ticks() * 0.01) * 2 # Pulsing center
        pygame.draw.circle(screen, WHITE, CENTER, pivot_size) 

        # Pass camera_angle to draw methods
        for wall in walls:
            wall.draw(screen, game_state.camera_angle)
        player.draw(screen, game_state.camera_angle)

        # UI
        score_text = font.render(f"SCORE: {score}", True, WHITE)
        screen.blit(score_text, (20, 20))

        if game_over:
            over_text = font.render("CRASHED // PRESS SPACE", True, NEON_PINK)
            text_rect = over_text.get_rect(center=(WIDTH//2, HEIGHT//2))
            screen.blit(over_text, text_rect)

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()