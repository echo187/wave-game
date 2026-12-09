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
# Buffer size increased to reduce audio crackle
pygame.mixer.init(frequency=44100, size=-16, channels=2, buffer=1024) 
screen = pygame.display.set_mode((WIDTH, HEIGHT))
pygame.display.set_caption("Super Wave - Master Arcade Ver")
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
            if (i % period) < (period // 2):
                val = amplitude
            else:
                val = -amplitude
            decay = (n_samples - i) / n_samples
            buf[i] = int(val * decay)
        return pygame.mixer.Sound(buffer=buf)
    except:
        return None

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
    except:
        return None

# --- MUSIC SEQUENCER ---
class MusicSequencer:
    def __init__(self):
        # Dark Sci-Fi Bassline Notes
        self.notes = {
            'C2': generate_square_wave(65.41, 0.2, 0.2),
            'Eb2': generate_square_wave(77.78, 0.2, 0.2),
            'G2': generate_square_wave(98.00, 0.2, 0.2),
            'C3': generate_square_wave(130.81, 0.2, 0.15)
        }
        self.pattern = ['C2', 'C2', 'Eb2', 'G2', 'C2', 'G2', 'Eb2', 'C3']
        self.beat_index = 0
        self.timer = 0
        self.tempo = 10 

    def update(self, game_active):
        if not game_active: return
        self.timer += 1
        if self.timer >= self.tempo:
            self.timer = 0
            note_name = self.pattern[self.beat_index]
            if self.notes.get(note_name):
                self.notes[note_name].play()
            self.beat_index = (self.beat_index + 1) % len(self.pattern)

    def set_speed_by_level(self, level):
        self.tempo = max(6, 14 - level)

# Load SFX
print("Synthesizing Audio...")
SOUNDS = {
    'score': generate_square_wave(880, 0.1, 0.1),
    'level_up': generate_square_wave(1200, 0.4, 0.2),
    'hit': generate_noise(0.3, 0.3), 
    'crash': generate_noise(1.0, 0.4),
    'start': generate_square_wave(440, 0.3, 0.3)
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

def get_level_color(level):
    time_val = pygame.time.get_ticks() / 5000
    if level == 1:
        hue = (time_val % 0.3) + 0.5 
        saturation, brightness = 0.7, 0.1
    elif level == 2:
        hue = (time_val % 0.1) 
        saturation, brightness = 0.9, 0.12
    else:
        hue = (time_val % 0.2) + 0.3
        saturation, brightness = 0.9, 0.12
    r, g, b = colorsys.hsv_to_rgb(hue, saturation, brightness) 
    return (int(r*255), int(g*255), int(b*255))

def load_high_score():
    if os.path.exists("highscore.txt"):
        try:
            with open("highscore.txt", "r") as f: return int(f.read())
        except: return 0
    return 0

def save_high_score(score):
    try:
        with open("highscore.txt", "w") as f: f.write(str(score))
    except: pass 

# --- 3D MATH HELPERS ---
def rotate_x(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x, y * c - z * s, y * s + z * c

def rotate_z(x, y, z, angle):
    c, s = math.cos(angle), math.sin(angle)
    return x * c - y * s, x * s + y * c, z

def project_3d_point(x, y, z):
    z_depth = z + FOV 
    if z_depth < 50: return None, None, None
    scale = FOV / z_depth
    screen_x = CENTER[0] + x * scale
    screen_y = CENTER[1] + y * scale
    if abs(screen_x) > 5000 or abs(screen_y) > 5000: return None, None, None
    return (int(screen_x), int(screen_y)), scale, z_depth

# --- Fractal Player ---
def draw_sierpinski(surface, x, y, size, angle, color, depth, solid=False):
    rad = math.radians(angle)
    p1 = (x + math.cos(rad) * size, y + math.sin(rad) * size)
    p2 = (x + math.cos(rad + 2.094) * size, y + math.sin(rad + 2.094) * size)
    p3 = (x + math.cos(rad + 4.188) * size, y + math.sin(rad + 4.188) * size)

    if depth == 0:
        if solid: pygame.draw.polygon(surface, color, [p1, p2, p3])
        else:
            pygame.draw.polygon(surface, color, [p1, p2, p3], 1)
            s = pygame.Surface((WIDTH, HEIGHT), pygame.SRCALPHA)
            fill_color = (*color, 50)
            pygame.draw.polygon(s, fill_color, [p1, p2, p3])
            surface.blit(s, (0,0))
    else:
        new_size = size / 2
        for i in range(3):
            offset = i * 2.094
            draw_sierpinski(surface, x + math.cos(rad + offset) * new_size, y + math.sin(rad + offset) * new_size, new_size, angle, color, depth - 1, solid)

# --- Sacred Torus ---
class SacredTorus:
    def __init__(self):
        self.major_radius = 580 
        self.minor_radius = 280 
        self.num_strands = 8     
        self.wraps_per_torus = 5  
        self.points_per_strand = 80 # Optimized point count

    def draw_strand(self, surface, start_theta, direction, rot_z, tilt_x, flow_offset, strand_hue, morph_value):
        points_2d = []
        colors = []
        radii = [] 

        for i in range(self.points_per_strand + 1):
            t = i / self.points_per_strand
            theta = start_theta + (t * math.pi * 2) + rot_z
            phi = (t * math.pi * 2 * self.wraps_per_torus * direction) + flow_offset

            x = (self.major_radius + self.minor_radius * math.cos(phi)) * math.cos(theta)
            y = (self.major_radius + self.minor_radius * math.cos(phi)) * math.sin(theta)
            z = self.minor_radius * math.sin(phi)
            
            x, y, z = rotate_x(x, y, z, tilt_x)
            screen_pos, scale, z_depth = project_3d_point(x, y, z)
            
            if screen_pos is None: 
                if len(points_2d) > 1: self.render_hybrid(surface, points_2d, colors, radii, morph_value)
                points_2d, colors, radii = [], [], []
                continue

            norm_z = (z_depth + 200) / 800
            brightness = max(0.2, min(1.0, 1.0 - norm_z*0.7)) 
            final_hue = (strand_hue + pygame.time.get_ticks() * 0.0001) % 1.0
            r, g, b = colorsys.hsv_to_rgb(final_hue, 1.0, brightness)
            
            points_2d.append(screen_pos)
            colors.append((int(r*255), int(g*255), int(b*255)))
            radii.append(max(1, int(1.5 * scale)))
            
        if len(points_2d) > 1: self.render_hybrid(surface, points_2d, colors, radii, morph_value)

    def render_hybrid(self, surface, points, colors, radii, morph):
        if morph > 0.1:
            for i in range(len(points) - 1):
                c = colors[i]
                line_c = (int(c[0] * morph), int(c[1] * morph), int(c[2] * morph))
                thickness = 3 if line_c[1] > 100 else 1
                pygame.draw.line(surface, line_c, points[i], points[i+1], thickness)
        
        dot_intensity = 1.0 - morph
        if dot_intensity > 0.1:
            for i in range(len(points)):
                c = colors[i]
                dot_c = (int(c[0] * dot_intensity), int(c[1] * dot_intensity), int(c[2] * dot_intensity))
                pygame.draw.circle(surface, dot_c, points[i], radii[i]+1)

    def draw(self, surface, camera_angle):
        rot_z = math.radians(camera_angle * 0.5)
        flow_offset = pygame.time.get_ticks() * 0.0003
        tilt_x = 0.4 
        
        time_factor = pygame.time.get_ticks() * 0.0003 
        morph_value = (math.sin(time_factor) + 1) / 2
        if morph_value > 0.8: morph_value = 1.0
        if morph_value < 0.2: morph_value = 0.0

        for i in range(self.num_strands):
            start_theta = (math.pi * 2 * i) / self.num_strands
            strand_hue = i / self.num_strands
            self.draw_strand(surface, start_theta, 1, rot_z, tilt_x, flow_offset, strand_hue, morph_value)
            self.draw_strand(surface, start_theta + 0.1, -1, rot_z, tilt_x, flow_offset, (strand_hue + 0.5)%1.0, morph_value)

# --- Game Entities ---
class Particle:
    def __init__(self, x, y, color):
        self.x, self.y, self.color = x, y, color
        angle = random.uniform(0, 6.28)
        speed = random.uniform(0.5, 3.0)
        self.vx, self.vy = math.cos(angle) * speed, math.sin(angle) * speed
        self.life, self.decay = 255, random.randint(4, 10)

    def update(self):
        self.x += self.vx
        self.y += self.vy
        self.life -= self.decay

    def draw(self, surface):
        if self.life > 0:
            fade = self.life / 255
            c = (int(self.color[0]*fade), int(self.color[1]*fade), int(self.color[2]*fade))
            pygame.draw.rect(surface, c, (self.x, self.y, 3, 3))

class GameState:
    def __init__(self):
        self.camera_angle, self.rotation_speed = 0, 1.0
        self.difficulty_multiplier, self.last_gap_angle = 1.0, 0
        self.level, self.lives = 1, 3
        self.invulnerable_timer, self.screen_shake, self.flash_alpha = 0, 0, 0

    def update(self, score):
        if self.invulnerable_timer > 0: self.invulnerable_timer -= 1
        
        new_level = (score // 10) + 1
        if new_level > self.level:
            self.level = new_level
            self.flash_alpha = 200
            play_sound('level_up')
            self.difficulty_multiplier += 0.2 
        
        self.camera_angle += self.rotation_speed
        self.difficulty_multiplier = min(4.5, self.difficulty_multiplier + 0.0002)
        if self.screen_shake > 0: self.screen_shake -= 1
        if self.flash_alpha > 0: self.flash_alpha -= 5

class Player:
    def __init__(self): self.angle = 0
    def update(self, direction, focus_mode):
        speed = 6 if not focus_mode else 3
        self.angle = (self.angle + direction * speed) % 360
    
    def get_tip_position(self, camera_angle):
        rad = math.radians(self.angle + camera_angle)
        return CENTER[0] + math.cos(rad) * BASE_PLAYER_DIST, CENTER[1] + math.sin(rad) * BASE_PLAYER_DIST

    def draw(self, surface, camera_angle, is_invulnerable):
        if is_invulnerable and (pygame.time.get_ticks() % 100 < 50): return 
        visual_angle = self.angle + camera_angle
        px, py = self.get_tip_position(camera_angle)
        draw_sierpinski(surface, px, py, 20, visual_angle, get_rainbow_color(0.5), 2)

class WaveWall:
    def __init__(self, difficulty, last_gap_angle):
        self.radius, self.speed = 900, 4 * difficulty
        self.gap_size = max(30, 70 - (difficulty * 5))
        self.gap_angle = (last_gap_angle + random.randint(-60, 60)) % 360
        self.frequency, self.amplitude = random.choice([3, 5, 8, 13]), random.randint(15, 30)
        self.phase, self.phase_speed = 0, random.choice([-0.05, 0.05])
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.phase += self.phase_speed 

    def draw(self, surface, camera_angle):
        points = []
        base_c = get_rainbow_color(self.color_offset)
        dark_c = (max(0, base_c[0]-100), max(0, base_c[1]-100), max(0, base_c[2]-100))
        
        for angle in range(0, 360, 3):
            angle_diff = (angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) < self.gap_size // 2: continue 
            
            rad = math.radians(angle + camera_angle)
            prox = 1 + ((300 - self.radius) / 300) if self.radius < 300 else 1.0
            wave = math.sin(math.radians(angle) * self.frequency + self.phase) * (self.amplitude * prox)
            
            x = CENTER[0] + math.cos(rad) * (self.radius + wave)
            y = CENTER[1] + math.sin(rad) * (self.radius + wave)
            points.append((x, y))

        if len(points) > 1:
            segment = []
            for i in range(len(points) - 1):
                p1, p2 = points[i], points[i+1]
                if math.hypot(p1[0]-p2[0], p1[1]-p2[1]) > 50:
                    self.draw_segment(surface, segment, base_c, dark_c)
                    segment = []
                else:
                    segment.append(p1)
                    if i == len(points) - 2: 
                        segment.append(p2)
                        self.draw_segment(surface, segment, base_c, dark_c)

    def draw_segment(self, surface, points, base_c, dark_c):
        if len(points) < 2: return
        pygame.draw.lines(surface, dark_c, False, points, 9)
        pygame.draw.lines(surface, base_c, False, points, 5)
        pygame.draw.lines(surface, (255, 255, 255), False, points, 2)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed:
            angle_diff = (player_angle - self.gap_angle + 180) % 360 - 180
            if abs(angle_diff) > self.gap_size // 2: return True
        return False

class AsteroidSwarm:
    def __init__(self, difficulty):
        self.radius = 900
        self.speed = 4.0 * difficulty 
        self.asteroids = [random.randint(0, 360) for _ in range(random.randint(3, 5))]
        self.rotation = 0 
        self.color_offset = random.random()

    def update(self):
        self.radius -= self.speed
        self.rotation += 0.05 

    def draw(self, surface, camera_angle):
        rock_color = get_rainbow_color(self.color_offset)
        for angle in self.asteroids:
            rad = math.radians(angle + camera_angle)
            x, y = CENTER[0] + math.cos(rad) * self.radius, CENTER[1] + math.sin(rad) * self.radius
            pygame.draw.circle(surface, (100, 0, 0), (int(x), int(y)), 35, 1) # Tracer
            draw_sierpinski(surface, x, y, 30, angle + camera_angle + math.degrees(self.rotation), rock_color, 1, solid=True)

    def check_collision(self, player_angle):
        if abs(self.radius - BASE_PLAYER_DIST) < self.speed + 10: 
            for rock_angle in self.asteroids:
                if abs((player_angle - rock_angle + 180) % 360 - 180) < 20: return True
        return False

def draw_metatrons_cube_3d(surface, camera_angle, bg_color):
    r_base, g_base, b_base = min(255, bg_color[0]+40), min(255, bg_color[1]+40), min(255, bg_color[2]+40)
    pulse = 100 + math.sin(pygame.time.get_ticks() * 0.002) * 10
    
    nodes_3d = [(0,0,0)]
    for r_mult in [1, 2]:
        for i in range(0, 360, 60):
            rad = math.radians(i)
            nodes_3d.append((math.cos(rad)*pulse*r_mult, math.sin(rad)*pulse*r_mult, 0))
            
    projected = []
    cam_rad, tilt_rad = math.radians(camera_angle), 0.5 
    for x,y,z in nodes_3d:
        rx, ry, rz = rotate_z(x, y, z, cam_rad)
        rx, ry, rz = rotate_x(rx, ry, rz, tilt_rad)
        screen_pos, scale, z_depth = project_3d_point(rx, ry, rz)
        if screen_pos: projected.append((screen_pos, z_depth, (x,y,z)))

    for i in range(len(projected)):
        for j in range(i + 1, len(projected)):
            p1_pos, z1, orig1 = projected[i]
            p2_pos, z2, orig2 = projected[j]
            if math.hypot(orig1[0]-orig2[0], orig1[1]-orig2[1]) < pulse * 2.1:
                col = (int(r_base), int(g_base), int(b_base))
                pygame.draw.line(surface, col, p1_pos, p2_pos, 2 if z1 > 0 else 1)
    
    for pos, z, _ in projected:
        col = (int(r_base), int(g_base), int(b_base))
        pygame.draw.circle(surface, col, pos, max(2, int((pulse/3) * (FOV / (z + FOV)))), 2)

def main():
    player, obstacles, particles = Player(), [], []
    game_state, torus, music = GameState(), SacredTorus(), MusicSequencer()
    score, high_score = 0, load_high_score()
    
    font = pygame.font.SysFont("consolas", 30, bold=True)
    big_font = pygame.font.SysFont("consolas", 60, bold=True)
    small_font = pygame.font.SysFont("consolas", 20)
    
    running, in_menu, game_over = True, True, False
    spawn_timer, particle_timer = 0, 0

    while running:
        for event in pygame.event.get():
            if event.type == pygame.QUIT: running = False
            if event.type == pygame.KEYDOWN and event.key == pygame.K_SPACE:
                if in_menu or game_over:
                    in_menu, game_over = False, False
                    obstacles, particles, score = [], [], 0
                    game_state = GameState()
                    play_sound('start')

        if not in_menu and not game_over:
            keys = pygame.key.get_pressed()
            direction = -1 if (keys[pygame.K_LEFT] or keys[pygame.K_a]) else (1 if (keys[pygame.K_RIGHT] or keys[pygame.K_d]) else 0)
            player.update(direction, keys[pygame.K_LSHIFT] or keys[pygame.K_RSHIFT])
            game_state.update(score)
            
            music.set_speed_by_level(game_state.level)
            music.update(True)

            particle_timer += 1
            if particle_timer > 2:
                particles.append(Particle(*player.get_tip_position(game_state.camera_angle), get_rainbow_color(0.5)))
                particle_timer = 0

            spawn_timer += 1
            if spawn_timer > max(20, 80 / game_state.difficulty_multiplier):
                if game_state.level == 1: obstacles.append(WaveWall(game_state.difficulty_multiplier, game_state.last_gap_angle))
                elif game_state.level == 2: obstacles.append(AsteroidSwarm(game_state.difficulty_multiplier))
                else: obstacles.append(random.choice([WaveWall, AsteroidSwarm])(game_state.difficulty_multiplier, game_state.last_gap_angle) if isinstance(obstacles[-1], WaveWall) else WaveWall(game_state.difficulty_multiplier, game_state.last_gap_angle))
                if isinstance(obstacles[-1], WaveWall): game_state.last_gap_angle = obstacles[-1].gap_angle
                spawn_timer, score = 0, score + 1
                play_sound('score')

            for obs in obstacles[:]:
                obs.update()
                if game_state.invulnerable_timer == 0 and obs.check_collision(player.angle):
                    game_state.lives -= 1
                    game_state.screen_shake, game_state.invulnerable_timer = 30, 120
                    play_sound('hit')
                    obstacles.clear() # Clear screen on hit
                    for _ in range(50): particles.append(Particle(*player.get_tip_position(game_state.camera_angle), (255, 255, 255)))
                    if game_state.lives <= 0:
                        game_over = True
                        play_sound('crash')
                        if score > high_score:
                            high_score = score
                            save_high_score(high_score)
                if obs.radius < 0: obstacles.remove(obs)

        for p in particles[:]:
            p.update()
            if p.life <= 0: particles.remove(p)

        shake_x = random.randint(-5, 5) if game_state.screen_shake > 0 else 0
        shake_y = random.randint(-5, 5) if game_state.screen_shake > 0 else 0
        
        screen.fill(get_level_color(game_state.level))
        draw_metatrons_cube_3d(screen, game_state.camera_angle, get_level_color(game_state.level))
        torus.draw(screen, game_state.camera_angle)
        for p in particles: p.draw(screen)
        for obs in obstacles: obs.draw(screen, game_state.camera_angle)
        
        if not in_menu and not game_over:
            player.draw(screen, game_state.camera_angle, game_state.invulnerable_timer > 0)
        
        if game_state.flash_alpha > 0:
            s = pygame.Surface((WIDTH, HEIGHT))
            s.fill((255,255,255))
            s.set_alpha(game_state.flash_alpha)
            screen.blit(s, (0,0))

        if not in_menu:
            screen.blit(font.render(f"SCORE: {score}", True, get_rainbow_color()), (20 + shake_x, 20 + shake_y))
            screen.blit(small_font.render(f"HI: {high_score}", True, (200, 200, 200)), (20 + shake_x, 60 + shake_y))
            screen.blit(small_font.render(f"LVL {game_state.level}", True, (200, 200, 200)), (WIDTH - 150 + shake_x, 70 + shake_y))
            for i in range(game_state.lives): pygame.draw.circle(screen, (255, 50, 50), (WIDTH - 40 - (i*30), 40), 10)

        if in_menu:
            s = pygame.Surface((WIDTH, HEIGHT))
            s.fill((0,0,0))
            s.set_alpha(150)
            screen.blit(s, (0,0))
            screen.blit(big_font.render("SUPER WAVE", True, get_rainbow_color()), (WIDTH//2 - 150, HEIGHT//2 - 50))
            screen.blit(font.render("PRESS SPACE TO START", True, (255,255,255)), (WIDTH//2 - 150, HEIGHT//2 + 20))
            screen.blit(small_font.render(f"HIGH SCORE: {high_score}", True, (200,200,200)), (WIDTH//2 - 80, HEIGHT//2 + 70))

        if game_over:
            screen.blit(big_font.render("GAME OVER", True, (255, 50, 50)), (WIDTH//2 - 140 + shake_x, HEIGHT//2 - 40 + shake_y))
            screen.blit(font.render(f"FINAL SCORE: {score}", True, (255,255,255)), (WIDTH//2 - 110, HEIGHT//2 + 20))
            screen.blit(small_font.render("PRESS SPACE TO REBOOT", True, (200,200,200)), (WIDTH//2 - 110, HEIGHT//2 + 60))

        pygame.display.flip()
        clock.tick(FPS)
    pygame.quit()

if __name__ == "__main__":
    main()