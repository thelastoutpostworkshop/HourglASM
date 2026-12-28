/* Assemble the colours once, keep the draw loop to two loads per cell.
 * Input colours are RGB888. Each cell is four adjacent RGB565 pixels. */
.macro pixel c
    .short (((\c >> 19) & 31) << 11) | (((\c >> 10) & 63) << 5) | ((\c >> 3) & 31)
.endm
.macro band a,b,c,d
    pixel \a
    pixel \b
    pixel \c
    pixel \d
.endm
.macro solid c
    band \c,\c,\c,\c
.endm

/* Blend a grain toward the glass tint in sixteenths, component by component. */
.macro tint base,top,k
    .short (((((\base >> 16) * (16-\k) + (\top >> 16) * \k) >> 7) & 31) << 11) | (((((\base >> 8 & 255) * (16-\k) + (\top >> 8 & 255) * \k) >> 6) & 63) << 5) | ((((\base & 255) * (16-\k) + (\top & 255) * \k) >> 7) & 31)
.endm

/* The grain retains its colour index while moving between lighting bands. */
.macro glaze air,light,k
    solid \air
    .irp colour,G1,G2,G3,G4,G5,G6,G7,G8
        tint \colour,\light,\k
        tint \colour,\light,\k
        tint \colour,\light,\k
        tint \colour,\light,\k
    .endr
.endm

.macro theme name,night,deep,inner,mist,edge,white,oxide,metal,shine,g1,g2,g3,g4,g5,g6,g7,g8
\name:
    .set G1,\g1
    .set G2,\g2
    .set G3,\g3
    .set G4,\g4
    .set G5,\g5
    .set G6,\g6
    .set G7,\g7
    .set G8,\g8
    glaze \inner,\deep,0           /*  0 - clear */
    glaze \deep,\deep,8            /*  9 - edge shadow */
    glaze \deep,\deep,5            /* 18 */
    glaze \inner,\deep,3           /* 27 */
    glaze \inner,\deep,1           /* 36 */
    glaze \mist,\edge,1            /* 45 - reflections */
    glaze \mist,\white,3           /* 54 */
    glaze \edge,\white,6           /* 63 */
    glaze \white,\white,10         /* 72 */
    glaze \mist,\edge,3            /* 81 */
    solid \night                   /* 90 - sky */
    solid \deep
    solid \inner
    solid \mist
    band \deep,\inner,\inner,\mist /* 94 - halo */
    band \mist,\inner,\inner,\deep
    band \mist,\white,\white,\edge /* 96 - curved glass */
    band \white,\white,\edge,\mist
    band \inner,\edge,\white,\white
    band \mist,\mist,\edge,\inner
    band \oxide,\oxide,\metal,\metal /* 100 - vertical posts */
    band \shine,\shine,\metal,\metal
    band \metal,\oxide,\oxide,\deep
    solid \shine
    solid \metal
    solid \oxide
    solid \deep                    /* 106 - cap */
    solid \oxide
    band \oxide,\metal,\metal,\metal
    solid \metal
    band \metal,\metal,\shine,\shine
    solid \shine
    solid \deep                    /* 112 - gasket and inset */
    solid \mist
    solid \night
    solid \edge
    solid \oxide
    solid \white
    solid \white                   /* 118 - digits */
    solid \g6                      /* 119 - accents */
    solid 0xffffff                 /* 120 - spark */
    solid \g8
    solid \g5
    solid \g2
    solid \g4
    solid \g7
    solid \edge
    solid \white
    .if (. - \name) != 1024
        .error "Expected 128 four-pixel swatches"
    .endif
.endm

.balign 4
.Lthemes:
/* Sky, glass, frame, then eight independent grain colours. */
theme Sahara,      0x030b15,0x081627,0x102941,0x24536a,0x5598a7,0xfff5d8,0x724122,0xd9903f,0xffde92,0xe88921,0xffc34d,0xf9aa33,0xffd465,0xe69d30,0xffbd41,0xfcb34a,0xffdf89
theme Arctic,      0x020c1a,0x041938,0x082f50,0x10527a,0x4db3dd,0xecffff,0x37506c,0x85b4d5,0xdff8ff,0x319adb,0x79ebfb,0x4ac6ea,0xa1f6ff,0x59acd8,0x65e3ff,0x66ceea,0xc4fbff
theme Volcano,     0x11060e,0x280d18,0x3d121a,0x74272a,0xf15024,0xffead4,0x572724,0xc24a28,0xffb660,0xba260d,0xff7320,0xe54010,0xff9933,0xd63209,0xff5e0c,0xf34916,0xffc043
theme Cyberpunk,   0x0d0418,0x1e0a39,0x32134f,0x601d7b,0x12d9df,0xeafffe,0x39215c,0x7962dc,0x53fffa,0xce1679,0xff5ace,0xf92ca2,0xff7aca,0xe51b88,0xff42bd,0xe634b3,0xffb4e2
theme Cosmic,      0x06061a,0x131038,0x251955,0x433795,0x978aeb,0xf4eeff,0x332264,0x7458be,0xe6acff,0x6033bc,0xb174ff,0x955cff,0xcb99ff,0x8445df,0xac6bff,0xb352ec,0xe8bbff
theme Radioactive, 0x030f0d,0x04231a,0x073725,0x136345,0x49cc7c,0xebffe2,0x30492b,0x76af48,0xcafd77,0x43ae19,0xb9fe34,0x8cea26,0xd0ff46,0x69cf13,0xa3f81b,0x89ed38,0xdfff87

/* 90..99 replace the background and glass during a completion pulse. */
.Lpulse:
.byte 91,92,93,126,126,126,127,127,127,126
