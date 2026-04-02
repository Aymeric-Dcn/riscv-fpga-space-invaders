#include "system.h"

#define SCREEN_W            640
#define SCREEN_H            480

/* ligne aliens normaux */
#define ALIEN1_W            100
#define ALIEN1_H            74
#define ALIEN1_SPACING      110

/* ligne octopus */
#define ALIEN2_W            100
#define ALIEN2_H            78
#define ALIEN2_SPACING      110

/* shooter */
#define SHOOTER_W           70
#define SHOOTER_H           32

#define ALIEN_FORMATION_W    (ALIEN1_W + 4 * ALIEN1_SPACING)
#define ALIEN_X_MIN          0
#define ALIEN_X_MAX          (SCREEN_W - ALIEN_FORMATION_W)   /* 640 - 540 = 100 */
#define OCTOPUS_X_MAX        99                               /* doit matcher le clamp hard */
/* laser joueur : 10x39 up x2 */
#define LASER_W             20
#define LASER_H             78

/* laser alien : 10x28 up x2 */
#define ALIEN_LASER_W       20
#define ALIEN_LASER_H       56

#define HIDE_POS            700

#define _BTNU_MODE   GPIOC.MODEbits.P0
#define BTNU         GPIOC.IDRbits.P0

#define _BTNL_MODE   GPIOC.MODEbits.P1
#define BTNL         GPIOC.IDRbits.P1

#define _BTNR_MODE   GPIOC.MODEbits.P2
#define BTNR         GPIOC.IDRbits.P2

#define _BTND_MODE   GPIOC.MODEbits.P3
#define BTND         GPIOC.IDRbits.P3

enum {
    EASY = 0,
    MEDIUM = 1,
    HARD = 2,
    HARDCORE = 3,
    IMPOSSIBLE = 4
};

int TIMER_FLAG = 0;

static int alien_step_phase = 0;

static void timer_clock_cb(int code)
{
    TIMER_FLAG = 1;
    (void)code;
}

static int clamp_int(int v, int vmin, int vmax)
{
    if (v < vmin) return vmin;
    if (v > vmax) return vmax;
    return v;
}

static int abs_int(int x)
{
    return (x < 0) ? -x : x;
}

static int rects_overlap(int ax, int ay, int aw, int ah,
                         int bx, int by, int bw, int bh)
{
    if (ax + aw <= bx) return 0;
    if (bx + bw <= ax) return 0;
    if (ay + ah <= by) return 0;
    if (by + bh <= ay) return 0;
    return 1;
}

static int any_button_pressed(void)
{
    return (BTNU || BTNL || BTNR || BTND);
}

static void display_score_7seg(unsigned int score)
{
    unsigned int units;
    unsigned int tens;
    unsigned int hundreds;
    unsigned int thousands;

    if (score > 9999)
    {
        score = 9999;
    }

    units     = score % 10;
    tens      = (score / 10) % 10;
    hundreds  = (score / 100) % 10;
    thousands = (score / 1000) % 10;

    /* REG1 à gauche, REG4 à droite */
    MY_PERIPH.REG1 = thousands;
    MY_PERIPH.REG2 = hundreds;
    MY_PERIPH.REG3 = tens;
    MY_PERIPH.REG4 = units;
}

static void apply_difficulty(int difficulty,
                             int *alien_speed,
                             int *alien_shot_period,
                             int *player_shot_period,
                             int *shooter_hp_init)
{
    switch (difficulty)
    {
        case EASY:
            *alien_speed = 1;
            *alien_shot_period = 120;
            *player_shot_period = 10;
            *shooter_hp_init = 5;
            break;

        case MEDIUM:
            *alien_speed = 2;
            *alien_shot_period = 90;
            *player_shot_period = 12;
            *shooter_hp_init = 3;
            break;

        case HARD:
            *alien_speed = 3;
            *alien_shot_period = 70;
            *player_shot_period = 14;
            *shooter_hp_init = 2;
            break;

        case HARDCORE:
            *alien_speed = 4;
            *alien_shot_period = 50;
            *player_shot_period = 16;
            *shooter_hp_init = 1;
            break;

        default:
            *alien_speed = 6;
            *alien_shot_period = 30;
            *player_shot_period = 20;
            *shooter_hp_init = 1;
            break;
    }
}

