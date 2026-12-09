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
pygame.display.set_caption("Super Wave V37 - The Omni-Build (Polished)")
clock = pygame.time.Clock()

# World surface for camera effects
world = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)

# Screen shake
shake_timer = 0
shake_intensity = 6

# ==========================================
#               AUDIO ENGINE
# ==========================================
if os.path.exists("music.mp3"):
    try:
        pygame.mixer.music.load("music.mp3")
        pygame.mixer.music.set_volume(0.5)
        pygame.mixer.music.play(-1)
    except:
        pass

def generate_noise(duration):
    n = int(44100 * duration)
    buf = array.array("h", [random.randint(-2000, 2000) for _ in range(n)])
    return pygame.mixer.Sound(buffer=buf)

def generate_tone(freq, duration):
    sample_rate = 44100
    n_samples = int(sample_rate * duration)
    buf = array.array('h', [0] * n_samples)
    period = max(1, int(sample_rate / freq))
    amp = 8000
    for i in range(n_samples):
        buf[i] = amp if (i % period) < (period // 2) else -amp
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
def draw_glow_circle(surf, pos, r, col, strength=3):
    glow = pygame.Surface((r * 4, r * 4), pygame.SRCALPHA)
    for i in range(strength, 0, -1):
        a = int(30 * (i / strength))
        pygame.draw.circle(glow, (*col, a), (r * 2, r * 2), r + i * 4)
    surf.blit(
        glow,
        (pos[0] - r * 2, pos[1] - r * 2),
        special_flags=pygame.BLEND_ADD
    )

def get_rainbow_color(offset=0):
    hue = (pygame.time.get_ticks() / 2000 + offset) % 1.0
    r, g, b = colorsys.hsv_to_rgb(hue, 1.0, 1.0)
    return (int(r * 255), int(g * 255), int(b * 255))

def draw_neon_line(surf, color, start, end, width=2):
    pygame.draw.line(surf, (*color, 40), start, end, width + 4)
    pygame.draw.line(surf, color, start, end, width)

def draw_sierpinski(surface, x, y, size, angle, color, depth):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)
    if depth == 0:
        pygame.draw.polygon(surface, color, [p1, p2, p3], 2)
    else:
        ns = size / 2
        draw_sierpinski(surface, p1[0], p1[1], ns, angle, color, depth - 1)
        draw_sierpinski(surface, p2[0], p2[1], ns, angle, color, depth - 1)
        draw_sierpinski(surface, p3[0], p3[1], ns, angle, color, depth - 1)

def draw_lightning(surface, p1, p2, color):
    if math.hypot(p1[0] - p2[0], p1[1] - p2[1]) < 15:
        pygame.draw.line(surface, color, p1, p2, 1)
        return
    mx = (p1[0] + p2[0]) / 2 + random.randint(-8, 8)
    my = (p1[1] + p2[1]) / 2 + random.randint(-8, 8)
    draw_lightning(surface, p1, (mx, my), color)
    draw_lightning(surface, (mx, my), p2, color)

def rotate_x(x, y, z, a):
    c, s = math.cos(a), math.sin(a)
    return x, y * c - z * s, y * s + z * c

def project_3d(x, y, z):
    z += FOV
    if z < 50:
        return None
    s = FOV / z
    return int(CENTER[0] + x * s), int(CENTER[1] + y * s)

