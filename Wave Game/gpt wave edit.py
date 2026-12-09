import pygame
import math
import random
import colorsys
import os
import array

# ==========================================
#               CONSTANTS
# ==========================================
WIDTH, HEIGHT = 1000, 800
FPS = 60
CENTER = (WIDTH // 2, HEIGHT // 2)
FOV = 800

# ==========================================
#               INIT
# ==========================================
pygame.init()
pygame.mixer.init(frequency=44100, size=-16, channels=2, buffer=1024)
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave V37 – Visual Polish")
clock = pygame.time.Clock()

world = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)

# ==========================================
#               AUDIO
# ==========================================
if os.path.exists("music.mp3"):
    try:
        pygame.mixer.music.load("music.mp3")
        pygame.mixer.music.set_volume(0.5)
        pygame.mixer.music.play(-1)
    except:
        pass

def tone(freq, dur):
    sr = 44100
    n = int(sr * dur)
    buf = array.array('h', [0] * n)
    amp = 8000
    period = sr // freq
    for i in range(n):
        buf[i] = amp if (i % period) < (period // 2) else -amp
    return pygame.mixer.Sound(buffer=buf)

SOUNDS = {
    "shoot": tone(900, 0.1),
    "hit": tone(1200, 0.05),
    "boom": tone(200, 0.3),
    "power": tone(1500, 0.2),
    "level": tone(2200, 0.4)
}

# ==========================================
#               VISUAL UTILS
# ==========================================
def draw_glow_circle(surf, pos, r, col, strength=3):
    glow = pygame.Surface((r*4, r*4), pygame.SRCALPHA)
    for i in range(strength, 0, -1):
        a = int(30 * (i/strength))
        pygame.draw.circle(glow, (*col, a), (r*2, r*2), r + i*4)
    surf.blit(glow, (pos[0]-r*2, pos[1]-r*2), pygame.BLEND_ADD)

def draw_neon_line(s, c, p1, p2, w=2):
    pygame.draw.line(s, (*c, 40), p1, p2, w+4)
    pygame.draw.line(s, c, p1, p2, w)

def draw_sierpinski(s, x, y, size, ang, col, d):
    r = math.radians(ang)
    pts = [
        (x + math.cos(r) * size, y + math.sin(r) * size),
        (x + math.cos(r + 2.094) * size, y + math.sin(r + 2.094) * size),
        (x + math.cos(r + 4.188) * size, y + math.sin(r + 4.188) * size)
    ]
    if d == 0:
        pygame.draw.polygon(s, col, pts, 2)
    else:
        for p in pts:
            draw_sierpinski(s, p[0], p[1], size/2, ang, col, d-1)

# ==========================================
#               PLAYER
# ==========================================
class Player:
    def __init__(self):
        self.x, self.y = CENTER
        self.angle = 270
        self.vx = self.vy = 0
        self.speed = 0.5
        self.friction = 0.95
        self.weapon = 1
        self.shield = 3
        self.invuln = 0
        self.trail = []

    def update(self, k):
        if self.invuln > 0:
            self.invuln -= 1

        if k[pygame.K_a]: self.angle -= 5
        if k[pygame.K_d]: self.angle += 5

        r = math.radians(self.angle)
        if k[pygame.K_w]:
            self.vx += math.cos(r) * self.speed
            self.vy += math.sin(r) * self.speed

        self.x += self.vx
        self.y += self.vy
        self.vx *= self.friction
        self.vy *= self.friction

        self.x %= WIDTH
        self.y %= HEIGHT

        self.trail.append((self.x, self.y))
        if len(self.trail) > 15:
            self.trail.pop(0)

    def draw(self, s):
        for i, p in enumerate(self.trail):
            a = int(100 * i/len(self.trail))
            surf = pygame.Surface((6,6), pygame.SRCALPHA)
            pygame.draw.circle(surf, (0,255,255,a), (3,3), 3)
            s.blit(surf, (p[0]-3, p[1]-3))

        col = (0,255,255)
        draw_glow_circle(s, (int(self.x),int(self.y)), 12, col, 4)
        draw_sierpinski(s, self.x, self.y, 25, self.angle, col, 2)

# ==========================================
#               PROJECTILE
# ==========================================
class Bullet:
    def __init__(self, x, y, a):
        r = math.radians(a)
        self.x, self.y = x, y
        self.vx = math.cos(r) * 18
        self.vy = math.sin(r) * 18
        self.life = 50

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1

    def draw(self, s):
        draw_glow_circle(s, (int(self.x),int(self.y)), 6, (255,255,100), 2)

# ==========================================
#               ENEMY
# ==========================================
class TriangleEnemy:
    def __init__(self, px, py):
        a = random.uniform(0, 6.28)
        self.x = px + math.cos(a)*700
        self.y = py + math.sin(a)*700
        self.active = True
        self.angle = 0

    def update(self, px, py):
        a = math.atan2(py-self.y, px-self.x)
        self.x += math.cos(a)*3
        self.y += math.sin(a)*3
        self.angle += 4

    def draw(self, s):
        draw_glow_circle(s, (int(self.x),int(self.y)), 14, (255,50,50), 3)
        draw_sierpinski(s, self.x, self.y, 25, self.angle, (255,50,50), 1)

    def hit(self, bx, by):
        if math.hypot(bx-self.x, by-self.y) < 30:
            self.active = False
            return True
        return False

# ==========================================
#               MAIN
# ==========================================
def main():
    player = Player()
    bullets = []
    enemies = []
    font = pygame.font.SysFont("consolas", 24)
    shake = 0

    running = True
    while running:
        for e in pygame.event.get():
            if e.type == pygame.QUIT:
                running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                bullets.append(Bullet(player.x, player.y, player.angle))
                SOUNDS["shoot"].play()

        k = pygame.key.get_pressed()
        player.update(k)

        if random.random() < 0.02:
            enemies.append(TriangleEnemy(player.x, player.y))

        for b in bullets[:]:
            b.update()
            for e in enemies:
                if e.hit(b.x, b.y):
                    shake = 10
                    SOUNDS["hit"].play()
            if b.life <= 0:
                bullets.remove(b)

        enemies = [e for e in enemies if e.active]

        world.fill((10,5,20))
        for e in enemies: e.draw(world)
        for b in bullets: b.draw(world)
        player.draw(world)

        if shake > 0:
            shake -= 1
            ox = random.randint(-6,6)
            oy = random.randint(-6,6)
        else:
            ox = oy = 0

        screen.blit(world, (ox, oy))

        fade = pygame.Surface((WIDTH, HEIGHT))
        fade.set_alpha(20)
        fade.fill((5,0,10))
        screen.blit(fade, (0,0))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()
