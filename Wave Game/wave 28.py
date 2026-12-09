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
BASE_PLAYER_DIST = 50 
FOV = 800 

# --- Setup ---
pygame.init()
pygame.mixer.init(frequency=44100, size=-16, channels=2, buffer=1024) 
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave - V28.1 Stable Gunner")
clock = pygame.time.Clock()

# --- AUDIO SYNTHESIZER ---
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

# --- MUSIC SEQUENCER ---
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

    def set_speed(self, level, warp_active):
        if warp_active: self.tempo = 4 
        else: self.tempo = max(6, 14 - level)

print("Synthesizing SFX...")
SOUNDS = {
    'score': generate_square_wave(880, 0.1, 0.1),
    'level_up': generate_square_wave(1200, 0.4, 0.2),
    'hit': generate_noise(0.3, 0.3), 
    'crash': generate_noise(1.0, 0.4),
    'start': generate_square_wave(440, 0.3, 0.3),
    'shoot': generate_square_wave(800, 0.05, 0.1), 
    'powerup': generate_square_wave(1800, 0.2, 0.2),
    'warp': generate_noise(2.0, 0.1)
}
def play_sound(name):
    if SOUNDS.get(name):
        try: SOUNDS[name].play()
        except: pass

# --- Helper Functions ---
def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def get_level_color(level, warp_active):
    if warp_active:
        hue = (pygame.time.get_ticks() / 500) % 1.0 
        r, g, b = colorsys.hsv_to_rgb(hue, 0.5, 0.4)
        return (int(r*255), int(g*255), int(b*255))
    
    time_val = pygame.time.get_ticks() / 5000
    if level % 5 == 0: 
        hue, sat, val = (time_val % 0.1), 0.9, 0.1 
    elif level == 1: hue, sat, val = (time_val % 0.3) + 0.5, 0.7, 0.1 
    elif level == 2: hue, sat, val = (time_val % 0.1), 0.9, 0.12 
    else: hue, sat, val = (time_val % 0.2) + 0.3, 0.9, 0.12 
    r, g, b = colorsys.hsv_to_rgb(hue, sat, val) 
    return (int(r*255), int(g*255), int(b*255))

