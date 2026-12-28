| Copper list, AGA palette, water ripple, sky flash, rim lights, scroller.

.equ WATER_Y,  190
.equ SCROLL_Y, 241
.equ CON3,     0x0c20             | border blank
.equ CON3L,    0x0e20             | border blank + LOCT (low nibbles)

.macro CMOVE reg, val
	move.w	#\reg,(a0)+
	move.w	\val,(a0)+
.endm

| 256 colours in 8 banks of 32, high then low nibbles.
init_palette:
	lea	pal_hi,a0
	move.w	#CON3,d3
	bsr	1f
	lea	pal_lo,a0
	move.w	#CON3L,d3
1:	moveq	#0,d1
2:	move.w	d1,d0
	ror.w	#3,d0                     | bank number into bits 13-15
	or.w	d3,d0
	move.w	d0,0x106(a6)
	lea	0x180(a6),a1
	moveq	#31,d2
3:	move.w	(a0)+,(a1)+
	dbf	d2,3b
	addq.w	#1,d1
	cmp.w	#8,d1
	bne	2b
	move.w	#CON3,0x106(a6)
	rts

init_copper:
	lea	copper,a0
	move.l	a0,a1
	CMOVE	0x08e,#0x2c89
	move.l	#copper+2,cop_diwstrt
	CMOVE	0x090,#0x2cb9
	move.l	#copper+6,cop_diwstop
	CMOVE	0x092,#0x0038
	CMOVE	0x094,#0x00a0
	CMOVE	0x100,#0x0211             | 8 bitplanes
	CMOVE	0x102,#0x0000
	CMOVE	0x104,#0x0224
	CMOVE	0x10c,#0x0011
	CMOVE	0x108,#0
	CMOVE	0x10a,#0
	CMOVE	0x1fc,#0x0003

	move.l	a0,cop_planes
	move.w	#0x00e0,d1                | BPL1PTH onwards
	moveq	#15,d0
1:	move.w	d1,(a0)+
	clr.w	(a0)+
	addq.w	#2,d1
	dbf	d0,1b

	move.l	#scene,d0                 | planes 1-4: the painted scene
	move.l	cop_planes,a1
	moveq	#3,d1
2:	swap	d0
	move.w	d0,2(a1)
	swap	d0
	move.w	d0,6(a1)
	addq.l	#8,a1
	add.l	#PLANE,d0
	dbf	d1,2b
	move.l	front_buf,d0
	bsr	set_fw_pointers

	CMOVE	0x106,#CON3               | undo the scroller's use of colour 1
	CMOVE	0x182,pal_hi+2
	CMOVE	0x106,#CON3L
	CMOVE	0x182,pal_lo+2
	CMOVE	0x106,#CON3               | rim light colours 8..10
	move.l	a0,cop_rim_hi
	CMOVE	0x190,#0
	CMOVE	0x192,#0
	CMOVE	0x194,#0
	CMOVE	0x106,#CON3L
	move.l	a0,cop_rim_lo
	CMOVE	0x190,#0
	CMOVE	0x192,#0
	CMOVE	0x194,#0

	| sky: a new COLOR00 every two lines
	move.l	a0,cop_sky
	lea	sky_tab,a2
	move.w	#0x2c,d2
	moveq	#WATER_Y/2-1,d3
3:	bsr	cop_wait
	CMOVE	0x106,#CON3
	CMOVE	0x180,(a2)+
	CMOVE	0x106,#CON3L
	CMOVE	0x180,(a2)+
	addq.w	#2,d2
	dbf	d3,3b

	| water: colour and horizontal ripple on every line
	move.l	a0,cop_water
	lea	water_tab,a2
	move.w	#0x2c+WATER_Y,d2
	moveq	#SCROLL_Y-WATER_Y-1,d3
	lea	ripple_ptrs,a3
