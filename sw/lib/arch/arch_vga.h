#ifndef __ARCH_VGA_H__
#define __ARCH_VGA_H__

typedef struct
{
    volatile unsigned int BACKGROUND;
    volatile unsigned int X1;
    volatile unsigned int Y1;
    volatile unsigned int X2;
    volatile unsigned int Y2;
    volatile unsigned int X3;
    volatile unsigned int Y3;
    volatile unsigned int X4;
    volatile unsigned int Y4;
    volatile unsigned int X5;
    volatile unsigned int Y5;
    volatile unsigned int ALIEN1_ENABLE;
    volatile unsigned int ALIEN4_ENABLE;
    volatile unsigned int X6;
    volatile unsigned int Y6;
    volatile unsigned int X7;
    volatile unsigned int Y7;
    volatile unsigned int X8;
    volatile unsigned int Y8;
    volatile unsigned int TITLE_ENABLE;
    volatile unsigned int GAMEOVER_ENABLE;
    volatile unsigned int WIN_ENABLE;
} VGA_t;

#endif