def rotate_z(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x * c - y * s, x * s + y * c, z
def rotate_x(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x, y * c - z * s, y * s + z * c
def project_3d_point(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: return None, None, None
    scale = FOV / z_depth
    sx, sy = CENTER[0] + x * scale, CENTER[1] + y * scale
    if abs(sx) > 5000 or abs(sy) > 5000: return None, None, None
    return (int(sx), int(sy)), scale, z_depth

def draw_sierpinski(surface, x, y, size, angle, color, depth, solid=False):
    rad = math.radians(angle)
    points = []
    for i in range(3):
        points.append((x + math.cos(rad + i*2.094) * size, y + math.sin(rad + i*2.094) * size))
    if depth == 0:
        if solid: pygame.draw.polygon(surface, color, points)
        else: pygame.draw.polygon(surface, color, points, 1)
    else:
        new_size = size / 2
        for i in range(3):
            draw_sierpinski(surface, x + math.cos(rad + i*2.094) * new_size, y + math.sin(rad + i*2.094) * new_size, new_size, angle, color, depth - 1, solid)

# --- GAME CLASSES ---

class Player:
    def __init__(self): 
        self.angle = 0
        self.cooldown = 0
        
    def update(self, direction, focus_mode): 
        speed = 3 if focus_mode else 6
        self.angle = (self.angle + direction * speed) % 360
        if self.cooldown > 0: self.cooldown -= 1
        
    def get_pos(self, cam_angle): 
        rad = math.radians(self.angle + cam_angle)
        return CENTER[0] + math.cos(rad) * BASE_PLAYER_DIST, CENTER[1] + math.sin(rad) * BASE_PLAYER_DIST
        
    def draw(self, surface, cam_angle, is_invulnerable, shield_active):
        if is_invulnerable and (pygame.time.get_ticks() % 100 < 50): return
        px, py = self.get_pos(cam_angle)
        color = (100, 200, 255) if shield_active else get_rainbow_color(0.5)
        draw_sierpinski(surface, px, py, 20, self.angle + cam_angle, color, 2)
        if shield_active:
            pygame.draw.circle(surface, (0, 100, 255), (int(px), int(py)), 30, 2)

class PlayerProjectile:
    def __init__(self, angle, cam_angle):
        self.angle = angle + cam_angle
        rad = math.radians(self.angle)
        self.x = CENTER[0] + math.cos(rad) * BASE_PLAYER_DIST
        self.y = CENTER[1] + math.sin(rad) * BASE_PLAYER_DIST
        self.speed = 15
        self.vx = math.cos(rad) * self.speed
        self.vy = math.sin(rad) * self.speed
        self.active = True
        self.dist_traveled = 0

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.dist_traveled += self.speed
        if self.x < 0 or self.x > WIDTH or self.y < 0 or self.y > HEIGHT: self.active = False
        
    def draw(self, surface):
        pygame.draw.circle(surface, (255, 255, 100), (int(self.x), int(self.y)), 4)

class PowerUp:
    def __init__(self, p_type, angle):
        self.type = p_type 
        self.angle = angle
        self.dist = 900
        self.active = True
        self.radius = 20
        
    def update(self):
        self.dist -= 3 
        if self.dist < 0: self.active = False
        
    def draw(self, surface, cam_angle, font):
        rad = math.radians(self.angle + cam_angle)
        x, y = CENTER[0] + math.cos(rad) * self.dist, CENTER[1] + math.sin(rad) * self.dist
        col = (0, 100, 255) if self.type == "shield" else (0, 255, 100)
        char = "S" if self.type == "shield" else "T"
        pygame.draw.circle(surface, col, (int(x), int(y)), self.radius)
        pygame.draw.circle(surface, (255,255,255), (int(x), int(y)), self.radius, 2)
        txt = font.render(char, True, (255,255,255))
        surface.blit(txt, (x - txt.get_width()//2, y - txt.get_height()//2))

    def check_collect_body(self, p_angle, p_dist):
        if abs(self.dist - p_dist) < 30:
             if abs((p_angle - self.angle + 180) % 360 - 180) < 15: return True
        return False

class Boss:
    def __init__(self, level):
        self.hp = 50 + (level * 10)
        self.max_hp = self.hp
        self.z = 2000
        self.state = "entering"
        self.angle = 0
        self.radius = 120
        self.active = True
        self.screen_pos = (CENTER[0], CENTER[1])
        
    def update(self):
        if self.state == "entering":
            self.z -= 10
            if self.z <= 400: self.state = "fighting"
        elif self.state == "fighting":
            self.angle += 1
            self.z = 400 + math.sin(pygame.time.get_ticks() * 0.005) * 50
            
    def take_damage(self):
        self.hp -= 1
        if self.hp <= 0: self.active = False; return True
        return False
        
    def draw(self, surface):
        points = []
        for i in range(0, 360, 45):
            rad = math.radians(i + self.angle)
            x, y = math.cos(rad) * self.radius, math.sin(rad) * self.radius
            rx, ry, rz = rotate_x(x, y, 0, 0.5)
            rx, ry, rz = rotate_z(rx, ry, rz, pygame.time.get_ticks() * 0.001)
            pos, _, _ = project_3d_point(rx, ry, rz + self.z)
            if pos: points.append(pos)
        if len(points) > 2:
            col = (255, 50 + int(200 * (self.hp/self.max_hp)), 50)
            pygame.draw.polygon(surface, col, points, 5) 
            c_pos, _, _ = project_3d_point(0, 0, self.z)
            if c_pos: 
                self.screen_pos = c_pos 
                pygame.draw.circle(surface, (255,255,255), c_pos, 30)

class WaveWall:
    def __init__(self, diff, gap):
        self.r, self.s = 900, 4*diff
        self.gap_size = max(30, 70-diff*5)
        self.gap = (gap+random.randint(-60,60))%360
        self.freq, self.amp = random.choice([3,5,8]), random.randint(15,30)
        self.phase = 0
    def update(self, slow): self.r -= self.s * slow; self.phase += 0.05
    def draw(self, s, cam):
        pts = []
        for a in range(0,360,3):
            if abs((a-self.gap+180)%360-180) < self.gap_size//2: continue
            rad = math.radians(a+cam)
            w = math.sin(math.radians(a)*self.freq + self.phase) * self.amp
            pts.append((CENTER[0]+math.cos(rad)*(self.r+w), CENTER[1]+math.sin(rad)*(self.r+w)))
        if len(pts)>1: 
            for i in range(len(pts)-1): 
                if math.hypot(pts[i][0]-pts[i+1][0], pts[i][1]-pts[i+1][1]) < 50:
                        pygame.draw.line(s, (0,255,255), pts[i], pts[i+1], 3)
    def collide(self, pa): 
        if abs(self.r-50) < self.s:
                if abs((pa-self.gap+180)%360-180) > self.gap_size//2: return True
        return False

class Asteroid:
    def __init__(self, diff): 
        self.r, self.s, self.rots = 900, 4.0*diff, [random.randint(0,360) for _ in range(4)]
        self.rot = 0
    def update(self, slow): self.r -= self.s * slow; self.rot += 0.05
    def draw(self, s, cam):
        for a in self.rots:
            rad = math.radians(a+cam)
            x, y = CENTER[0]+math.cos(rad)*self.r, CENTER[1]+math.sin(rad)*self.r
            pygame.draw.circle(s, (100,0,0), (int(x),int(y)), 35, 1)
            draw_sierpinski(s, x, y, 30, a+cam+math.degrees(self.rot), (255,100,100), 1, True)
    def collide(self, pa):
        if abs(self.r-50) < self.s+10:
            for a in self.rots: 
                if abs((pa-a+180)%360-180) < 20: return True
        return False

class SacredTorus:
    def __init__(self):
        self.major_radius, self.minor_radius = 580, 280
        self.num_strands, self.wraps = 8, 5
        self.points = 80
    
    def draw(self, surface, cam_angle, warp_active):
        rot_z = math.radians(cam_angle * 0.5)
        flow = pygame.time.get_ticks() * (0.002 if warp_active else 0.0003)
        morph = 1.0 if warp_active else (math.sin(pygame.time.get_ticks() * 0.0003) + 1) / 2
        for i in range(self.num_strands):
            hue = i / self.num_strands
            self.draw_strand(surface, (math.pi*2*i)/8, 1, rot_z, 0.4, flow, hue, morph)
            self.draw_strand(surface, (math.pi*2*i)/8 + 0.1, -1, rot_z, 0.4, flow, (hue+0.5)%1.0, morph)

    def draw_strand(self, surf, start, dir, rz, tx, flow, hue, morph):
        pts, cols, rads = [], [], []
        for i in range(self.points + 1):
            t = i / self.points
            theta, phi = start + (t * 6.28) + rz, (t * 6.28 * 5 * dir) + flow
            x = (580 + 280 * math.cos(phi)) * math.cos(theta)
            y = (580 + 280 * math.cos(phi)) * math.sin(theta)
            z = 280 * math.sin(phi)
            x, y, z = rotate_x(x, y, z, tx)
            pos, sc, depth = project_3d_point(x, y, z) # sc = scale
            if not pos: 
                if len(pts) > 1: self.render(surf, pts, cols, rads, morph)
                pts, cols, rads = [], [], []
                continue
            bright = max(0.2, min(1.0, 1.0 - (depth+200)/800 * 0.7))
            r, g, b = colorsys.hsv_to_rgb((hue + pygame.time.get_ticks()*0.0001)%1.0, 1.0, bright)
            pts.append(pos)
            cols.append((int(r*255), int(g*255), int(b*255)))
            
            # CRASH FIXED HERE: 'sc' instead of 'scale'
            rads.append(max(1, int(1.5 * sc))) 
            
        if len(pts) > 1: self.render(surf, pts, cols, rads, morph)

    def render(self, surf, pts, cols, rads, morph):
        if morph > 0.1:
            for i in range(len(pts)-1):
                c = cols[i]
                lc = (int(c[0]*morph), int(c[1]*morph), int(c[2]*morph))
                pygame.draw.line(surf, lc, pts[i], pts[i+1], 3 if lc[1]>100 else 1)
        if 1.0-morph > 0.1:
            for i in range(len(pts)):
                c = cols[i]
                dc = (int(c[0]*(1-morph)), int(c[1]*(1-morph)), int(c[2]*(1-morph)))
                pygame.draw.circle(surf, dc, pts[i], rads[i])

class Particle:
    def __init__(self, x, y, color, warp=False):
        self.x, self.y, self.color = x, y, color
        angle = random.uniform(0, 6.28)
        self.is_warp = warp
        speed = random.uniform(10, 20) if warp else random.uniform(0.5, 3.0)
        self.vx, self.vy = math.cos(angle) * speed, math.sin(angle) * speed
        self.life, self.decay = 255, random.randint(4, 10)
    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= self.decay
    def draw(self, surface):
        if self.life > 0:
            if self.is_warp: pygame.draw.line(surface, self.color, (self.x, self.y), (self.x - self.vx*2, self.y - self.vy*2), 2)
            else:
                fade = self.life / 255
                c = (int(self.color[0]*fade), int(self.color[1]*fade), int(self.color[2]*fade))
                pygame.draw.rect(surface, c, (self.x, self.y, 3, 3))

class GameState:
    def __init__(self):
        self.cam_angle, self.rot_speed = 0, 1.0
        self.diff_mult, self.gap_angle = 1.0, 0
        self.level, self.lives = 1, 3
        self.invuln_timer, self.shake, self.flash = 0, 0, 0
        self.boss_active, self.warp_timer = False, 0
        self.shield_active, self.time_dilation = False, 0
    def update(self):
        if self.invuln_timer > 0: self.invuln_timer -= 1
        if self.time_dilation > 0: self.time_dilation -= 1
        if self.shake > 0: self.shake -= 1
        if self.flash > 0: self.flash -= 5
        if self.warp_timer > 0: self.warp_timer -= 1
        spd = self.rot_speed * (0.5 if self.time_dilation > 0 else 1.0)
        if self.warp_timer > 0: spd = 5.0
        self.cam_angle += spd
        self.diff_mult = min(4.5, self.diff_mult + 0.0002)

def main():
    player, state = Player(), GameState()
    torus, music = SacredTorus(), MusicSequencer()
    obstacles, projectiles, powerups, particles = [], [], [], []
    boss = None
    score, high_score = 0, 0
    if os.path.exists("highscore.txt"): 
        try: high_score = int(open("highscore.txt").read())
        except: pass
    
    font = pygame.font.SysFont("consolas", 30, bold=True)
    big_font = pygame.font.SysFont("consolas", 60, bold=True)
    small_font = pygame.font.SysFont("consolas", 20)
    running, in_menu, game_over = True, True, False
    spawn_timer = 0

    while running:
        for e in pygame.event.get():
            if e.type == pygame.QUIT: running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                if in_menu or game_over:
                    in_menu, game_over = False, False
                    obstacles, projectiles, powerups, particles, score = [], [], [], [], 0
                    state, boss = GameState(), None
                    play_sound('start')
                elif not state.warp_timer: # Shoot if in game
                    if player.cooldown == 0:
                        projectiles.append(PlayerProjectile(player.angle, state.cam_angle))
                        player.cooldown = 10
                        play_sound('shoot')

        if not in_menu and not game_over:
            keys = pygame.key.get_pressed()
            d = -1 if keys[pygame.K_LEFT] or keys[pygame.K_a] else (1 if keys[pygame.K_RIGHT] or keys[pygame.K_d] else 0)
            player.update(d, keys[pygame.K_LSHIFT])
            state.update()
            
            if state.warp_timer > 0:
                music.set_speed(state.level, True)
                if state.warp_timer == 1: 
                    state.level += 1
                    state.flash = 255
                    obstacles = []
                    play_sound('level_up')
            else:
                music.set_speed(state.level, False)
                spawn_timer += 1
                
                # Boss Spawn
                if score > 0 and score % 20 == 0 and not boss and not state.boss_active:
                    state.boss_active, boss = True, Boss(state.level)
                    obstacles = [] # Clear waves for boss
                    play_sound('level_up')
                
                if not state.boss_active:
                     if spawn_timer > max(20, 80 / state.diff_mult):
                        # Powerups
                        if random.random() < 0.1: powerups.append(PowerUp(random.choice(["shield", "time"]), random.randint(0, 360)))
                        
                        # LEVEL LOGIC FIXED
                        if state.level == 1:
                            obstacles.append(WaveWall(state.diff_mult, 0))
                        elif state.level == 2:
                            obstacles.append(Asteroid(state.diff_mult))
                        else:
                            if random.random() > 0.5: obstacles.append(WaveWall(state.diff_mult, 0))
                            else: obstacles.append(Asteroid(state.diff_mult))
                        
                        spawn_timer, score = 0, score + 1
                        play_sound('score')
                
                if boss:
                    boss.update()
                    if not boss.active: 
                        boss, state.boss_active, state.warp_timer, score = None, False, 120, score + 50
                        play_sound('warp')
            
            music.update(True, state.boss_active)
            slow = 0.5 if state.time_dilation > 0 else 1.0
            
            # --- UPDATES & COLLISIONS ---
            
            # Powerups
            for p in powerups[:]:
                p.update()
                # 1. Body Collection
                if p.check_collect_body(player.angle, 50):
                    if p.type == "shield": state.shield_active = True
                    if p.type == "time": state.time_dilation = 300
                    play_sound('powerup')
                    powerups.remove(p)
                # 2. Projectile Collection
                else:
                    rad = math.radians(p.angle + state.cam_angle)
                    px, py = CENTER[0] + math.cos(rad) * p.dist, CENTER[1] + math.sin(rad) * p.dist
                    hit = False
                    for proj in projectiles:
                        if proj.active and math.hypot(proj.x - px, proj.y - py) < 30:
                            if p.type == "shield": state.shield_active = True
                            if p.type == "time": state.time_dilation = 300
                            play_sound('powerup')
                            powerups.remove(p)
                            proj.active = False
                            hit = True
                            break
                    if not hit and not p.active: powerups.remove(p)

            # Projectiles
            for proj in projectiles[:]:
                proj.update()
                if boss and boss.active and boss.state == "fighting":
                    if math.hypot(proj.x - boss.screen_pos[0], proj.y - boss.screen_pos[1]) < 60:
                        if boss.take_damage():
                            for _ in range(100): particles.append(Particle(CENTER[0], CENTER[1], (255,100,0), True))
                        proj.active = False
                        # Sparks
                        for _ in range(5): particles.append(Particle(proj.x, proj.y, (255, 255, 100)))
                if not proj.active: projectiles.remove(proj)

            # Obstacles
            for obs in obstacles[:]:
                obs.update(slow)
                if state.invuln_timer == 0 and obs.collide(player.angle):
                    if state.shield_active: state.shield_active, state.invuln_timer = False, 60; play_sound('hit')
                    else:
                        state.lives -= 1
                        state.shake, state.invuln_timer = 30, 120
                        play_sound('hit')
                        if state.lives <= 0: 
                            game_over = True; play_sound('crash')
                            if score > high_score: open("highscore.txt","w").write(str(score))
                if obs.r < 0: obstacles.remove(obs)
            
            if random.random() < 0.3 or state.warp_timer > 0:
                px, py = player.get_pos(state.cam_angle)
                particles.append(Particle(px, py, get_rainbow_color(), state.warp_timer > 0))
            for p in particles[:]: p.update()
            particles = [p for p in particles if p.life > 0]

        shake_x = random.randint(-5, 5) if state.shake > 0 else 0
        shake_y = random.randint(-5, 5) if state.shake > 0 else 0
        
        screen.fill(get_level_color(state.level, state.warp_timer > 0))
        torus.draw(screen, state.cam_angle, state.warp_timer > 0)
        
        for p in particles: p.draw(screen)
        for pu in powerups: pu.draw(screen, state.cam_angle, small_font)
        for obs in obstacles: obs.draw(screen, state.cam_angle)
        for proj in projectiles: proj.draw(screen)
        if boss: boss.draw(screen)
        
        if not in_menu and not game_over: player.draw(screen, state.cam_angle, state.invuln_timer > 0, state.shield_active)
        if state.flash > 0: s = pygame.Surface((WIDTH,HEIGHT)); s.fill((255,255,255)); s.set_alpha(state.flash); screen.blit(s, (0,0))
            
        if not in_menu:
            c = (255,255,255)
            screen.blit(font.render(f"SCORE: {score}", True, c), (20+shake_x, 20+shake_y))
            if state.boss_active and boss:
                pygame.draw.rect(screen, (100,0,0), (WIDTH//2 - 100, 50, 200, 20))
                pygame.draw.rect(screen, (255,0,0), (WIDTH//2 - 100, 50, 200 * (boss.hp/boss.max_hp), 20))
            for i in range(state.lives): pygame.draw.circle(screen, (255,50,50), (WIDTH-40-i*30, 40), 10)
        
        if in_menu:
             s = pygame.Surface((WIDTH,HEIGHT)); s.fill((0,0,0)); s.set_alpha(150); screen.blit(s,(0,0))
             screen.blit(big_font.render("SUPER WAVE ARCADE", True, get_rainbow_color()), (WIDTH//2-160, HEIGHT//2))
             screen.blit(font.render("PRESS SPACE TO START", True, (255,255,255)), (WIDTH//2-140, HEIGHT//2+50))
             screen.blit(small_font.render(f"HIGH SCORE: {high_score}", True, (200,200,200)), (WIDTH//2-80, HEIGHT//2+100))

        if game_over:
            screen.blit(big_font.render("GAME OVER", True, (255, 50, 50)), (WIDTH//2-140+shake_x, HEIGHT//2-40+shake_y))
            screen.blit(font.render(f"FINAL SCORE: {score}", True, (255,255,255)), (WIDTH//2-110, HEIGHT//2+20))
            screen.blit(small_font.render("PRESS SPACE TO REBOOT", True, (200,200,200)), (WIDTH//2-110, HEIGHT//2+60))

        pygame.display.flip()
        clock.tick(FPS)
    pygame.quit()

if __name__ == "__main__":
    main()