static void show_title_screen(void)
{
    VGA.TITLE_ENABLE = 1;
    VGA.GAMEOVER_ENABLE = 0;
    VGA.WIN_ENABLE = 0;
}

static void show_game_over_screen(void)
{
    VGA.TITLE_ENABLE = 0;
    VGA.GAMEOVER_ENABLE = 1;
    VGA.WIN_ENABLE = 0;
}

static void show_win_screen(void)
{
    VGA.TITLE_ENABLE = 0;
    VGA.GAMEOVER_ENABLE = 0;
    VGA.WIN_ENABLE = 1;
}

static void hide_all_overlay_screens(void)
{
    VGA.TITLE_ENABLE = 0;
    VGA.GAMEOVER_ENABLE = 0;
    VGA.WIN_ENABLE = 0;
}

static void reset_game(
    int difficulty,
    int *alien1_base_x, int *alien1_base_y,
    int *alien2_base_x, int *alien2_base_y,
    int *alien_dir,
    int *alien_speed,
    int *alien_shot_period,
    int *player_shot_period,
    int *shooter_x, int *shooter_y,
    int *shooter_hp, int *shooter_alive,
    int *laser_x, int *laser_y, int *laser_active,
    int *alien_laser_x, int *alien_laser_y, int *alien_laser_active,
    int *alien_shot_timer, int *player_shot_timer,
    unsigned int *score, int *game_over, int *game_win,
    int *reset_delay, int *wait_release)
{
    int shooter_hp_init;

    apply_difficulty(difficulty,
                     alien_speed,
                     alien_shot_period,
                     player_shot_period,
                     &shooter_hp_init);

    *alien1_base_x = 40;
    *alien1_base_y = 50;

    *alien2_base_x = 55;
    *alien2_base_y = 140;

    *alien_dir = 1;

    VGA.ALIEN1_ENABLE = 0x1F;
    VGA.ALIEN4_ENABLE = 0x1F;

    *shooter_x = (SCREEN_W - SHOOTER_W) / 2;
    *shooter_y = SCREEN_H - SHOOTER_H;
    *shooter_hp = shooter_hp_init;
    *shooter_alive = 1;

    *laser_x = HIDE_POS;
    *laser_y = HIDE_POS;
    *laser_active = 0;

    *alien_laser_x = HIDE_POS;
    *alien_laser_y = HIDE_POS;
    *alien_laser_active = 0;

    *alien_shot_timer = 0;
    *player_shot_timer = 0;

    *score = 0;
    *game_over = 0;
    *game_win = 0;

    *reset_delay = 150;   /* ~1.5 s si tick = 10 ms */
    *wait_release = 1;

    VGA.BACKGROUND = 0x000;

    VGA.X1 = *alien1_base_x;
    VGA.Y1 = *alien1_base_y;

    VGA.X4 = *alien2_base_x;
    VGA.Y4 = *alien2_base_y;

    VGA.X2 = *shooter_x;
    VGA.Y2 = *shooter_y;

    VGA.X3 = *laser_x;
    VGA.Y3 = *laser_y;

    VGA.X5 = *alien_laser_x;
    VGA.Y5 = *alien_laser_y;

    hide_all_overlay_screens();
    display_score_7seg(*score);
}
int main(void)
{
    RSTCLK.GPIOAEN = 1;
    RSTCLK.GPIOBEN = 1;
    RSTCLK.GPIOCEN = 1;

    GPIOB.ODR   = 0x0000;
    GPIOB.MODER = 0xFFFF;

    GPIOA.MODER = 0x0000;

    _BTNU_MODE = 0;
    _BTNL_MODE = 0;
    _BTNR_MODE = 0;
    _BTND_MODE = 0;

    UART1_Init(115200);
    UART1_Enable();
    IBEX_SET_INTERRUPT(IBEX_INT_UART1);
    IBEX_ENABLE_INTERRUPTS;

    set_timer_ms(10, timer_clock_cb, 0);

    VGA.BACKGROUND = 0x000;

    unsigned int score = 0;

    int game_over = 0;
    int game_win = 0;
    int game_started = 0;

    int reset_delay = 0;
    int wait_release = 0;

    int difficulty = 0;

    int alien1_base_x = 40;
    int alien1_base_y = 50;
    int alien2_base_x = 95;
    int alien2_base_y = 140;

    int alien_dir = 1;
    int alien_speed = 2;
    int alien_shot_period = 90;
    int player_shot_period = 12;

    int shooter_x = (SCREEN_W - SHOOTER_W) / 2;
    int shooter_y = SCREEN_H - SHOOTER_H;
    int shooter_hp = 3;
    int shooter_alive = 1;

    int laser_x = HIDE_POS;
    int laser_y = HIDE_POS;
    int laser_active = 0;
    int player_shot_timer = 0;

    int alien_laser_x = HIDE_POS;
    int alien_laser_y = HIDE_POS;
    int alien_laser_active = 0;
    int alien_shot_timer = 0;

    /* état initial : seulement le title screen */
    VGA.X1 = alien1_base_x;
    VGA.Y1 = alien1_base_y;
    VGA.X4 = alien2_base_x;
    VGA.Y4 = alien2_base_y;

    VGA.X2 = HIDE_POS;
    VGA.Y2 = HIDE_POS;
    VGA.X3 = HIDE_POS;
    VGA.Y3 = HIDE_POS;
    VGA.X5 = HIDE_POS;
    VGA.Y5 = HIDE_POS;

    VGA.ALIEN1_ENABLE = 0x00;
    VGA.ALIEN4_ENABLE = 0x00;

    show_title_screen();
    display_score_7seg(0);

    while (1)
    {
        while (!TIMER_FLAG);
        TIMER_FLAG = 0;

                /* -----------------------------
           Etat d'attente :
           - avant démarrage
           - après défaite
           - après victoire
           ----------------------------- */
        if (!game_started || game_over || game_win)
        {
            VGA.BACKGROUND = 0x000;

            if (!game_started)
            {
                /* seulement le title au tout début */
                VGA.ALIEN1_ENABLE = 0x00;
                VGA.ALIEN4_ENABLE = 0x00;

                VGA.X2 = HIDE_POS;
                VGA.Y2 = HIDE_POS;
                VGA.X3 = HIDE_POS;
                VGA.Y3 = HIDE_POS;
                VGA.X5 = HIDE_POS;
                VGA.Y5 = HIDE_POS;

                show_title_screen();
            }
            else
            {
                /* après game over / win, on garde la scène figée */
                VGA.X1 = alien1_base_x;
                VGA.Y1 = alien1_base_y;

                VGA.X4 = alien2_base_x;
                VGA.Y4 = alien2_base_y;

                VGA.X2 = shooter_x;
                VGA.Y2 = shooter_y;

                VGA.X3 = HIDE_POS;
                VGA.Y3 = HIDE_POS;

                VGA.X5 = HIDE_POS;
                VGA.Y5 = HIDE_POS;

                if (game_over)
                {
                    show_game_over_screen();
                }
                else if (game_win)
                {
                    show_win_screen();
                }
            }

            if (reset_delay > 0)
            {
                reset_delay--;
                continue;
            }

            if (wait_release)
            {
                if (!any_button_pressed())
                {
                    wait_release = 0;
                }
                continue;
            }

            if (any_button_pressed())
            {
                difficulty = GPIOA.IDR & 0x7;

                reset_game(
                    difficulty,
                    &alien1_base_x, &alien1_base_y,
                    &alien2_base_x, &alien2_base_y,
                    &alien_dir,
                    &alien_speed,
                    &alien_shot_period,
                    &player_shot_period,
                    &shooter_x, &shooter_y,
                    &shooter_hp, &shooter_alive,
                    &laser_x, &laser_y, &laser_active,
                    &alien_laser_x, &alien_laser_y, &alien_laser_active,
                    &alien_shot_timer, &player_shot_timer,
                    &score, &game_over, &game_win,
                    &reset_delay, &wait_release
                );

                game_started = 1;
            }

            continue;
        }

        hide_all_overlay_screens();
        VGA.BACKGROUND = 0x000;

        /* -----------------------------
           Déplacement shooter
           ----------------------------- */
        if (shooter_alive)
        {
            if (BTNL)
            {
                shooter_x -= 4;
            }

            if (BTNR)
            {
                shooter_x += 4;
            }

            shooter_x = clamp_int(shooter_x, 0, SCREEN_W - SHOOTER_W);
            shooter_y = SCREEN_H - SHOOTER_H;
        }
        else
        {
            shooter_x = HIDE_POS;
            shooter_y = HIDE_POS;
        }
/* -----------------------------
Déplacement des lignes d'aliens
----------------------------- */
{
    int next_alien1_x = alien1_base_x;
    int next_alien2_x = alien2_base_x;

    /* une ligne bouge un tick sur deux, en alternance */
    if ((alien_step_phase & 1) == 0)
        next_alien1_x = alien1_base_x + alien_dir * alien_speed;
    else
        next_alien2_x = alien2_base_x + alien_dir * alien_speed;

    /* ligne alien1 : largeur totale = 100 + 4*110 = 540 */
    int alien1_right_limit = SCREEN_W - (ALIEN1_W + 4 * ALIEN1_SPACING);

    /* ligne alien2 : maintenant qu'il n'y a plus le clamp hard */
    int alien2_right_limit = SCREEN_W - (ALIEN2_W + 4 * ALIEN2_SPACING);

    if ((next_alien1_x <= 0) || (next_alien1_x >= alien1_right_limit) ||
        (next_alien2_x <= 0) || (next_alien2_x >= alien2_right_limit))
    {
        alien_dir = -alien_dir;
        alien1_base_y += 10;
        alien2_base_y += 10;
    }
    else
    {
        alien1_base_x = next_alien1_x;
        alien2_base_x = next_alien2_x;
    }

    alien_step_phase++;
}

        /* -----------------------------
           Game over si aliens touchent shooter
           ou bas de l'écran
           ----------------------------- */
        if (!game_over && shooter_alive)
        {
            int i;

            for (i = 0; i < 5; i++)
            {
                if (VGA.ALIEN1_ENABLE & (1u << i))
                {
                    int ax = alien1_base_x + i * ALIEN1_SPACING;
                    int ay = alien1_base_y;

                    if (ay + ALIEN1_H >= SCREEN_H)
                    {
                        game_over = 1;
                    }

                    if (!game_over &&
                        rects_overlap(ax, ay, ALIEN1_W, ALIEN1_H,
                                      shooter_x, shooter_y, SHOOTER_W, SHOOTER_H))
                    {
                        game_over = 1;
                    }
                }
            }

            for (i = 0; i < 5; i++)
            {
                if (VGA.ALIEN4_ENABLE & (1u << i))
                {
                    int ax = alien2_base_x + i * ALIEN2_SPACING;
                    int ay = alien2_base_y;

                    if (ay + ALIEN2_H >= SCREEN_H)
                    {
                        game_over = 1;
                    }

                    if (!game_over &&
                        rects_overlap(ax, ay, ALIEN2_W, ALIEN2_H,
                                      shooter_x, shooter_y, SHOOTER_W, SHOOTER_H))
                    {
                        game_over = 1;
                    }
                }
            }

            if (game_over)
            {
                shooter_alive = 0;
                show_game_over_screen();
            }
        }

        /* -----------------------------
           Autoshoot joueur
           ----------------------------- */
        player_shot_timer++;

        if (shooter_alive && !laser_active && player_shot_timer >= player_shot_period)
        {
            player_shot_timer = 0;
            laser_active = 1;
            laser_x = shooter_x + (SHOOTER_W - LASER_W) / 2;
            laser_y = shooter_y - LASER_H;
        }

        if (laser_active)
        {
            laser_y -= 8;

            if (laser_y < -LASER_H)
            {
                laser_active = 0;
                laser_x = HIDE_POS;
                laser_y = HIDE_POS;
            }
        }

        /* -----------------------------
           Tir alien
           ----------------------------- */
        alien_shot_timer++;

        if (!alien_laser_active && alien_shot_timer >= alien_shot_period)
        {
            alien_shot_timer = 0;

            unsigned int mask1 = VGA.ALIEN1_ENABLE & 0x1F;
            unsigned int mask4 = VGA.ALIEN4_ENABLE & 0x1F;

            if (mask1 || mask4)
            {
                int shooter_center_x = shooter_x + SHOOTER_W / 2;
                int best_x = 0;
                int best_y = 0;
                int best_dist = 10000;
                int i;

                for (i = 0; i < 5; i++)
                {
                    if (mask1 & (1u << i))
                    {
                        int ax = alien1_base_x + i * ALIEN1_SPACING;
                        int ay = alien1_base_y;
                        int center_x = ax + ALIEN1_W / 2;
                        int dist = abs_int(center_x - shooter_center_x);

                        if (dist < best_dist)
                        {
                            best_dist = dist;
                            best_x = center_x - ALIEN_LASER_W / 2;
                            best_y = ay + ALIEN1_H;
                        }
                    }
                }

                for (i = 0; i < 5; i++)
                {
                    if (mask4 & (1u << i))
                    {
                        int ax = alien2_base_x + i * ALIEN2_SPACING;
                        int ay = alien2_base_y;
                        int center_x = ax + ALIEN2_W / 2;
                        int dist = abs_int(center_x - shooter_center_x);

                        if (dist < best_dist)
                        {
                            best_dist = dist;
                            best_x = center_x - ALIEN_LASER_W / 2;
                            best_y = ay + ALIEN2_H;
                        }
                    }
                }

                alien_laser_active = 1;
                alien_laser_x = best_x;
                alien_laser_y = best_y;
            }
        }

        if (alien_laser_active)
        {
            alien_laser_y += 6;

            if (alien_laser_y > SCREEN_H)
            {
                alien_laser_active = 0;
                alien_laser_x = HIDE_POS;
                alien_laser_y = HIDE_POS;
            }
        }

        /* -----------------------------
           Collision laser joueur / aliens
           ----------------------------- */
        if (laser_active)
        {
            int hit = 0;
            int i;

            for (i = 0; i < 5 && !hit; i++)
            {
                if (VGA.ALIEN1_ENABLE & (1u << i))
                {
                    int ax = alien1_base_x + i * ALIEN1_SPACING;
                    int ay = alien1_base_y;

                    if (rects_overlap(laser_x, laser_y, LASER_W, LASER_H,
                                      ax, ay, ALIEN1_W, ALIEN1_H))
                    {
                        VGA.ALIEN1_ENABLE &= ~(1u << i);
                        laser_active = 0;
                        laser_x = HIDE_POS;
                        laser_y = HIDE_POS;
                        score += 100;
                        display_score_7seg(score);
                        hit = 1;
                    }
                }
            }

            for (i = 0; i < 5 && !hit; i++)
            {
                if (VGA.ALIEN4_ENABLE & (1u << i))
                {
                    int ax = alien2_base_x + i * ALIEN2_SPACING;
                    int ay = alien2_base_y;

                    if (rects_overlap(laser_x, laser_y, LASER_W, LASER_H,
                                      ax, ay, ALIEN2_W, ALIEN2_H))
                    {
                        VGA.ALIEN4_ENABLE &= ~(1u << i);
                        laser_active = 0;
                        laser_x = HIDE_POS;
                        laser_y = HIDE_POS;
                        score += 100;
                        display_score_7seg(score);
                        hit = 1;
                    }
                }
            }
        }

        /* -----------------------------
           Collision laser alien / shooter
           ----------------------------- */
        if (alien_laser_active && shooter_alive)
        {
            if (rects_overlap(alien_laser_x, alien_laser_y, ALIEN_LASER_W, ALIEN_LASER_H,
                              shooter_x, shooter_y, SHOOTER_W, SHOOTER_H))
            {
                shooter_hp--;

                alien_laser_active = 0;
                alien_laser_x = HIDE_POS;
                alien_laser_y = HIDE_POS;

                if (shooter_hp <= 0)
                {
                    shooter_alive = 0;
                    game_over = 1;
                    show_game_over_screen();
                }
            }
        }

        /* -----------------------------
           Condition de victoire
           ----------------------------- */
        if (((VGA.ALIEN1_ENABLE & 0x1F) == 0) &&
            ((VGA.ALIEN4_ENABLE & 0x1F) == 0))
        {
            game_win = 1;
            show_win_screen();
        }

        /* -----------------------------
           Écriture VGA
           ----------------------------- */
        VGA.X1 = alien1_base_x;
        VGA.Y1 = alien1_base_y;

        VGA.X4 = alien2_base_x;
        VGA.Y4 = alien2_base_y;

        VGA.X2 = shooter_x;
        VGA.Y2 = shooter_y;

        VGA.X3 = laser_x;
        VGA.Y3 = laser_y;

        VGA.X5 = alien_laser_x;
        VGA.Y5 = alien_laser_y;
    }

    return 0;
}

void Default_Handler(void)
{
    GPIOB.ODR = 0xFFFF;
}