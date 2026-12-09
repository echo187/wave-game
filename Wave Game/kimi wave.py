import pygame
import math
import random
import colorsys
import os
import array

# --- Constants ---
WIDTH, HEIGHT = 1000, 800
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
FOV = 800 

# --- Setup ---
pygame.init()
# Increased buffer size for better audio stability
pygame.mixer.init(frequency=44100, size=-16, channels=2, buffer=2048)
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V37 - Fixed Build")
clock = pygame.time.Clock()

# Font caching for performance
FONT_MAIN = pygame.font.SysFont("consolas", 24)
FONT_POWERUP = pygame.font.SysFont("arial", 20, bold=True)

# ==========================================
#               AUDIO ENGINE
# ==========================================
if os.path.exists("music.mp3"):
    try:
        pygame.mixer.music.load("music.mp3")
        pygame.mixer.music.set_volume(0.5)
        pygame.mixer.music.play(-1)
    except:
        print("Could not load music.mp3, continuing without music")

def generate_noise(duration):
    sample_rate = 44100
    n_samples = int(sample_rate * duration)
    # Use array for more efficient random generation
    buf = array.array('h', [random.randint(-32768, 32767) for _ in range(n_samples)])
    return pygame.mixer.Sound(buffer=buf)

def generate_tone(freq, duration):
    sample_rate = 44100
    n_samples = int(sample_rate * duration)
    buf = array.array('h', [0] * n_samples)
    period = int(sample_rate / freq)
    amp = 10000
    for i in range(n_samples):
        val = amp if (i % period) < (period // 2) else -amp
        buf[i] = val
    return pygame.mixer.Sound(buffer=buf)

SOUNDS = {
    'shoot': generate_tone(880, 0.1),
    'boom': generate_noise(0.4),
    'break': generate_noise(0.1),
    'powerup': generate_tone(1500, 0.2),
    'level_up': generate_tone(2000, 0.5),
    'crash': generate_noise(0.8)
}

# ==========================================
#               VISUAL TOOLS
# ==========================================

def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def draw_neon_line(surf, color, start, end, width=2):
    """Draws a line with glow effect using a darker shadow"""
    # Fix: Use darker color instead of alpha (which doesn't work on main surface)
    dark_color = (max(0, color[0]//3), max(0, color[1]//3), max(0, color[2]//3))
    pygame.draw.line(surf, dark_color, start, end, width+4)
    pygame.draw.line(surf, color, start, end, width)

def draw_sierpinski(surface, x, y, size, angle, color, depth):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)
    
    if depth == 0:
        pygame.draw.polygon(surface, color, [p1, p2, p3], 2)
        # Glow fill
        s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
        pygame.draw.polygon(s, (*color, 30), [p1, p2, p3])
        surface.blit(s, (0,0))
    else:
        new_size = size / 2
        draw_sierpinski(surface, x + math.cos(rad) * new_size, y + math.sin(rad) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 2.094) * new_size, y + math.sin(rad + 2.094) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 4.188) * new_size, y + math.sin(rad + 4.188) * new_size, new_size, angle, color, depth - 1)

def draw_lightning(surface, p1, p2, color):
    dist = math.hypot(p1[0]-p2[0], p1[1]-p2[1])
    if dist < 15:
        pygame.draw.line(surface, color, p1, p2, 1)
        return
    mid_x, mid_y = (p1[0]+p2[0])/2, (p1[1]+p2[1])/2
    jitter = random.randint(-8, 8)
    draw_lightning(surface, p1, (mid_x+jitter, mid_y+jitter), color)
    draw_lightning(surface, (mid_x+jitter, mid_y+jitter), p2, color)

def rotate_x(x, y, z, angle): 
    c, s = math.cos(angle), math.sin(angle)
    return x, y * c - z * s, y * s + z * c

