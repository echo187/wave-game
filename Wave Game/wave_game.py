import pygame
import math
import random

# --- Constants ---
WIDTH, HEIGHT = 800, 600
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
PLAYER_DIST = 50  # How far the player is from the center
PLAYER_SPEED = 5  # Rotation speed

# Colors (Neon Palette)
BLACK = (0, 0, 0)
NEON_CYAN = (0, 255, 255)
NEON_PINK = (255, 20, 147)
WHITE = (255, 255, 255)

# --- Setup ---
pygame.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave")
clock = pygame.time.Clock()

class Player:
    def __init__(self):
        self.angle = 0  # Degrees

    def update(self, direction):
        self.angle += direction * PLAYER_SPEED
        self.angle %= 360  # Keep angle between 0-360

    def draw(self, surface):
        # Convert polar coordinates (angle/distance) to Cartesian (x/y)
        rad_angle = math.radians(self.angle)
        
        # Player is a triangle pointing outward
        tip_x = CENTER[0] + math.cos(rad_angle) * PLAYER_DIST
        tip_y = CENTER[1] + math.sin(rad_angle) * PLAYER_DIST
        
        # Calculate back points of the triangle to make it look like an arrow
        left_angle = rad_angle + 2.5 # Offset for width
        right_angle = rad_angle - 2.5
        
        left_x = CENTER[0] + math.cos(left_angle) * (PLAYER_DIST - 10)
        left_y = CENTER[1] + math.sin(left_angle) * (PLAYER_DIST - 10)
        
        right_x = CENTER[0] + math.cos(right_angle) * (PLAYER_DIST - 10)
        right_y = CENTER[1] + math.sin(right_angle) * (PLAYER_DIST - 10)

        pygame.draw.polygon(surface, NEON_CYAN, [(tip_x, tip_y), (left_x, left_y), (right_x, right_y)])

    def get_hitbox_angle(self):
        return self.angle

class WaveWall:
    def __init__(self):
        self.radius = 600  # Start far outside screen
        self.speed = 4
        self.gap_size = 60  # Size of the safe opening in degrees
        self.gap_angle = random.randint(0, 360) # Location of the opening
        
        # Wave Visuals
        self.frequency = random.randint(4, 12) # How many "wiggles" in the wave
        self.amplitude = random.randint(5, 15) # How deep the wiggles are
        self.color = random.choice([NEON_PINK, (50, 205, 50), (255, 69, 0)])

    def update(self):
        self.radius -= self.speed

    def draw(self, surface):
        points = []
        # We draw the circle segment by segment to create the wave effect
        # We skip the angles that are inside the "Gap"
        for angle in range(0, 360, 2):
            # Check if this angle is inside the safe gap
            # Logic handles wrapping around 0/360 degrees
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2:
                continue # Don't draw here (this is the gap)

            # --- THE WAVE MATH ---
            # Standard Circle: x = cos(a) * r, y = sin(a) * r
            # Wave Circle: r changes based on sine of angle
            rad = math.radians(angle)
            wave_offset = math.sin(rad * self.frequency) * self.amplitude
            current_radius = self.radius + wave_offset

            x = CENTER[0] + math.cos(rad) * current_radius
            y = CENTER[1] + math.sin(rad) * current_radius
            points.append((x, y))

        # Only draw if we have points (avoids crashing when wall is tiny)
        if len(points) > 1:
            # draw.lines joins the dots. False means don't close the loop (because of the gap)
            for i in range(len(points) - 1):
                # We draw segment by segment to handle the discontinuity of the gap visually
                # A simple distance check prevents drawing a line across the gap
                p1 = points[i]
                p2 = points[i+1]
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) < 50: 
                    pygame.draw.line(surface, self.color, p1, p2, 3)

    def check_collision(self, player_angle):
        # Check if the wall has reached the player's distance
        # We use a range (radius - 10 to radius + 10) to detect the crossover
        if abs(self.radius - PLAYER_DIST) < self.speed:
            # Calculate difference between player angle and gap angle
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            
            # If player is NOT inside the gap size, they die
            if abs(angle_diff) > self.gap_size // 2:
                return True
        return False

# --- Main Game Loop ---
def main():
    player = Player()
    walls = []
    score = 0
    font = pygame.font.SysFont("arial", 30)
    running = True
    game_over = False

    spawn_timer = 0

    while running:
        # 1. Event Handling
        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                running = False
            if event.type == pygame.KEYDOWN and game_over:
                if event.key == pygame.K_SPACE:
                    main() # Restart
                    return

        # 2. Logic
        if not game_over:
            keys = pygame.key.get_pressed()
            direction = 0
            if keys[pygame.K_LEFT] or keys[pygame.K_a]:
                direction = -1
            if keys[pygame.K_RIGHT] or keys[pygame.K_d]:
                direction = 1
            
            player.update(direction)

            # Spawn walls logic
            spawn_timer += 1
            if spawn_timer > 90: # Spawn a new wall every 90 frames
                walls.append(WaveWall())
                spawn_timer = 0
                score += 1

            # Update walls and check collision
            for wall in walls[:]:
                wall.update()
                if wall.check_collision(player.angle):
                    game_over = True
                if wall.radius < 0:
                    walls.remove(wall)

        # 3. Drawing
        screen.fill(BLACK)
        
        # Draw central pivot
        pygame.draw.circle(screen, WHITE, CENTER, 5) 

        # Draw entities
        for wall in walls:
            wall.draw(screen)
        
        player.draw(screen)

        # UI
        score_text = font.render(f"Score: {score}", True, WHITE)
        screen.blit(score_text, (10, 10))

        if game_over:
            over_text = font.render("GAME OVER - Press SPACE", True, NEON_PINK)
            # Center the text
            text_rect = over_text.get_rect(center=(WIDTH//2, HEIGHT//2))
            screen.blit(over_text, text_rect)

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()