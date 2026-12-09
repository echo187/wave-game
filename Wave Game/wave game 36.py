import pygame
import math
import random
import colorsys
import os

# --- Constants ---
WIDTH, HEIGHT = 1000, 800
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
FOV = 800 

# --- Setup ---
pygame.init()
pygame.mixer.init()
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V36 - Neon Arsenal")
clock = pygame.time.Clock()

# --- Music Loader ---
# To use your own music: Rename your file to 'music.mp3' and put it in the same folder.
if os.path.exists("music.mp3"):
    try:
        pygame.mixer.music.load("music.mp3")
        pygame.mixer.music.set_volume(0.6)
        pygame.mixer.music.play(-1)
    except:
        print("Music file found but could not play.")

# --- SFX Generator (Fallback) ---
# We still use generated sounds for explosions if no wav files exist
def generate_noise(duration):
    return pygame.mixer.Sound(buffer=bytearray([random.randint(0, 255) for _ in range(int(44100 * duration))]))

SOUNDS = {
    'shoot': generate_noise(0.1),
    'boom': generate_noise(0.4),
    'powerup': generate_noise(0.2),
    'break': generate_noise(0.1)
}

# --- Visual Functions ---
def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def draw_neon_line(surf, color, start, end, width=2):
    # Draws a line with a "glow" effect by drawing faint thick lines underneath
    pygame.draw.line(surf, (*color, 50), start, end, width+4) # Glow
    pygame.draw.line(surf, color, start, end, width) # Core

def draw_neon_circle(surf, color, pos, radius, width=2):
    s = pygame.Surface((radius*4, radius*4), pygame.SRCALPHA)
    pygame.draw.circle(s, (*color, 50), (radius*2, radius*2), radius+4, width+4)
    pygame.draw.circle(s, color, (radius*2, radius*2), radius, width)
    surf.blit(s, (pos[0]-radius*2, pos[1]-radius*2))

def rotate_z(x, y, z, angle): c, s = math.cos(angle), math.sin(angle); return x * c - y * s, x * s + y * c, z
def rotate_x(x, y, z, angle): c, s = math.cos(angle), math.sin(angle); return x, y * c - z * s, y * s + z * c
def project_3d(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: return None
    scale = FOV / z_depth
    return (int(CENTER[0] + x * scale), int(CENTER[1] + y * scale))

def draw_sierpinski(surface, x, y, size, angle, color):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)
    pygame.draw.polygon(surface, color, [p1, p2, p3], 2)
    # Glow fill
    s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
    pygame.draw.polygon(s, (*color, 30), [p1, p2, p3])
    surface.blit(s, (0,0))

# --- GAME OBJECTS ---