def project_3d(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: return None
    scale = FOV / z_depth
    return (int(CENTER[0] + x * scale), int(CENTER[1] + y * scale))

# ==========================================
#               GAME CLASSES
# ==========================================

class Player:
    def __init__(self):
        self.x, self.y = CENTER[0], CENTER[1]
        self.angle = 270
        self.vel_x, self.vel_y = 0, 0
        self.speed = 0.5
        self.friction = 0.95
        self.shield_hp = 3
        self.weapon_level = 1
        self.invuln = 0

    def update(self, keys):
        if self.invuln > 0: self.invuln -= 1
        # Rotation
        if keys[pygame.K_a] or keys[pygame.K_LEFT]: self.angle -= 5
        if keys[pygame.K_d] or keys[pygame.K_RIGHT]: self.angle += 5
        # Thrust
        rad = math.radians(self.angle)
        if keys[pygame.K_w] or keys[pygame.K_UP]:
            self.vel_x += math.cos(rad) * self.speed
            self.vel_y += math.sin(rad) * self.speed
        if keys[pygame.K_s] or keys[pygame.K_DOWN]:
            self.vel_x -= math.cos(rad) * (self.speed * 0.5)
            self.vel_y -= math.sin(rad) * (self.speed * 0.5)
            
        self.x += self.vel_x
        self.y += self.vel_y
        self.vel_x *= self.friction
        self.vel_y *= self.friction
        
        # Screen Wrap
        if self.x < 0: self.x = WIDTH
        if self.x > WIDTH: self.x = 0
        if self.y < 0: self.y = HEIGHT
        if self.y > HEIGHT: self.y = 0

    def draw(self, surf):
        # Improved invulnerability effect
        if self.invuln > 0 and (pygame.time.get_ticks() // 80) % 3 == 0:
            return
        
        # Draw TRIFORCE
        col = (0, 255, 255) if self.weapon_level == 1 else (255, 100, 255)
        if self.weapon_level >= 3: col = (255, 255, 0)
        draw_sierpinski(surf, self.x, self.y, 25, self.angle, col, 2)
        
        # Draw Shield Arc
        if self.shield_hp > 0:
            scol = (0, 100 + self.shield_hp*50, 255)
            pts = []
            for i in range(-45, 46, 10):
                r = math.radians(self.angle + i)
                pts.append((self.x + math.cos(r)*40, self.y + math.sin(r)*40))
            if len(pts) > 1:
                pygame.draw.lines(surf, scol, False, pts, max(2, self.shield_hp))

class Projectile:
    def __init__(self, x, y, angle, p_type="normal"):
        self.x, self.y = x, y
        rad = math.radians(angle)
        speed = 18 if p_type == "normal" else 22
        self.vx = math.cos(rad) * speed
        self.vy = math.sin(rad) * speed
        self.life = 50
        self.type = p_type
        
    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1
        
    def draw(self, surf):
        col = (255, 255, 100)
        if self.type == "spread": col = (255, 100, 255)
        if self.type == "hyper": col = (100, 255, 100)
        if self.type == "hyper":
            draw_neon_line(surf, col, (self.x, self.y), (self.x - self.vx, self.y - self.vy), 4)
        else:
            pygame.draw.circle(surf, col, (int(self.x), int(self.y)), 4)

# --- ENEMIES ---

class WaveWall:
    def __init__(self, tx, ty):
        self.x, self.y = tx, ty
        self.radius = 900
        self.speed = 4
        self.active = True
        # Create continuous segments
        self.segments = []
        for i in range(0, 360, 5): 
            self.segments.append({'angle': i, 'active': True})
        self.phase = random.random() * 6.28

    def update(self):
        self.radius -= self.speed
        # Fix: Deactivate when wall collapses completely
        if self.radius < 30: 
            self.active = False
        # Check if all segments are destroyed
        if all(not s['active'] for s in self.segments):
            self.active = False

    def draw(self, surf):
        points = []
        c = (255, 50, 50)
        t = pygame.time.get_ticks() * 0.01
        
        # Pre-calculate points to draw lines
        for s in self.segments:
            if not s['active']: continue  # Skip inactive segments
            rad = math.radians(s['angle'])
            # Wavy effect
            wave = math.sin(rad * 8 + self.phase + t) * 10
            px = self.x + math.cos(rad) * (self.radius + wave)
            py = self.y + math.sin(rad) * (self.radius + wave)
            points.append((px, py, s['active']))
            
        # Connect the dots
        for i in range(len(points)):
            p1 = points[i]
            p2 = points[(i+1) % len(points)]
            if p1[2] and p2[2]:
                draw_neon_line(surf, c, (p1[0], p1[1]), (p2[0], p2[1]), 3)

    def check_hit(self, bx, by):
        dist = math.hypot(bx-self.x, by-self.y)
        if abs(dist - self.radius) < 30:
            ang = math.degrees(math.atan2(by-self.y, bx-self.x))
            for i, s in enumerate(self.segments):
                if s['active']:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 8:
                        s['active'] = False
                        # Fix: Actually break neighbor segments to widen gap
                        if i > 0:
                            self.segments[i-1]['active'] = False
                        if i < len(self.segments) - 1:
                            self.segments[i+1]['active'] = False
                        return True
        return False
    
    def check_col(self, px, py):
        dist = math.hypot(px-self.x, py-self.y)
        if abs(dist - self.radius) < 20:
            ang = math.degrees(math.atan2(py-self.y, px-self.x))
            for s in self.segments:
                if s['active']:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 8: return True
        return False

class TriangleChaser:
    def __init__(self, tx, ty):
        angle = random.uniform(0, 6.28)
        self.x = tx + math.cos(angle) * 800
        self.y = ty + math.sin(angle) * 800
        self.active = True
        self.angle = 0
    
    def update(self, px, py):
        aim = math.atan2(py - self.y, px - self.x)
        self.x += math.cos(aim) * 4
        self.y += math.sin(aim) * 4
        self.angle += 5
        
    def draw(self, surf):
        draw_sierpinski(surf, self.x, self.y, 30, self.angle, (255, 50, 50), 1)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < 30:
            self.active = False
            return True
        return False

    def check_col(self, px, py):
        return math.hypot(px-self.x, py-self.y) < 30

class MerkabaMine:
    def __init__(self, tx, ty):
        angle = random.uniform(0, 6.28)
        self.x = tx + math.cos(angle) * 800
        self.y = ty + math.sin(angle) * 800
        self.active = True
        self.angle = 0
        self.generation = 0 

    def update(self, px, py):
        aim = math.atan2(py - self.y, px - self.x)
        spd = 5 if self.generation == 1 else 2
        self.x += math.cos(aim) * spd
        self.y += math.sin(aim) * spd
        self.angle += 3

    def draw(self, surf):
        r = 30 if self.generation == 0 else 15
        draw_sierpinski(surf, self.x, self.y, r, self.angle, (255, 100, 255), 1)
        draw_sierpinski(surf, self.x, self.y, r, self.angle + 180, (100, 255, 255), 1)

    def check_hit(self, bx, by):
        # Fix: Use correct radius based on generation
        hit_radius = 30 if self.generation == 0 else 15
        if math.hypot(bx-self.x, by-self.y) < hit_radius:
            self.active = False
            return True
        return False

    def check_col(self, px, py):
        # Fix: Use correct collision radius
        col_radius = 30 if self.generation == 0 else 20  # Slightly larger than hit radius
        return math.hypot(px-self.x, py-self.y) < col_radius

class Boss:
    def __init__(self, level):
        self.hp = 200 + (level*50)
        self.max_hp = self.hp
        self.x, self.y = WIDTH//2, -200
        self.active = True
        self.angle = 0
        self.state = "enter"
        self.radius = 120
        
    def update(self, px, py):
        if self.state == "enter":
            self.y += 2
            if self.y > 150: self.state = "fight"
        else:
            self.angle += 1
            # Hover movement
            self.x += math.sin(pygame.time.get_ticks() * 0.001) * 3
            
    def draw(self, surf):
        # Draw Dodecahedron (Approx)
        pts = []
        for i in range(0, 360, 36): # 10 sides
            r = math.radians(i + self.angle)
            pts.append((self.x + math.cos(r)*self.radius, self.y + math.sin(r)*self.radius))
        
        col = (255, int(255 * (self.hp/self.max_hp)), 0)
        pygame.draw.polygon(surf, col, pts, 4)
        
        # Inner Geometry
        draw_sierpinski(surf, self.x, self.y, 60, -self.angle, (255, 255, 255), 1)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < self.radius:
            self.hp -= 2
            if self.hp <= 0: self.active = False
            return True
        return False
    
    def check_col(self, px, py):
        return math.hypot(px-self.x, py-self.y) < self.radius

class ElectricCoil:
    def __init__(self):
        self.nodes = []
        # Precompute a sphere of points
        for i in range(40):
            phi = math.acos(1 - 2 * (i + 0.5) / 40)
            theta = math.pi * (1 + 5**0.5) * i
            x = 300 * math.cos(theta) * math.sin(phi)
            y = 300 * math.sin(theta) * math.sin(phi)
            z = 300 * math.cos(phi)
            self.nodes.append((x, y, z))

    def draw(self, surf, t):
        rot = t * 0.0005
        projected = []
        
        for x, y, z in self.nodes:
            rx, ry, rz = rotate_x(x, y, z, rot)
            pos = project_3d(rx, ry, rz)
            if pos: projected.append(pos)
            
        # Optimized: Draw electric arcs between close nodes
        # Reduced from O(n^2) with distance check to fixed connections
        for i in range(len(projected)):
            for j in range(i + 1, min(i+4, len(projected))):  # Only check next 3
                p1 = projected[i]
                p2 = projected[(i+j)%len(projected)]
                dist = math.hypot(p1[0]-p2[0], p1[1]-p2[1])
                if dist < 80:
                    if random.random() < 0.05:
                        draw_lightning(surf, p1, p2, (0, 100, 255))
                    elif random.random() < 0.2:
                        pygame.draw.line(surf, (0, 50, 100), p1, p2, 1)

class PowerUp:
    def __init__(self, t, x, y):
        self.type = t
        self.x, self.y = x, y
        self.active = True
        self.timer = 0
        
    def draw(self, s):
        self.timer += 0.1
        offset = math.sin(self.timer) * 5
        c = (255, 255, 0) if self.type == "weapon" else (0, 100, 255)
        draw_neon_line(s, c, (self.x-10, self.y+offset), (self.x+10, self.y+offset), 2)
        draw_neon_line(s, c, (self.x, self.y+offset-10), (self.x, self.y+offset+10), 2)
        # Use cached font
        label = "W" if self.type == "weapon" else "S"
        s.blit(FONT_POWERUP.render(label, True, (255,255,255)), (self.x+10, self.y+offset-10))

    def check_collect(self, px, py):
        if math.hypot(px-self.x, py-self.y) < 30: 
            self.active = False
            return True
        return False

class Particle:
    def __init__(self, x, y, col):
        self.x, self.y, self.col = x, y, col
        angle = random.uniform(0, 6.28)
        sp = random.uniform(2, 6)
        self.vx, self.vy = math.cos(angle)*sp, math.sin(angle)*sp
        self.life = 255
        
    def update(self): 
        self.x += self.vx
        self.y += self.vy
        self.life -= 8
        
    def draw(self, s):
        if self.life > 0:
            c = (*self.col, self.life)
            surf = pygame.Surface((4,4), pygame.SRCALPHA)
            pygame.draw.rect(surf, c, (0,0,4,4))
            s.blit(surf, (self.x, self.y))

# ==========================================
#               MAIN LOOP
# ==========================================

def main():
    state = "menu"
    player = Player()
    bullets, enemies, powerups, particles = [], [], [], []
    boss = None
    bg = ElectricCoil()
    
    score, level = 0, 1
    spawn_timer = 0
    running = True

    while running:
        for e in pygame.event.get():
            if e.type == pygame.QUIT: 
                running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                if state != "game":
                    state = "game"
                    player = Player()
                    bullets, enemies, powerups, particles, boss = [], [], [], [], None
                    score, level = 0, 1
                    SOUNDS['level_up'].play()
                else:
                    SOUNDS['shoot'].play()
                    if player.weapon_level == 1:
                        bullets.append(Projectile(player.x, player.y, player.angle))
                    elif player.weapon_level == 2:
                        bullets.append(Projectile(player.x, player.y, player.angle))
                        bullets.append(Projectile(player.x, player.y, player.angle-15, "spread"))
                        bullets.append(Projectile(player.x, player.y, player.angle+15, "spread"))
                    elif player.weapon_level >= 3:
                        bullets.append(Projectile(player.x, player.y, player.angle, "hyper"))
                        bullets.append(Projectile(player.x, player.y, player.angle-5, "hyper"))
                        bullets.append(Projectile(player.x, player.y, player.angle+5, "hyper"))

        if state == "game":
            keys = pygame.key.get_pressed()
            player.update(keys)
            
            # Spawn enemies
            if not boss:
                spawn_timer += 1
                if spawn_timer > max(40, 100 - level*5):
                    spawn_timer = 0
                    
                    roll = random.random()
                    if roll < 0.5: 
                        enemies.append(WaveWall(player.x, player.y))
                    elif roll < 0.8: 
                        enemies.append(TriangleChaser(player.x, player.y))
                    else: 
                        enemies.append(MerkabaMine(player.x, player.y))

                    if random.random() < 0.1:
                        t = "weapon" if random.random() < 0.5 else "shield"
                        powerups.append(PowerUp(t, random.randint(100, WIDTH-100), random.randint(100, HEIGHT-100)))

            # Boss spawn logic
            if score > 0 and score % 800 == 0 and not boss:
                boss = Boss(level)
                enemies.clear() # Clear minions
                SOUNDS['level_up'].play()

            # Updates
            if boss:
                boss.update(player.x, player.y)
                if not boss.active:
                    boss = None
                    score += 1000
                    level += 1
                    SOUNDS['level_up'].play()
                    for _ in range(100): 
                        particles.append(Particle(WIDTH//2, HEIGHT//2, (255,200,0)))
            
            # Update and check bullets
            for b in bullets[:]:
                b.update()
                hit = False
                if boss and boss.check_hit(b.x, b.y): 
                    hit = True
                    SOUNDS['break'].play()
                
                for e in enemies:
                    if e.check_hit(b.x, b.y):
                        hit = True
                        SOUNDS['break'].play()
                        score += 10
                        # MerkabaMine splitting
                        if hasattr(e, 'generation') and e.generation == 0:
                            for _ in range(2): 
                                m = MerkabaMine(e.x, e.y)
                                m.generation = 1
                                enemies.append(m)
                        # Remove enemy if not a WaveWall
                        if not isinstance(e, WaveWall):
                            e.active = False
                        break
                if hit or b.life <= 0: 
                    bullets.remove(b)

            # Update and check enemies
            for e in enemies[:]:
                # Update enemy
                if isinstance(e, (TriangleChaser, MerkabaMine)):
                    e.update(player.x, player.y)
                else:
                    e.update()

                # Remove inactive enemies
                if not e.active:
                    enemies.remove(e)
                    # Only play explosion for non-wavewall enemies when they become inactive
                    if not isinstance(e, WaveWall):
                        SOUNDS['boom'].play()
                        for _ in range(10):
                            particles.append(Particle(e.x, e.y, (255,0,255)))
                    continue
                
                # Check collision with player
                if player.invuln == 0 and e.check_col(player.x, player.y):
                    if player.shield_hp > 0:
                        player.shield_hp -= 1
                        player.invuln = 60
                        SOUNDS['break'].play()
                        # Remove non-wavewall enemies on collision
                        if not isinstance(e, WaveWall):
                            e.active = False
                    else:
                        state = "gameover"
                        SOUNDS['crash'].play()

            # Boss collision
            if boss and player.invuln == 0 and boss.check_col(player.x, player.y):
                state = "gameover"
                SOUNDS['crash'].play()

            # Update powerups
            for p in powerups[:]:
                if p.check_collect(player.x, player.y):
                    SOUNDS['powerup'].play()
                    if p.type == "shield":
                        player.shield_hp = min(5, player.shield_hp + 1)
                    if p.type == "weapon":
                        player.weapon_level = min(3, player.weapon_level + 1)
                    powerups.remove(p)

            # Update particles
            for p in particles[:]: p.update()
            particles = [p for p in particles if p.life > 0]

        # Draw everything
        screen.fill((10, 5, 20))
        bg.draw(screen, pygame.time.get_ticks())
        
        for p in particles: p.draw(screen)
        for pu in powerups: pu.draw(screen)
        for e in enemies: e.draw(screen)
        for b in bullets: b.draw(screen)
        if boss: boss.draw(screen)
        
        if state == "game": 
            player.draw(screen)
            # UI
            screen.blit(FONT_MAIN.render(f"SCORE: {score}", True, (255,255,255)), (20, 20))
            screen.blit(FONT_MAIN.render(f"WEAPON: {player.weapon_level}", True, (255,255,0)), (20, 50))
            screen.blit(FONT_MAIN.render(f"SHIELD: {player.shield_hp}", True, (0,255,255)), (20, 80))

        elif state == "menu":
            title = FONT_MAIN.render("SUPER WAVE - OMNI BUILD", True, (0,255,255))
            screen.blit(title, (CENTER[0]-140, CENTER[1]-50))
            screen.blit(FONT_MAIN.render("PRESS SPACE", True, (255,255,255)), (CENTER[0]-80, CENTER[1]+20))
            screen.blit(FONT_MAIN.render("WASD/ARROWS to move, SPACE to shoot", True, (150,150,150)), (CENTER[0]-180, CENTER[1]+50))

        elif state == "gameover":
            screen.blit(FONT_MAIN.render("GAME OVER", True, (255,50,50)), (CENTER[0]-60, CENTER[1]))
            screen.blit(FONT_MAIN.render(f"Final Score: {score}", True, (255,255,255)), (CENTER[0]-70, CENTER[1]+30))
            screen.blit(FONT_MAIN.render("Press SPACE to restart", True, (200,200,200)), (CENTER[0]-90, CENTER[1]+60))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()