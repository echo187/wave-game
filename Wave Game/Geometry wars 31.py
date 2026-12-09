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
pygame.display.set_caption("Super Wave V31 - Free Space")
clock = pygame.time.Clock()

# --- AUDIO ---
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

print("Synthesizing Audio...")
SOUNDS = {
    'shoot': generate_square_wave(1200, 0.1, 0.1),
    'thrust': generate_noise(0.1, 0.1),
    'break': generate_noise(0.2, 0.3), # Breaking a wall
    'boom': generate_noise(0.6, 0.4),
    'score': generate_square_wave(880, 0.1, 0.1),
    'level': generate_square_wave(1500, 0.5, 0.2)
}
def play(name): 
    if SOUNDS.get(name): 
        try: SOUNDS[name].play()
        except: pass

# --- VISUALS ---
def get_color(t):
    r, g, b = colorsys.hsv_to_rgb((t * 0.001) % 1.0, 0.8, 1.0)
    return (int(r*255), int(g*255), int(b*255))

def project(x, y, z):
    d = z + FOV
    if d < 10: return None
    s = FOV / d
    return (int(CENTER[0] + x * s), int(CENTER[1] + y * s))

# --- CLASSES ---

class Player:
    def __init__(self):
        self.x, self.y = CENTER[0], CENTER[1] + 200
        self.angle = 270 # Pointing up
        self.vel_x, self.vel_y = 0, 0
        self.speed = 0.2
        self.friction = 0.98
        self.shield_hp = 3 # Starting Shield
        self.invuln = 0

    def update(self, keys):
        if self.invuln > 0: self.invuln -= 1
        
        # Rotation (A/D)
        if keys[pygame.K_a] or keys[pygame.K_LEFT]: self.angle -= 5
        if keys[pygame.K_d] or keys[pygame.K_RIGHT]: self.angle += 5
        
        # Thrust (W)
        if keys[pygame.K_w] or keys[pygame.K_UP]:
            rad = math.radians(self.angle)
            self.vel_x += math.cos(rad) * self.speed
            self.vel_y += math.sin(rad) * self.speed
            if random.random() < 0.5: play('thrust')
            
        # Physics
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
        if self.invuln > 0 and (pygame.time.get_ticks()//100) % 2 == 0: return
        
        # Ship Shape
        rad = math.radians(self.angle)
        tip = (self.x + math.cos(rad)*20, self.y + math.sin(rad)*20)
        left = (self.x + math.cos(rad + 2.5)*15, self.y + math.sin(rad + 2.5)*15)
        right = (self.x + math.cos(rad - 2.5)*15, self.y + math.sin(rad - 2.5)*15)
        
        col = (100, 255, 255)
        pygame.draw.polygon(surf, col, [tip, left, right], 2)
        
        # Shield Arc
        if self.shield_hp > 0:
            shield_col = (0, 100 + self.shield_hp*50, 255)
            # Draw arc in front
            arc_points = []
            for i in range(-40, 41, 10):
                r_arc = math.radians(self.angle + i)
                arc_points.append((self.x + math.cos(r_arc)*30, self.y + math.sin(r_arc)*30))
            if len(arc_points) > 1:
                pygame.draw.lines(surf, shield_col, False, arc_points, max(1, self.shield_hp))

class Bullet:
    def __init__(self, x, y, angle):
        self.x, self.y = x, y
        rad = math.radians(angle)
        self.vx = math.cos(rad) * 15
        self.vy = math.sin(rad) * 15
        self.life = 60 # Frames
        
    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1
        
    def draw(self, surf):
        pygame.draw.circle(surf, (255, 255, 100), (int(self.x), int(self.y)), 3)

class WallSegment:
    def __init__(self, angle, dist, thickness):
        self.angle = angle
        self.dist = dist
        self.thickness = thickness
        self.active = True
        
    def check_hit(self, bx, by):
        # Polar collision check for bullets
        d = math.hypot(bx - CENTER[0], by - CENTER[1])
        if abs(d - self.dist) < 20: # Depth match
            b_angle = math.degrees(math.atan2(by - CENTER[1], bx - CENTER[0]))
            diff = (b_angle - self.angle + 180) % 360 - 180
            if abs(diff) < 5: # Angle match (roughly 10 degrees width)
                return True
        return False

class Wave:
    def __init__(self, speed):
        self.dist = 900
        self.speed = speed
        self.segments = []
        # Create a circle of segments with random gaps
        for a in range(0, 360, 8):
            if random.random() > 0.2: # 20% chance of gap
                self.segments.append(WallSegment(a, self.dist, 8))
                
    def update(self):
        self.dist -= self.speed
        for s in self.segments: s.dist = self.dist
        
    def draw(self, surf):
        c = get_color(pygame.time.get_ticks())
        for s in self.segments:
            if not s.active: continue
            rad = math.radians(s.angle)
            x = CENTER[0] + math.cos(rad) * self.dist
            y = CENTER[1] + math.sin(rad) * self.dist
            # Draw as small tangential lines
            tx = -math.sin(rad) * 10
            ty = math.cos(rad) * 10
            pygame.draw.line(surf, c, (x-tx, y-ty), (x+tx, y+ty), 4)

class Boss:
    def __init__(self):
        self.hp = 100
        self.max_hp = 100
        self.angle = 0
        self.active = True
        
    def draw(self, surf):
        if not self.active: return
        self.angle += 2
        points = []
        radius = 80 + math.sin(pygame.time.get_ticks()*0.01)*10
        for i in range(0, 360, 45): # Octagon
            r = math.radians(i + self.angle)
            points.append((CENTER[0] + math.cos(r)*radius, CENTER[1] + math.sin(r)*radius))
        
        col = (255, int(255 * (self.hp/self.max_hp)), 50)
        pygame.draw.polygon(surf, col, points, 5)
        # Core
        pygame.draw.circle(surf, (255, 255, 255), CENTER, 30)

    def check_hit(self, bx, by):
        if not self.active: return False
        if math.hypot(bx - CENTER[0], by - CENTER[1]) < 90:
            self.hp -= 2
            if self.hp <= 0: self.active = False
            return True
        return False

# --- MAIN ---
def main():
    player = Player()
    bullets = []
    waves = []
    particles = []
    boss = None
    
    score = 0
    level = 1
    spawn_timer = 0
    
    running = True
    while running:
        # 1. Event Loop
        for e in pygame.event.get():
            if e.type == pygame.QUIT: running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                # Fire Bullet
                b = Bullet(player.x, player.y, player.angle)
                bullets.append(b)
                play('shoot')

        keys = pygame.key.get_pressed()
        player.update(keys)
        
        # 2. Spawning
        spawn_timer += 1
        
        # Boss Logic (Spawns every 5 levels)
        if level % 5 == 0 and not boss:
            boss = Boss()
            waves = [] # Clear waves for duel
            
        if boss and boss.active:
            # Boss Fight Logic
            pass 
        elif not boss:
            # Wave Logic
            rate = max(30, 100 - level * 5)
            if spawn_timer > rate:
                waves.append(Wave(2 + level * 0.2))
                spawn_timer = 0

        # 3. Updates & Collisions
        for b in bullets[:]:
            b.update()
            hit = False
            
            # Hit Boss
            if boss and boss.check_hit(b.x, b.y):
                hit = True
                play('boom')
                if not boss.active: # Boss Died
                    boss = None
                    level += 1
                    score += 500
                    play('level')
            
            # Hit Waves
            if not hit:
                for w in waves:
                    for s in w.segments:
                        if s.active and s.check_hit(b.x, b.y):
                            s.active = False # Break hole in wall
                            hit = True
                            play('break')
                            score += 10
                            break
            
            if hit or b.life <= 0: bullets.remove(b)

        for w in waves[:]:
            w.update()
            # Player Hit Check
            if player.invuln == 0:
                p_dist = math.hypot(player.x - CENTER[0], player.y - CENTER[1])
                if abs(p_dist - w.dist) < 15:
                    # Check if hitting a specific active segment
                    p_ang = math.degrees(math.atan2(player.y - CENTER[1], player.x - CENTER[0]))
                    hit_wall = False
                    for s in w.segments:
                        if s.active:
                            diff = (p_ang - s.angle + 180) % 360 - 180
                            if abs(diff) < 5: hit_wall = True
                    
                    if hit_wall:
                        if player.shield_hp > 0:
                            player.shield_hp -= 1
                            player.invuln = 60
                            play('break')
                        else:
                            # Game Over logic here (simple reset for now)
                            level = 1
                            score = 0
                            waves = []
                            player = Player()
                            play('boom')
                            
            if w.dist < 0:
                waves.remove(w)
                score += 50
                if score % 500 == 0: 
                    level += 1
                    play('level')

        # 4. Draw
        screen.fill((10, 10, 20))
        
        # Draw Background Grid (Perspective)
        t = pygame.time.get_ticks() * 0.002
        for i in range(8):
            rad = (i / 8) * 6.28 + t * 0.1
            ex = CENTER[0] + math.cos(rad) * 1000
            ey = CENTER[1] + math.sin(rad) * 1000
            pygame.draw.line(screen, (30, 30, 50), CENTER, (ex, ey), 1)

        player.draw(screen)
        for b in bullets: b.draw(screen)
        for w in waves: w.draw(screen)
        if boss: boss.draw(screen)
        
        # UI
        font = pygame.font.SysFont("consolas", 24)
        score_t = font.render(f"SCORE: {score}", True, (255, 255, 255))
        lvl_t = font.render(f"LEVEL: {level}", True, (255, 255, 255))
        screen.blit(score_t, (20, 20))
        screen.blit(lvl_t, (20, 50))
        
        # Boss HP Bar
        if boss and boss.active:
            pygame.draw.rect(screen, (50, 0, 0), (WIDTH//2 - 100, 50, 200, 20))
            pygame.draw.rect(screen, (255, 0, 0), (WIDTH//2 - 100, 50, 2 * boss.hp, 20))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()