class Player:
    def __init__(self):
        self.x, self.y = CENTER[0], CENTER[1]
        self.angle = 270
        self.vel_x, self.vel_y = 0, 0
        self.speed = 0.5
        self.friction = 0.96
        self.shield_hp = 3
        self.weapon_level = 1 # 1=Single, 2=Spread, 3=Hyper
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
        
        # Wrap
        if self.x < 0: self.x = WIDTH
        if self.x > WIDTH: self.x = 0
        if self.y < 0: self.y = HEIGHT
        if self.y > HEIGHT: self.y = 0

    def draw(self, surf):
        if self.invuln > 0 and (pygame.time.get_ticks()//100)%2 == 0: return
        
        # Draw Ship
        col = (0, 255, 255) if self.weapon_level == 1 else (255, 100, 255)
        if self.weapon_level == 3: col = (255, 255, 0)
        draw_sierpinski(surf, self.x, self.y, 25, self.angle, col)
        
        # Draw Shield
        if self.shield_hp > 0:
            scol = (0, 100 + self.shield_hp*50, 255)
            draw_neon_circle(surf, scol, (int(self.x), int(self.y)), 40, max(1, self.shield_hp))

class Projectile:
    def __init__(self, x, y, angle, p_type="normal"):
        self.x, self.y = x, y
        rad = math.radians(angle)
        speed = 15 if p_type == "normal" else 20
        self.vx = math.cos(rad) * speed
        self.vy = math.sin(rad) * speed
        self.life = 60
        self.type = p_type
        
    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1
        
    def draw(self, surf):
        col = (255, 255, 100)
        if self.type == "spread": col = (255, 100, 255)
        if self.type == "hyper": col = (100, 255, 100)
        
        # Draw line trail for hyper beam
        if self.type == "hyper":
            draw_neon_line(surf, col, (self.x, self.y), (self.x - self.vx, self.y - self.vy), 4)
        else:
            pygame.draw.circle(surf, col, (int(self.x), int(self.y)), 4)

class WaveWall:
    def __init__(self, tx, ty):
        self.x, self.y = tx, ty
        self.radius = 900
        self.speed = 3
        self.active = True
        # Build segments as a continuous linked list essentially
        self.segments = []
        for i in range(0, 360, 10): 
            self.segments.append({'angle': i, 'hp': 1}) # hp 1 = active, 0 = broken

    def update(self):
        self.radius -= self.speed
        if self.radius < 30: self.active = False # Crushed

    def draw(self, surf):
        points = []
        # Calculate all points first
        for s in self.segments:
            rad = math.radians(s['angle'])
            px = self.x + math.cos(rad) * self.radius
            py = self.y + math.sin(rad) * self.radius
            points.append((px, py, s['hp']))
        
        # Draw lines between active neighbors
        c = (255, 50, 50)
        for i in range(len(points)):
            p1 = points[i]
            p2 = points[(i+1) % len(points)]
            
            # Only draw line if BOTH endpoints are active
            if p1[2] > 0 and p2[2] > 0:
                draw_neon_line(surf, c, (p1[0], p1[1]), (p2[0], p2[1]), 3)

    def check_hit(self, bx, by):
        dist = math.hypot(bx-self.x, by-self.y)
        if abs(dist - self.radius) < 25:
            # Hit the ring radius, now check angle
            ang = math.degrees(math.atan2(by-self.y, bx-self.x))
            for s in self.segments:
                if s['hp'] > 0:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 8: # Hit this segment
                        s['hp'] = 0
                        # Break neighbors to make gap wide enough to fly through
                        return True
        return False
    
    def check_col(self, px, py):
        dist = math.hypot(px-self.x, py-self.y)
        if abs(dist - self.radius) < 20:
            ang = math.degrees(math.atan2(py-self.y, px-self.x))
            for s in self.segments:
                if s['hp'] > 0:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 8: return True
        return False

class Boss:
    def __init__(self):
        self.hp = 200
        self.max_hp = 200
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
            self.x += math.sin(pygame.time.get_ticks() * 0.001) * 2
            
    def draw(self, surf):
        # Draw Geometric Shield (Rotating Square)
        pts = []
        for i in range(0, 360, 90):
            r = math.radians(i + self.angle)
            pts.append((self.x + math.cos(r)*self.radius, self.y + math.sin(r)*self.radius))
        
        col = (255, int(255 * (self.hp/self.max_hp)), 0)
        pygame.draw.polygon(surf, col, pts, 4)
        
        # Draw Core
        draw_neon_circle(surf, (255, 255, 255), (int(self.x), int(self.y)), 40)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < self.radius:
            self.hp -= 2
            if self.hp <= 0: self.active = False
            return True
        return False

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
        draw_neon_circle(s, c, (int(self.x), int(self.y + offset)), 20)
        
        # Text Label
        font = pygame.font.SysFont("arial", 20, bold=True)
        label = "W" if self.type == "weapon" else "S"
        txt = font.render(label, True, (0, 0, 0))
        s.blit(txt, (self.x - 8, self.y + offset - 10))

    def check_collect(self, px, py):
        if math.hypot(px-self.x, py-self.y) < 30: self.active = False; return True
        return False

class Particle:
    def __init__(self, x, y, col):
        self.x, self.y, self.col = x, y, col
        angle = random.uniform(0, 6.28)
        sp = random.uniform(2, 6)
        self.vx, self.vy = math.cos(angle)*sp, math.sin(angle)*sp
        self.life = 255
    def update(self): self.x += self.vx; self.y += self.vy; self.life -= 10
    def draw(self, s):
        if self.life > 0:
            c = (*self.col, self.life)
            surf = pygame.Surface((4,4), pygame.SRCALPHA)
            pygame.draw.rect(surf, c, (0,0,4,4))
            s.blit(surf, (self.x, self.y))

# --- BACKGROUND GRID ---
class Background:
    def draw(self, surf, t):
        # Rodin Coil / Torus Effect
        cx, cy = WIDTH//2, HEIGHT//2
        rot = t * 0.0005
        
        # Draw swirling neon lines
        for i in range(12):
            angle = (i / 12) * 6.28 + rot
            # Calculate a 3D-ish curve
            points = []
            for j in range(10):
                r = 100 + j * 60
                twist = angle + (j * 0.2)
                px = cx + math.cos(twist) * r
                py = cy + math.sin(twist) * r * 0.6 # Flatten Y for perspective
                points.append((px, py))
            
            if len(points) > 1:
                col = colorsys.hsv_to_rgb((i/12 + t*0.0001)%1.0, 0.8, 0.3)
                rgb = (int(col[0]*255), int(col[1]*255), int(col[2]*255))
                pygame.draw.lines(surf, rgb, False, points, 2)

# --- MAIN LOOP ---

def main():
    state = "menu"
    player = Player()
    bullets, enemies, powerups, particles = [], [], [], []
    boss = None
    bg = Background()
    
    score = 0
    font = pygame.font.SysFont("consolas", 24)
    spawn_timer = 0
    running = True

    while running:
        # Input
        for e in pygame.event.get():
            if e.type == pygame.QUIT: running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                if state != "game":
                    state, player = "game", Player()
                    bullets, enemies, powerups, particles, boss = [], [], [], [], None
                    score = 0
                else:
                    # FIRE WEAPONS
                    SOUNDS['shoot'].play()
                    if player.weapon_level == 1:
                        bullets.append(Projectile(player.x, player.y, player.angle))
                    elif player.weapon_level == 2: # Spread
                        bullets.append(Projectile(player.x, player.y, player.angle))
                        bullets.append(Projectile(player.x, player.y, player.angle-15, "spread"))
                        bullets.append(Projectile(player.x, player.y, player.angle+15, "spread"))
                    elif player.weapon_level == 3: # Hyper
                        bullets.append(Projectile(player.x, player.y, player.angle, "hyper"))
                        bullets.append(Projectile(player.x, player.y, player.angle-5, "hyper"))
                        bullets.append(Projectile(player.x, player.y, player.angle+5, "hyper"))

        if state == "game":
            keys = pygame.key.get_pressed()
            player.update(keys)
            
            # Spawn Logic
            if not boss:
                spawn_timer += 1
                if spawn_timer > 60:
                    spawn_timer = 0
                    enemies.append(WaveWall(player.x, player.y))
                    
                    if random.random() < 0.2:
                        ptype = "weapon" if random.random() < 0.5 else "shield"
                        powerups.append(PowerUp(ptype, random.randint(100, WIDTH-100), random.randint(100, HEIGHT-100)))

            if score >= 1000 and not boss: # Boss at 1000
                boss = Boss()
                enemies = []

            # Updates
            if boss:
                boss.update(player.x, player.y)
                if not boss.active:
                    boss = None; score += 1000
                    for _ in range(100): particles.append(Particle(WIDTH//2, HEIGHT//2, (255,200,0)))

            for b in bullets[:]:
                b.update()
                hit = False
                if boss and boss.check_hit(b.x, b.y): 
                    hit = True
                    for _ in range(3): particles.append(Particle(b.x, b.y, (255, 100, 0)))

                for e in enemies:
                    if e.check_hit(b.x, b.y):
                        hit = True
                        SOUNDS['break'].play()
                        score += 10
                        break # Only break one wall segment per bullet
                
                if hit or b.life <= 0: bullets.remove(b)

            for e in enemies[:]:
                e.update()
                if not e.active: enemies.remove(e)
                elif player.invuln == 0 and e.check_col(player.x, player.y):
                    if player.shield_hp > 0:
                        player.shield_hp -= 1
                        player.invuln = 60
                        enemies.remove(e)
                        SOUNDS['break'].play()
                    else:
                        state = "gameover"
                        SOUNDS['boom'].play()

            if boss and player.invuln == 0 and boss.check_hit(player.x, player.y):
                state = "gameover"

            for p in powerups[:]:
                if p.check_collect(player.x, player.y):
                    SOUNDS['powerup'].play()
                    if p.type == "shield": player.shield_hp = min(5, player.shield_hp + 1)
                    if p.type == "weapon": player.weapon_level = min(3, player.weapon_level + 1)
                    powerups.remove(p)

            for p in particles[:]: p.update(); 
            particles = [p for p in particles if p.life > 0]

        # Draw
        screen.fill((10, 5, 15))
        bg.draw(screen, pygame.time.get_ticks())
        
        for p in particles: p.draw(screen)
        for pu in powerups: pu.draw(screen)
        for e in enemies: e.draw(screen)
        for b in bullets: b.draw(screen)
        if boss: boss.draw(screen)
        
        if state == "game": 
            player.draw(screen)
            ui = font.render(f"SCORE: {score}", True, (255, 255, 255))
            screen.blit(ui, (20, 20))
            
            # Weapon UI
            w_txt = font.render(f"WEAPON LVL: {player.weapon_level}", True, (255, 255, 0))
            screen.blit(w_txt, (20, 50))

        if state == "menu":
            title = font.render("SUPER WAVE - NEON ARSENAL", True, (0, 255, 255))
            start = font.render("PRESS SPACE", True, (255, 255, 255))
            screen.blit(title, (CENTER[0]-150, CENTER[1]-50))
            screen.blit(start, (CENTER[0]-80, CENTER[1]+20))

        if state == "gameover":
            over = font.render("GAME OVER", True, (255, 50, 50))
            screen.blit(over, (CENTER[0]-60, CENTER[1]))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()