4:	bsr	cop_wait
	lea	2(a0),a1
	move.l	a1,(a3)+
	CMOVE	0x102,#0
	CMOVE	0x106,#CON3
	CMOVE	0x180,(a2)+
	CMOVE	0x106,#CON3L
	CMOVE	0x180,(a2)+
	addq.w	#1,d2
	dbf	d3,4b

	| scroller strip with a gold/white colour bar
	bsr	cop_wait
	CMOVE	0x102,#0
	CMOVE	0x106,#CON3
	CMOVE	0x180,#0
	CMOVE	0x106,#CON3L
	CMOVE	0x180,#0
	CMOVE	0x106,#CON3
	lea	bar_tab,a2
	moveq	#14,d3
5:	bsr	cop_wait
	CMOVE	0x182,(a2)+
	addq.w	#1,d2
	dbf	d3,5b

	move.w	#0x2c+256,d2
	bsr	cop_wait
	CMOVE	0x09c,#0x8010             | raise the copper interrupt
	move.l	#0xfffffffe,(a0)+
	rts

| Append a WAIT for raster line d2 (handles the line 255 crossing).
cop_wait:
	cmp.w	#256,d2
	bne	1f
	move.l	#0xffdffffe,(a0)+
1:	move.w	d2,d0
	lsl.w	#8,d0
	or.w	#0x0007,d0
	move.w	d0,(a0)+
	move.w	#0xfffe,(a0)+
	rts

| d0 = firework buffer to show on planes 5-8.
set_fw_pointers:
	move.l	cop_planes,a0
	lea	32(a0),a0
	moveq	#3,d1
1:	swap	d0
	move.w	d0,2(a0)
	swap	d0
	move.w	d0,6(a0)
	addq.l	#8,a0
	add.l	#PLANE,d0
	dbf	d1,1b
	rts

| Called once per displayed frame, in the lower border.
update_copper:
	| curtain reveal from the middle
	move.w	curtain,d0
	cmp.w	#128,d0
	bge	1f
	addq.w	#2,d0
	move.w	d0,curtain
1:	move.w	#0xac,d1
	sub.w	d0,d1
	lsl.w	#8,d1
	or.w	#0x89,d1
	move.l	cop_diwstrt,a0
	move.w	d1,(a0)
	move.w	#0xac,d1
	add.w	d0,d1
	lsl.w	#8,d1
	or.w	#0xb9,d1
	move.l	cop_diwstop,a0
	move.w	d1,(a0)

	| water ripple
	lea	ripple_ptrs,a2
	lea	sine,a1
	move.w	frames,d1
	lsl.w	#2,d1
	moveq	#0,d2                     | line phase
	moveq	#SCROLL_Y-WATER_Y-1,d3
2:	move.w	d1,d0
	add.w	d2,d0
	and.w	#255,d0
	move.w	(a1,d0.w*2),d0
	asr.w	#8,d0
	asr.w	#5,d0                     | -2..2 pixels
	addq.w	#3,d0
	and.w	#7,d0
	move.w	d0,d4
	lsl.w	#4,d4
	or.w	d4,d0                     | same shift for both playfield halves
	move.l	(a2)+,a0
	move.w	d0,(a0)
	add.w	#23,d2
	dbf	d3,2b

	| sky flash from bursts
	move.w	flash,d0
	lsr.w	#2,d0
	cmp.w	#3,d0
	bls	4f
	moveq	#3,d0
4:	cmp.w	flash_shown,d0
	beq	6f
	move.w	d0,flash_shown
	mulu	#WATER_Y/2*4,d0
	lea	sky_tab,a1
	add.w	d0,a1
	move.l	cop_sky,a0
	moveq	#WATER_Y/2-1,d3
5:	move.w	(a1)+,10(a0)
	move.w	(a1)+,18(a0)
	lea	20(a0),a0
	dbf	d3,5b

6:	bra	update_rim

update_rim:
	move.w	frames,d0
	lsr.w	#3,d0
	and.l	#0xffff,d0
	divu	#48,d0
	swap	d0                        | hue step 0..47
	tst.b	party
	bne	1f
	moveq	#0,d0                     | calm blue before midnight
