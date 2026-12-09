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
pygame.mixer.init(frequency=44100, size=-16, channels=2, buffer=1024) 
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V32 - Full Restoration")
clock = pygame.time.Clock()

# ==========================================
#               AUDIO ENGINE
# ==========================================

def generate_square_wave(freq, duration, volume=0.5):
    try:
        sample_rate = 44100
        n_samples = int(sample_rate * duration)
        buf = array.array('h', [0] * n_samples)
        period = int(sample_rate / freq)
        amplitude = int(32767 * volume)
        for i in range(n_samples):
            val = amplitude if (i % period) < (period // 2) else -amplitude
            decay = (n_samples - i) / n_samples
            buf[i] = int(val * decay)
        return pygame.mixer.Sound(buffer=buf)
    except: return None

def generate_noise(duration, volume=0.5):
    try:
        sample_rate = 44100
        n_samples = int(sample_rate * duration)
        buf = array.array('h', [0] * n_samples)
        amplitude = int(32767 * volume)
        for i in range(n_samples):
            val = random.randint(-amplitude, amplitude)
            decay = (n_samples - i) / n_samples
            buf[i] = int(val * decay)
        return pygame.mixer.Sound(buffer=buf)
    except: return None

class MusicSequencer:
    def __init__(self):
        self.notes = {
            'C2': generate_square_wave(65.41, 0.2, 0.2), 
            'Eb2': generate_square_wave(77.78, 0.2, 0.2),
            'G2': generate_square_wave(98.00, 0.2, 0.2), 
            'C3': generate_square_wave(130.81, 0.2, 0.15),
            'F2': generate_square_wave(87.31, 0.2, 0.2), 
            'Bb2': generate_square_wave(116.54, 0.2, 0.2)
        }
        self.pattern_normal = ['C2', 'C2', 'Eb2', 'G2', 'C2', 'G2', 'Eb2', 'C3']
        self.pattern_boss = ['C2', 'C2', 'F2', 'C2', 'Bb2', 'F2', 'C2', 'Eb2'] 
        self.current_pattern = self.pattern_normal
        self.beat_index = 0
        self.timer = 0
        self.tempo = 10 

    def update(self, game_active, is_boss):
        if not game_active: return
        self.current_pattern = self.pattern_boss if is_boss else self.pattern_normal
        self.timer += 1
        if self.timer >= self.tempo:
            self.timer = 0
            note = self.current_pattern[self.beat_index]
            if self.notes.get(note): self.notes[note].play()
            self.beat_index = (self.beat_index + 1) % len(self.current_pattern)

    def set_speed(self, level):
        self.tempo = max(6, 14 - level)

print("Synthesizing SFX...")
SOUNDS = {
    'score': generate_square_wave(880, 0.1, 0.1),
    'level_up': generate_square_wave(1200, 0.4, 0.2),
    'hit': generate_noise(0.3, 0.3), 
    'crash': generate_noise(1.0, 0.4),
    'start': generate_square_wave(440, 0.3, 0.3),
    'shoot': generate_square_wave(1500, 0.05, 0.1), 
    'powerup': generate_square_wave(1800, 0.2, 0.2),
    'break': generate_noise(0.2, 0.3),
    'boom': generate_noise(0.6, 0.4)
}
def play(name):
    if SOUNDS.get(name):
        try: SOUNDS[name].play()
        except: pass

# ==========================================
#               VISUAL TOOLS
# ==========================================

def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def rotate_z(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x * c - y * s, x * s + y * c, z
def rotate_x(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x, y * c - z * s, y * s + z * c
def project_3d_point(x, y, z, cx, cy):
    z_depth = z + FOV 
    if z_depth < 50: return None
    scale = FOV / z_depth
    sx, sy = cx + x * scale, cy + y * scale
    return (int(sx), int(sy))

def draw_sierpinski(surface, x, y, size, angle, color, depth):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)

    if depth == 0:
        pygame.draw.polygon(surface, color, [p1, p2, p3], 1)
        # Glow
        s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
        pygame.draw.polygon(s, (*color, 50), [p1, p2, p3])
        surface.blit(s, (0,0))
    else:
        new_size = size / 2
        draw_sierpinski(surface, x + math.cos(rad) * new_size, y + math.sin(rad) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 2.094) * new_size, y + math.sin(rad + 2.094) * new_size, new_size, angle, color, depth - 1)
        draw_sierpinski(surface, x + math.cos(rad + 4.188) * new_size, y + math.sin(rad + 4.188) * new_size, new_size, angle, color, depth - 1)

# ==========================================
#               GAME CLASSES
# ==========================================

class Player:
    def __init__(self):
        self.x, self.y = CENTER[0], CENTER[1]
        self.angle = 270
        self.vel_x, self.vel_y = 0, 0
        self.speed = 0.3
        self.friction = 0.98
        self.shield_hp = 3
        self.invuln = 0

    def update(self, keys):
        if self.invuln > 0: self.invuln -= 1
        
        # WSAD Physics
        if keys[pygame.K_a] or keys[pygame.K_LEFT]: self.angle -= 5
        if keys[pygame.K_d] or keys[pygame.K_RIGHT]: self.angle += 5
        
        if keys[pygame.K_w] or keys[pygame.K_UP]:
            rad = math.radians(self.angle)
            self.vel_x += math.cos(rad) * self.speed
            self.vel_y += math.sin(rad) * self.speed
            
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
        if self.invuln > 0 and (pygame.time.get_ticks()//100)%2 == 0: return
        
        # Draw Triforce
        col = (100, 255, 255)
        draw_sierpinski(surf, self.x, self.y, 20, self.angle, col, 2)
        
        # Shield Arc
        if self.shield_hp > 0:
            shield_col = (0, 100 + self.shield_hp*50, 255)
            arc_points = []
            for i in range(-45, 46, 15):
                r_arc = math.radians(self.angle + i)
                arc_points.append((self.x + math.cos(r_arc)*35, self.y + math.sin(r_arc)*35))
            if len(arc_points) > 1:
                pygame.draw.lines(surf, shield_col, False, arc_points, max(2, self.shield_hp))

class Projectile:
    def __init__(self, x, y, angle):
        self.x, self.y = x, y
        rad = math.radians(angle)
        self.vx = math.cos(rad) * 12
        self.vy = math.sin(rad) * 12
        self.life = 80
        
    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1
        
    def draw(self, surf):
        pygame.draw.circle(surf, (255, 255, 100), (int(self.x), int(self.y)), 3)

class Particle:
    def __init__(self, x, y, color):
        self.x, self.y, self.color = x, y, color
        angle = random.uniform(0, 6.28)
        speed = random.uniform(1, 4)
        self.vx = math.cos(angle) * speed
        self.vy = math.sin(angle) * speed
        self.life = 255
        self.decay = random.randint(5, 15)

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= self.decay

    def draw(self, surface):
        if self.life > 0:
            fade = self.life / 255
            c = (int(self.color[0]*fade), int(self.color[1]*fade), int(self.color[2]*fade))
            pygame.draw.rect(surface, c, (self.x, self.y, 3, 3))

class PowerUp:
    def __init__(self, p_type, x, y):
        self.type = p_type # "shield", "time"
        self.x, self.y = x, y
        self.radius = 15
        self.active = True
        
    def draw(self, surface):
        color = (0, 100, 255) if self.type == "shield" else (0, 255, 100)
        pygame.draw.circle(surface, color, (int(self.x), int(self.y)), self.radius)
        pygame.draw.circle(surface, (255,255,255), (int(self.x), int(self.y)), self.radius, 2)
        if self.type == "shield": pygame.draw.circle(surface, (255,255,255), (int(self.x), int(self.y)), 5)
        else: pygame.draw.line(surface, (255,255,255), (self.x-5, self.y), (self.x+5, self.y), 2)

    def check_collect(self, px, py):
        if math.hypot(px-self.x, py-self.y) < 30:
            self.active = False
            return True
        return False

# --- ENEMIES ---

class WaveWall:
    def __init__(self, target_x, target_y):
        # Spawn off screen randomly
        angle = random.uniform(0, 6.28)
        dist = 900
        self.x = target_x + math.cos(angle) * dist
        self.y = target_y + math.sin(angle) * dist
        
        # Calculate velocity towards player
        aim_angle = math.atan2(target_y - self.y, target_x - self.x)
        self.vx = math.cos(aim_angle) * 3
        self.vy = math.sin(aim_angle) * 3
        
        self.active = True
        self.radius = 40
        self.hp = 3
        
    def update(self, slow_factor):
        self.x += self.vx * slow_factor
        self.y += self.vy * slow_factor
        
        # Despawn if way off screen
        if not (-500 < self.x < WIDTH+500) or not (-500 < self.y < HEIGHT+500):
            self.active = False

    def draw(self, surf):
        # Pulsing Hexagon
        pts = []
        pulse = math.sin(pygame.time.get_ticks() * 0.01) * 5
        for i in range(6):
            r = math.radians(i * 60 + pygame.time.get_ticks()*0.1)
            pts.append((self.x + math.cos(r)*(self.radius+pulse), self.y + math.sin(r)*(self.radius+pulse)))
        
        col = (255, 100, 255)
        pygame.draw.polygon(surf, col, pts, 3)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < self.radius:
            self.hp -= 1
            if self.hp <= 0: self.active = False
            return True
        return False

class Boss:
    def __init__(self, level):
        self.hp = 50 + (level * 10)
        self.max_hp = self.hp
        self.x, self.y = WIDTH//2, -200
        self.active = True
        self.angle = 0
        self.state = "enter"
        self.radius = 100
        
    def update(self, px, py, slow_factor):
        if self.state == "enter":
            self.y += 2
            if self.y > 100: self.state = "chase"
        else:
            # Slow chase
            aim = math.atan2(py - self.y, px - self.x)
            self.x += math.cos(aim) * 2 * slow_factor
            self.y += math.sin(aim) * 2 * slow_factor
            self.angle += 1

    def draw(self, surf):
        # Draw Giant Rotating Shape
        pts = []
        for i in range(0, 360, 45):
            r = math.radians(i + self.angle)
            pts.append((self.x + math.cos(r)*self.radius, self.y + math.sin(r)*self.radius))
        
        col = (255, int(255 * (self.hp/self.max_hp)), 50)
        pygame.draw.polygon(surf, col, pts, 5)
        # Eye
        pygame.draw.circle(surf, (255,255,255), (int(self.x), int(self.y)), 30)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < self.radius:
            self.hp -= 1
            if self.hp <= 0: self.active = False
            return True
        return False

# --- BACKGROUND TORUS ---
class BackgroundTorus:
    def __init__(self):
        self.points = []
        # Pre-calc torus points
        for i in range(40): # Rings
            theta = (math.pi * 2 * i) / 40
            for j in range(15): # Pipe
                phi = (math.pi * 2 * j) / 15
                self.points.append((theta, phi))
    
    def draw(self, surf, t):
        # Rotate based on time
        rot_x = t * 0.0003
        rot_z = t * 0.0002
        
        for theta, phi in self.points:
            # Torus Math
            R, r = 600, 200
            x = (R + r * math.cos(phi + t*0.001)) * math.cos(theta + rot_z)
            y = (R + r * math.cos(phi + t*0.001)) * math.sin(theta + rot_z)
            z = r * math.sin(phi + t*0.001)
            
            # 3D Rotate
            rx, ry, rz = rotate_x(x, y, z, 0.5)
            
            # Project to screen CENTER
            pos = project_3d_point(rx, ry, rz, WIDTH//2, HEIGHT//2)
            
            if pos:
                # Color based on depth
                b = int(max(50, min(200, (rz + 200) / 400 * 255)))
                pygame.draw.circle(surf, (0, b//2, b), pos, 2)

# --- MAIN LOOP ---

def main():
    state = "menu" # menu, game, gameover
    player = Player()
    bullets = []
    enemies = []
    powerups = []
    particles = []
    boss = None
    bg_torus = BackgroundTorus()
    music = MusicSequencer()
    
    score = 0
    level = 1
    spawn_timer = 0
    time_dilation = 0
    shake = 0
    
    high_score = 0
    if os.path.exists("highscore.txt"): 
        try: high_score = int(open("highscore.txt").read())
        except: pass
    
    font = pygame.font.SysFont("consolas", 30, bold=True)
    running = True
    
    while running:
        # --- INPUT ---
        for e in pygame.event.get():
            if e.type == pygame.QUIT: running = False
            
            if e.type == pygame.KEYDOWN:
                if e.key == pygame.K_SPACE:
                    if state == "menu" or state == "gameover":
                        # Reset Game
                        state = "game"
                        player = Player()
                        bullets, enemies, powerups, particles = [], [], [], []
                        boss = None
                        score, level = 0, 1
                        play('start')
                    elif state == "game":
                        # Shoot
                        b = Projectile(player.x, player.y, player.angle)
                        bullets.append(b)
                        play('shoot')

        # --- LOGIC ---
        if state == "game":
            keys = pygame.key.get_pressed()
            player.update(keys)
            music.set_speed(level)
            music.update(True, boss is not None)
            
            if time_dilation > 0: time_dilation -= 1
            if shake > 0: shake -= 1
            slow_factor = 0.5 if time_dilation > 0 else 1.0
            
            # Spawning
            if not boss:
                spawn_timer += 1
                rate = max(30, 100 - level * 5)
                if spawn_timer > rate:
                    spawn_timer = 0
                    enemies.append(WaveWall(player.x, player.y))
                    
                    # Chance for powerup
                    if random.random() < 0.1:
                        px = random.randint(50, WIDTH-50)
                        py = random.randint(50, HEIGHT-50)
                        powerups.append(PowerUp(random.choice(["shield", "time"]), px, py))
            
            # Boss Logic
            if score > 0 and score % 10 == 0 and not boss:
                boss = Boss(level)
                play('level_up')
                enemies = [] # Clear minions
            
            if boss:
                boss.update(player.x, player.y, slow_factor)
                if not boss.active:
                    boss = None
                    score += 50
                    level += 1
                    play('boom')
                    for _ in range(50): particles.append(Particle(WIDTH//2, HEIGHT//2, (255,100,0)))

            # Updates & Collisions
            for b in bullets[:]:
                b.update()
                hit = False
                
                # Hit Boss
                if boss and boss.check_hit(b.x, b.y):
                    hit = True
                    play('break')
                    for _ in range(5): particles.append(Particle(b.x, b.y, (255,0,0)))
                
                # Hit Enemies
                if not hit:
                    for e in enemies[:]:
                        if e.check_hit(b.x, b.y):
                            hit = True
                            play('break')
                            score += 1
                            if not e.active:
                                play('boom')
                                enemies.remove(e)
                                for _ in range(10): particles.append(Particle(e.x, e.y, (255,0,255)))
                            break
                            
                if hit or b.life <= 0: bullets.remove(b)

            for e in enemies[:]:
                e.update(slow_factor)
                if not e.active: enemies.remove(e)
                # Hit Player
                elif player.invuln == 0:
                    if math.hypot(e.x - player.x, e.y - player.y) < e.radius + 15:
                        if player.shield_hp > 0:
                            player.shield_hp -= 1
                            player.invuln = 60
                            play('break')
                            enemies.remove(e)
                        else:
                            # Game Over
                            state = "gameover"
                            play('crash')
                            shake = 30
                            if score > high_score:
                                high_score = score
                                open("highscore.txt","w").write(str(score))

            if boss and player.invuln == 0:
                if math.hypot(boss.x - player.x, boss.y - player.y) < boss.radius + 15:
                     state = "gameover"
                     play('crash')

            for p in powerups[:]:
                if p.check_collect(player.x, player.y):
                    play('powerup')
                    if p.type == "shield": player.shield_hp = 3
                    if p.type == "time": time_dilation = 300
                    powerups.remove(p)

            for p in particles[:]:
                p.update()
                if p.life <= 0: particles.remove(p)

        # --- DRAW ---
        shake_x = random.randint(-5, 5) if shake > 0 else 0
        shake_y = random.randint(-5, 5) if shake > 0 else 0
        
        screen.fill((10, 5, 20))
        
        # 1. Background (Rodin Coil)
        bg_torus.draw(screen, pygame.time.get_ticks())
        
        # 2. Gameplay Layer
        for p in particles: p.draw(screen)
        for pu in powerups: pu.draw(screen)
        for b in bullets: b.draw(screen)
        for e in enemies: e.draw(screen)
        if boss: boss.draw(screen)
        
        if state == "game": player.draw(screen)
        
        # 3. UI
        if state == "game":
            screen.blit(font.render(f"SCORE: {score}", True, (255,255,255)), (20+shake_x, 20+shake_y))
            screen.blit(font.render(f"LEVEL: {level}", True, (255,255,255)), (20+shake_x, 50+shake_y))
            # Boss HP
            if boss:
                pygame.draw.rect(screen, (100,0,0), (WIDTH//2-100, 50, 200, 20))
                pygame.draw.rect(screen, (255,0,0), (WIDTH//2-100, 50, 200*(boss.hp/boss.max_hp), 20))

        elif state == "menu":
            overlay = pygame.Surface((WIDTH, HEIGHT))
            overlay.fill((0,0,0)); overlay.set_alpha(150)
            screen.blit(overlay, (0,0))
            screen.blit(font.render("SUPER WAVE - FREE SPACE", True, get_rainbow_color()), (WIDTH//2 - 180, HEIGHT//2 - 50))
            screen.blit(font.render("PRESS SPACE TO START", True, (255,255,255)), (WIDTH//2 - 150, HEIGHT//2 + 20))
            screen.blit(font.render(f"HIGH SCORE: {high_score}", True, (200,200,200)), (WIDTH//2 - 100, HEIGHT//2 + 70))

        elif state == "gameover":
            screen.blit(font.render("GAME OVER", True, (255, 50, 50)), (WIDTH//2 - 70 + shake_x, HEIGHT//2 - 40 + shake_y))
            screen.blit(font.render(f"FINAL SCORE: {score}", True, (255,255,255)), (WIDTH//2 - 100, HEIGHT//2 + 20))
            screen.blit(font.render("PRESS SPACE TO RETRY", True, (200,200,200)), (WIDTH//2 - 150, HEIGHT//2 + 60))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()