# ==========================================
#               PLAYER
# ==========================================
class Player:
    def __init__(self):
        self.x, self.y = CENTER
        self.angle = 270
        self.vel_x = self.vel_y = 0
        self.speed = 0.5
        self.friction = 0.95
        self.shield_hp = 3
        self.weapon_level = 1
        self.invuln = 0
        self.trail = []

    def update(self, keys):
        if self.invuln > 0:
            self.invuln -= 1

        if keys[pygame.K_a] or keys[pygame.K_LEFT]:
            self.angle -= 5
        if keys[pygame.K_d] or keys[pygame.K_RIGHT]:
            self.angle += 5

        r = math.radians(self.angle)
        if keys[pygame.K_w] or keys[pygame.K_UP]:
            self.vel_x += math.cos(r) * self.speed
            self.vel_y += math.sin(r) * self.speed

        self.x += self.vel_x
        self.y += self.vel_y
        self.vel_x *= self.friction
        self.vel_y *= self.friction

        self.x %= WIDTH
        self.y %= HEIGHT

        self.trail.append((self.x, self.y))
        if len(self.trail) > 15:
            self.trail.pop(0)

    def draw(self, surf):
        for i, p in enumerate(self.trail):
            a = int(120 * i / len(self.trail))
            t = pygame.Surface((6, 6), pygame.SRCALPHA)
            pygame.draw.circle(t, (0, 255, 255, a), (3, 3), 3)
            surf.blit(t, (p[0] - 3, p[1] - 3))

        col = (0, 255, 255)
        draw_glow_circle(surf, (int(self.x), int(self.y)), 12, col, 4)
        draw_sierpinski(surf, self.x, self.y, 25, self.angle, col, 2)

# ==========================================
#               PROJECTILE
# ==========================================
class Projectile:
    def __init__(self, x, y, angle):
        r = math.radians(angle)
        self.x, self.y = x, y
        self.vx = math.cos(r) * 18
        self.vy = math.sin(r) * 18
        self.life = 50

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= 1

    def draw(self, surf):
        draw_glow_circle(surf, (int(self.x), int(self.y)), 6, (255, 255, 100), 2)

# ==========================================
#               ENEMY (TriangleChaser)
# ==========================================
class TriangleChaser:
    def __init__(self, px, py):
        a = random.uniform(0, math.tau)
        self.x = px + math.cos(a) * 800
        self.y = py + math.sin(a) * 800
        self.angle = 0
        self.active = True

    def update(self, px, py):
        a = math.atan2(py - self.y, px - self.x)
        self.x += math.cos(a) * 4
        self.y += math.sin(a) * 4
        self.angle += 5

    def draw(self, surf):
        col = (255, 50, 50)
        draw_glow_circle(surf, (int(self.x), int(self.y)), 14, col, 3)
        draw_sierpinski(surf, self.x, self.y, 30, self.angle, col, 1)

    def check_hit(self, bx, by):
        if math.hypot(bx - self.x, by - self.y) < 30:
            self.active = False
            return True
        return False

    def check_col(self, px, py):
        return math.hypot(px - self.x, py - self.y) < 30

# ==========================================
#               MAIN LOOP
# ==========================================
def main():
    global shake_timer

    player = Player()
    bullets = []
    enemies = []
    font = pygame.font.SysFont("consolas", 24)
    running = True

    while running:
        for e in pygame.event.get():
            if e.type == pygame.QUIT:
                running = False
            if e.type == pygame.KEYDOWN and e.key == pygame.K_SPACE:
                bullets.append(Projectile(player.x, player.y, player.angle))
                SOUNDS['shoot'].play()

        keys = pygame.key.get_pressed()
        player.update(keys)

        if random.random() < 0.02:
            enemies.append(TriangleChaser(player.x, player.y))

        for b in bullets[:]:
            b.update()
            for en in enemies:
                if en.check_hit(b.x, b.y):
                    shake_timer = 8
                    SOUNDS['break'].play()
            if b.life <= 0:
                bullets.remove(b)

        enemies = [e for e in enemies if e.active]

        # -------- DRAW --------
        world.fill((10, 5, 20))

        for e in enemies:
            e.draw(world)
        for b in bullets:
            b.draw(world)
        player.draw(world)

        if shake_timer > 0:
            shake_timer -= 1
            ox = random.randint(-shake_intensity, shake_intensity)
            oy = random.randint(-shake_intensity, shake_intensity)
        else:
            ox = oy = 0

        screen.blit(world, (ox, oy))

        fade = pygame.Surface((WIDTH, HEIGHT))
        fade.set_alpha(20)
        fade.fill((5, 0, 10))
        screen.blit(fade, (0, 0))

        pygame.display.flip()
        clock.tick(FPS)

    pygame.quit()

if __name__ == "__main__":
    main()
