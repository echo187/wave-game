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
pygame.display.set_caption("Super Wave V34 - Defined Edition")
clock = pygame.time.Clock()

# ==========================================
#               AUDIO ENGINE
# ==========================================
def generate_square_wave(freq, duration, volume=0.5):
    try:
        sample_rate = 44100; n_samples = int(sample_rate * duration); buf = array.array('h', [0] * n_samples)
        period = int(sample_rate / freq); amp = int(32767 * volume)
        for i in range(n_samples):
            val = amp if (i % period) < (period // 2) else -amp
            buf[i] = int(val * ((n_samples - i) / n_samples))
        return pygame.mixer.Sound(buffer=buf)
    except: return None

def generate_noise(duration, volume=0.5):
    try:
        sample_rate = 44100; n_samples = int(sample_rate * duration); buf = array.array('h', [0] * n_samples)
        amp = int(32767 * volume)
        for i in range(n_samples): buf[i] = int(random.randint(-amp, amp) * ((n_samples - i) / n_samples))
        return pygame.mixer.Sound(buffer=buf)
    except: return None

class MusicSequencer:
    def __init__(self):
        self.notes = {
            'C2': generate_square_wave(65.41, 0.2, 0.2), 'Eb2': generate_square_wave(77.78, 0.2, 0.2),
            'G2': generate_square_wave(98.00, 0.2, 0.2), 'C3': generate_square_wave(130.81, 0.2, 0.15),
            'F2': generate_square_wave(87.31, 0.2, 0.2), 'Bb2': generate_square_wave(116.54, 0.2, 0.2)
        }
        self.pattern_normal = ['C2', 'C2', 'Eb2', 'G2', 'C2', 'G2', 'Eb2', 'C3']
        self.pattern_boss = ['C2', 'C2', 'F2', 'C2', 'Bb2', 'F2', 'C2', 'Eb2'] 
        self.current_pattern = self.pattern_normal
        self.beat_index, self.timer, self.tempo = 0, 0, 10 

    def update(self, game_active, is_boss):
        if not game_active: return
        self.current_pattern = self.pattern_boss if is_boss else self.pattern_normal
        self.timer += 1
        if self.timer >= self.tempo:
            self.timer = 0
            note = self.current_pattern[self.beat_index]
            if self.notes.get(note): self.notes[note].play()
            self.beat_index = (self.beat_index + 1) % len(self.current_pattern)

    def set_speed(self, level): self.tempo = max(6, 14 - level)

print("Synthesizing SFX...")
SOUNDS = {
    'score': generate_square_wave(880, 0.1, 0.1), 'level_up': generate_square_wave(1200, 0.4, 0.2),
    'hit': generate_noise(0.3, 0.3), 'crash': generate_noise(1.0, 0.4),
    'start': generate_square_wave(440, 0.3, 0.3), 'shoot': generate_square_wave(1500, 0.05, 0.1), 
    'powerup': generate_square_wave(1800, 0.2, 0.2), 'break': generate_noise(0.2, 0.3),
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

def rotate_z(x, y, z, angle): c, s = math.cos(angle), math.sin(angle); return x * c - y * s, x * s + y * c, z
def rotate_x(x, y, z, angle): c, s = math.cos(angle), math.sin(angle); return x, y * c - z * s, y * s + z * c
def project_3d_point(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: return None
    scale = FOV / z_depth
    sx, sy = CENTER[0] + x * scale, CENTER[1] + y * scale
    if abs(sx) > 5000 or abs(sy) > 5000: return None, None, None
    return (int(sx), int(sy))

def draw_sierpinski(surface, x, y, size, angle, color, depth):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)
    if depth == 0:
        pygame.draw.polygon(surface, color, [p1, p2, p3], 1)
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
        self.angle = 270 # Pointing Up
        self.vel_x, self.vel_y = 0, 0
        self.speed = 0.4
        self.friction = 0.97
        self.shield_hp = 3
        self.invuln = 0

    def update(self, keys):
        if self.invuln > 0: self.invuln -= 1
        
        # Rotation (A/D)
        if keys[pygame.K_a] or keys[pygame.K_LEFT]: self.angle -= 5
        if keys[pygame.K_d] or keys[pygame.K_RIGHT]: self.angle += 5
        
        # Thrust (W = Forward, S = Backward)
        rad = math.radians(self.angle)
        
        if keys[pygame.K_w] or keys[pygame.K_UP]:
            self.vel_x += math.cos(rad) * self.speed
            self.vel_y += math.sin(rad) * self.speed
            
        if keys[pygame.K_s] or keys[pygame.K_DOWN]: # Reverse Thrust!
            self.vel_x -= math.cos(rad) * (self.speed * 0.5)
            self.vel_y -= math.sin(rad) * (self.speed * 0.5)
            
        self.x += self.vel_x
        self.y += self.vel_y
        self.vel_x *= self.friction
        self.vel_y *= self.friction
        
        # Screen Constraint (Bounce)
        if self.x < 0 or self.x > WIDTH: self.vel_x *= -1; self.x = max(0, min(WIDTH, self.x))
        if self.y < 0 or self.y > HEIGHT: self.vel_y *= -1; self.y = max(0, min(HEIGHT, self.y))

    def draw(self, surf):
        if self.invuln > 0 and (pygame.time.get_ticks()//100)%2 == 0: return
        draw_sierpinski(surf, self.x, self.y, 20, self.angle, (100, 255, 255), 2)
        
        # Shield Arc (Visible)
        if self.shield_hp > 0:
            shield_col = (0, 100 + self.shield_hp*50, 255)
            pts = []
            for i in range(-45, 46, 10):
                r = math.radians(self.angle + i)
                pts.append((self.x + math.cos(r)*35, self.y + math.sin(r)*35))
            if len(pts) > 1: pygame.draw.lines(surf, shield_col, False, pts, max(2, self.shield_hp))

class Projectile:
    def __init__(self, x, y, angle):
        self.x, self.y = x, y
        rad = math.radians(angle)
        self.vx = math.cos(rad) * 15
        self.vy = math.sin(rad) * 15
        self.life = 100
    def update(self): self.x += self.vx; self.y += self.vy; self.life -= 1
    def draw(self, s): pygame.draw.circle(s, (255, 255, 100), (int(self.x), int(self.y)), 3)

class Particle:
    def __init__(self, x, y, color):
        self.x, self.y, self.color = x, y, color
        angle = random.uniform(0, 6.28)
        speed = random.uniform(1, 4)
        self.vx, self.vy = math.cos(angle) * speed, math.sin(angle) * speed
        self.life, self.decay = 255, random.randint(5, 15)
    def update(self): self.x += self.vx; self.y += self.vy; self.life -= self.decay
    def draw(self, s):
        if self.life > 0:
            fade = self.life / 255
            c = (int(self.color[0]*fade), int(self.color[1]*fade), int(self.color[2]*fade))
            pygame.draw.rect(s, c, (self.x, self.y, 3, 3))

# --- ENEMIES ---

# Destructible Ring Wall (Spawns around player)
class WaveWallRing:
    def __init__(self, target_x, target_y):
        self.x, self.y = target_x, target_y
        self.radius = 900
        self.speed = 3
        self.active = True
        self.segments = []
        
        # Create segments (so they can be destroyed individually)
        for i in range(0, 360, 5): # 5 degree chunks
            self.segments.append({'angle': i, 'active': True})

    def update(self, slow):
        self.radius -= self.speed * slow
        if self.radius < 20: self.active = False # Crushed player (handled in collision)

    def draw(self, surf):
        c = (0, 200, 255)
        for s in self.segments:
            if s['active']:
                rad = math.radians(s['angle'])
                # Oscillating effect
                w = math.sin(rad * 10 + pygame.time.get_ticks()*0.01) * 5
                px = self.x + math.cos(rad) * (self.radius + w)
                py = self.y + math.sin(rad) * (self.radius + w)
                pygame.draw.circle(surf, c, (int(px), int(py)), 4)

    def check_bullet_hit(self, bx, by):
        dist = math.hypot(bx-self.x, by-self.y)
        if abs(dist - self.radius) < 20:
            # Check angle
            ang = math.degrees(math.atan2(by-self.y, bx-self.x))
            for s in self.segments:
                if s['active']:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 5:
                        s['active'] = False # Hole created!
                        return True
        return False

    def check_player_col(self, px, py):
        dist = math.hypot(px-self.x, py-self.y)
        if abs(dist - self.radius) < 15:
            # Check if hitting an ACTIVE segment
            ang = math.degrees(math.atan2(py-self.y, px-self.x))
            for s in self.segments:
                if s['active']:
                    diff = (ang - s['angle'] + 180) % 360 - 180
                    if abs(diff) < 5: return True
        return False

# Chasing Triangle
class TriangleChaser:
    def __init__(self, target_x, target_y):
        # Spawn randomly
        angle = random.uniform(0, 6.28)
        self.x = target_x + math.cos(angle) * 700
        self.y = target_y + math.sin(angle) * 700
        self.angle = 0
        self.active = True
        self.hp = 1
    
    def update(self, px, py, slow):
        aim = math.atan2(py - self.y, px - self.x)
        self.x += math.cos(aim) * 3 * slow
        self.y += math.sin(aim) * 3 * slow
        self.angle += 5
        
    def draw(self, surf):
        draw_sierpinski(surf, self.x, self.y, 25, self.angle, (255, 50, 50), 1)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < 25:
            self.active = False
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
        
    def update(self, px, py):
        if self.state == "enter":
            self.y += 2
            if self.y > 100: self.state = "chase"
        else: # Slow chase
            aim = math.atan2(py - self.y, px - self.x)
            self.x += math.cos(aim) * 1.5
            self.y += math.sin(aim) * 1.5
            self.angle += 1

    def draw(self, surf):
        pts = [] # Draw Octagon
        for i in range(0, 360, 45):
            r = math.radians(i + self.angle)
            pts.append((self.x + math.cos(r)*self.radius, self.y + math.sin(r)*self.radius))
        col = (255, int(255 * (self.hp/self.max_hp)), 50)
        pygame.draw.polygon(surf, col, pts, 5)
        pygame.draw.circle(surf, (255,255,255), (int(self.x), int(self.y)), 30)

    def check_hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < self.radius:
            self.hp -= 2
            if self.hp <= 0: self.active = False
            return True
        return False

# --- BACKGROUND TORUS (Restored) ---
class SacredTorus:
    def __init__(self):
        self.points = 60
        self.num_strands = 8
    
    def draw(self, surface, cam_angle):
        rot_z = math.radians(cam_angle * 0.5)
        flow = pygame.time.get_ticks() * 0.0003
        morph = (math.sin(pygame.time.get_ticks() * 0.0003) + 1) / 2
        for i in range(self.num_strands):
            hue = i / self.num_strands
            self.draw_strand(surface, (math.pi*2*i)/8, 1, rot_z, flow, hue, morph)
            self.draw_strand(surface, (math.pi*2*i)/8 + 0.1, -1, rot_z, flow, (hue+0.5)%1.0, morph)

    def draw_strand(self, surf, start, dir, rz, flow, hue, morph):
        pts, cols = [], []
        for i in range(self.points + 1):
            t = i / self.points
            theta, phi = start + (t * 6.28) + rz, (t * 6.28 * 5 * dir) + flow
            x = (580 + 280 * math.cos(phi)) * math.cos(theta)
            y = (580 + 280 * math.cos(phi)) * math.sin(theta)
            z = 280 * math.sin(phi)
            x, y, z = rotate_x(x, y, z, 0.4)
            pos = project_3d_point(x, y, z)
            if not pos: 
                if len(pts) > 1: self.render(surf, pts, cols, morph)
                pts, cols = [], []
                continue
            bright = max(0.2, min(1.0, 1.0 - (z+200)/800 * 0.7))
            r, g, b = colorsys.hsv_to_rgb((hue + pygame.time.get_ticks()*0.0001)%1.0, 1.0, bright)
            pts.append(pos)
            cols.append((int(r*255), int(g*255), int(b*255)))
        if len(pts) > 1: self.render(surf, pts, cols, morph)

    def render(self, surf, pts, cols, morph):
        if morph > 0.1:
            for i in range(len(pts)-1):
                pygame.draw.line(surf, cols[i], pts[i], pts[i+1], 1)
        if 1.0-morph > 0.1:
            for i in range(0, len(pts), 2): 
                pygame.draw.circle(surf, cols[i], pts[i], 1)

class PowerUp:
    def __init__(self, t, x, y):
        self.type = t
        self.x, self.y = x, y
        self.active = True
    def draw(self, s):
        c = (0, 100, 255) if self.type == "shield" else (0, 255, 100)
        pygame.draw.circle(s, c, (int(self.x), int(self.y)), 15)
        pygame.draw.circle(s, (255,255,255), (int(self.x), int(self.y)), 15, 2)
    def check_collect(self, px, py):
        if math.hypot(px-self.x, py-self.y) < 30: self.active = False; return True
        return False

# --- MAIN ---

def main():
    state = "menu"
    player = Player()
    bullets, enemies, powerups, particles = [], [], [], []
    boss = None
    torus = SacredTorus()
    music = MusicSequencer()
    
    score, level, spawn_timer, time_dilation, shake = 0, 1, 0, 0, 0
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
            slow = 0.5 if time_dilation > 0 else 1.0
            
            # Spawning
            if not boss:
                spawn_timer += 1
                rate = max(40, 120 - level * 5)
                if spawn_timer > rate:
                    spawn_timer = 0
                    # Spawn Wave or Triangle
                    if random.random() > 0.5:
                        enemies.append(WaveWallRing(player.x, player.y))
                    else:
                        enemies.append(TriangleChaser(player.x, player.y))
                    
                    # Chance for powerup
                    if random.random() < 0.1:
                        px = random.randint(50, WIDTH-50)
                        py = random.randint(50, HEIGHT-50)
                        powerups.append(PowerUp(random.choice(["shield", "time"]), px, py))
            
            # Boss Logic
            if score > 0 and score % 500 == 0 and not boss:
                boss = Boss(level)
                play('level_up')
                enemies = [] 
            
            if boss:
                boss.update(player.x, player.y)
                if not boss.active:
                    boss = None; score += 500; level += 1; play('boom')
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
                        # WaveWall Hit (Creates Hole)
                        if isinstance(e, WaveWallRing):
                            if e.check_bullet_hit(b.x, b.y):
                                hit = True; play('break')
                                # Don't remove wave, just hole created
                        # Triangle Hit (Kills)
                        elif isinstance(e, TriangleChaser):
                            if e.check_hit(b.x, b.y):
                                hit = True; play('boom'); enemies.remove(e); score += 10
                                for _ in range(10): particles.append(Particle(e.x, e.y, (255,0,255)))
                                break
                            
                if hit or b.life <= 0: bullets.remove(b)

            for e in enemies[:]:
                if isinstance(e, WaveWallRing):
                    e.update(slow)
                    if not e.active: enemies.remove(e); score += 50
                    elif player.invuln == 0 and e.check_player_col(player.x, player.y):
                        if player.shield_hp > 0: player.shield_hp -= 1; player.invuln = 60; play('break')
                        else: state = "gameover"; play('crash'); shake = 30; open("highscore.txt","w").write(str(score)) if score > high_score else None
                
                elif isinstance(e, TriangleChaser):
                    e.update(player.x, player.y, slow)
                    if player.invuln == 0 and math.hypot(e.x-player.x, e.y-player.y) < 30:
                        if player.shield_hp > 0: player.shield_hp -= 1; player.invuln = 60; play('break'); enemies.remove(e)
                        else: state = "gameover"; play('crash'); shake = 30; open("highscore.txt","w").write(str(score)) if score > high_score else None

            if boss and player.invuln == 0 and boss.check_hit(player.x, player.y): # Ram boss
                 state = "gameover"; play('crash')

            for p in powerups[:]:
                if p.check_collect(player.x, player.y):
                    play('powerup')
                    if p.type == "shield": player.shield_hp = 3
                    if p.type == "time": time_dilation = 300
                    powerups.remove(p)

            for p in particles[:]: p.update(); 
            particles = [p for p in particles if p.life > 0]
            if not boss: score += 1 # Survival score

        # --- DRAW ---
        shake_x = random.randint(-5, 5) if shake > 0 else 0
        shake_y = random.randint(-5, 5) if shake > 0 else 0
        
        screen.fill((10, 5, 20))
        torus.draw(screen, pygame.time.get_ticks() * 0.01) # Background
        for p in particles: p.draw(screen)
        for pu in powerups: pu.draw(screen)
        for b in bullets: b.draw(screen)
        for e in enemies: e.draw(screen)
        if boss: boss.draw(screen)
        if state == "game": player.draw(screen)
        
        # UI
        if state == "game":
            screen.blit(font.render(f"SCORE: {score}", True, (255,255,255)), (20+shake_x, 20+shake_y))
            screen.blit(font.render(f"LEVEL: {level}", True, (255,255,255)), (20+shake_x, 50+shake_y))
            if boss:
                pygame.draw.rect(screen, (100,0,0), (WIDTH//2-100, 50, 200, 20))
                pygame.draw.rect(screen, (255,0,0), (WIDTH//2-100, 50, 200*(boss.hp/boss.max_hp), 20))

        elif state == "menu":
            s = pygame.Surface((WIDTH, HEIGHT)); s.fill((0,0,0)); s.set_alpha(150); screen.blit(s, (0,0))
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