1:	lea	rim_tab,a1
	lea	(a1,d0.w*4),a1
	move.w	frames,d1
	move.w	chase_shift,d2
	lsr.w	d2,d1
	and.l	#0xffff,d1
	divu	#3,d1
	swap	d1                        | which third is lit white
	move.l	cop_rim_hi,a0
	move.l	cop_rim_lo,a2
	moveq	#0,d3
2:	cmp.w	d1,d3
	beq	3f
	move.w	(a1),2(a0)
	move.w	2(a1),2(a2)
	bra	4f
3:	move.w	#0x0eef,2(a0)
	move.w	#0x0fff,2(a2)
4:	addq.l	#4,a0
	addq.l	#4,a2
	addq.w	#1,d3
	cmp.w	#3,d3
	bne	2b
	rts

| Scroll the 14-line text strip left by two pixels and feed a font column.
scroll_step:
	lea	scene+242*40,a0
	moveq	#14-1,d1
1:	.rept	19
	move.l	(a0),d0
	lsl.l	#2,d0
	swap	d0
	move.w	d0,(a0)+
	.endr
	move.w	(a0),d0
	lsl.w	#2,d0
	move.w	d0,(a0)+
	dbf	d1,1b

	subq.w	#1,scroll_col
	bpl	3f
	move.w	#5,scroll_col
	move.l	scroll_ptr,a0
	moveq	#0,d0
	move.b	(a0)+,d0
	bne	2f
	lea	scroll_text,a0
	move.b	(a0)+,d0
2:	move.l	a0,scroll_ptr
	sub.w	#32,d0
	mulu	#6,d0
	lea	scroll_font,a0
	add.l	d0,a0
	move.l	a0,scroll_glyph
3:	move.l	scroll_glyph,a0
	moveq	#0,d0
	move.b	(a0)+,d0
	move.l	a0,scroll_glyph
	lea	scene+242*40+39,a0
	moveq	#7-1,d1
4:	lsr.b	#1,d0
	bcc	5f
	or.b	#3,(a0)
	or.b	#3,40(a0)
5:	lea	80(a0),a0
	dbf	d1,4b
	rts

	.data
	.even
bar_tab:
	.word	0x0fff,0x0ffe,0x0fed,0x0fdb,0x0fc8,0x0fb5,0x0fa3,0x0f91
	.word	0x0f82,0x0f75,0x0f68,0x0f5a,0x0e4c,0x0c4d,0x0a4e
scroll_text:
	.ascii	"     HAPPY NEW YEAR 2027!   *   LONDON CALLING FROM THE BANKS OF THE THAMES... "
	.ascii	"  THE EYE IS TURNING, BIG BEN HAS STRUCK TWELVE AND THE SKY IS ON FIRE!   *   "
	.ascii	"THIS IS A STOCK AMIGA 1200: 68020, AGA, 2 MB CHIP RAM AND NOTHING ELSE. "
	.ascii	"256 COLOURS, COPPER SKIES AND FOUR CHANNELS OF PAULA.   *   "
	.ascii	"MUSIC: THE WESTMINSTER QUARTERS AND AULD LANG SYNE.   *   "
	.ascii	"SHOULD OLD ACQUAINTANCE BE FORGOT?  NEVER!  RAISE A GLASS AND "
	.ascii	"HAVE A BRILLIANT YEAR.   *   AMIGA FOREVER!              "
	.byte	0
	.even
scroll_ptr:	.long scroll_text
scroll_glyph:	.long scroll_font
scroll_col:	.word 0
curtain:	.word 0
flash:		.word 0
flash_shown:	.word 0
chase_shift:	.word 4
party:		.byte 0
	.even

	.bss
cop_diwstrt:	.space 4
cop_diwstop:	.space 4
cop_planes:	.space 4
cop_rim_hi:	.space 4
cop_rim_lo:	.space 4
cop_sky:	.space 4
cop_water:	.space 4
ripple_ptrs:	.space (SCROLL_Y-WATER_Y)*4
	.text
