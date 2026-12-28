| NEW YEAR ON THE THAMES - a stock Amiga 1200 demo (68EC020, AGA, PAL)
| Core: takeover, frame interrupt, main loop.

.equ DMACON,   0x096
.equ INTENA,   0x09a
.equ INTREQ,   0x09c
.equ VPOSR,    0x004
.equ VHPOSR,   0x006
.equ INTREQR,  0x01e
.equ COP1LC,   0x080
.equ COPJMP1,  0x088
.equ BEAMCON0, 0x1dc
.equ FMODE,    0x1fc
.equ CUSTOM,   0xdff000

.equ PLANE,    10240              | bytes per 320x256 bitplane
.equ FWSIZE,   PLANE*4            | firework layer: 4 bitplanes
.equ ERASEMAX, 4096

	.include "audio.i"

	.text
	.global _start
_start:
	move.l	4.w,a6
	lea	takeover(pc),a5
	jsr	-30(a6)                   | exec Supervisor(), never returns

takeover:
	move.w	#0x2700,sr
	lea	stack_top,sp
	lea	CUSTOM,a6
	bsr	wait_vblank
	move.w	#0x7fff,INTENA(a6)
	move.w	#0x7fff,INTREQ(a6)
	move.w	#0x7fff,INTREQ(a6)
	bsr	wait_vblank
	move.w	#0x7fff,DMACON(a6)

	move.l	#0x0809,d0                | enable + clear the 020 i-cache
	movec	d0,cacr

	lea	0x140(a6),a0              | disarm all 8 sprites
	moveq	#7,d0
1:	clr.l	(a0)+
	clr.l	(a0)+
	dbf	d0,1b

	move.w	#0x0020,BEAMCON0(a6)      | PAL
	move.w	#0x0003,FMODE(a6)         | 64-bit bitplane fetch

	bsr	init_palette
	bsr	init_copper
	bsr	init_music
	bsr	init_show

	movec	vbr,a0
	move.l	#irq3,0x6c(a0)
	bset	#1,0xbfe001               | audio filter off

	move.l	#copper,COP1LC(a6)
	move.w	d0,COPJMP1(a6)
	move.w	#0x8380,DMACON(a6)        | master, bitplane, copper
	move.w	#0xc010,INTENA(a6)        | copper interrupt at line 300
	move.w	#0x2000,sr

mainloop:
	bsr	erase_back
	move.w	frames,d0
	move.w	d0,d7
	sub.w	last_frame,d7
	move.w	d0,last_frame
	cmp.w	#4,d7
	bls	1f
	moveq	#4,d7
1:	subq.w	#1,d7
	bmi	3f
2:	move.w	d7,-(sp)
	bsr	update_show               | one 50Hz logic step
	move.w	(sp)+,d7
	dbf	d7,2b
3:	bsr	draw_show
	addq.l	#1,renders
	st	flip_ready
4:	tst.b	flip_ready
	bne	4b
	move.l	back_buf,d0               | swap buffers and erase lists
	move.l	front_buf,back_buf
	move.l	d0,front_buf
	move.l	back_list,d0
	move.l	front_list,back_list
	move.l	d0,front_list
	bsr	update_copper
	bra	mainloop

wait_vblank:
1:	move.l	VPOSR(a6),d0
	and.l	#0x1ff00,d0
	cmp.l	#0x12c00,d0
	bne	1b
2:	move.l	VPOSR(a6),d0
	and.l	#0x1ff00,d0
	cmp.l	#0x12c00,d0
	beq	2b
	rts

| Copper interrupt just below the picture: flip, scroll, play music.
irq3:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	CUSTOM,a6
	move.w	#0x0010,INTREQ(a6)
	move.w	#0x0010,INTREQ(a6)
	addq.w	#1,frames
	tst.b	flip_ready
	beq	1f
	move.l	back_buf,d0
	bsr	set_fw_pointers
	clr.b	flip_ready
1:	bsr	scroll_step
	bsr	music_tick
	movem.l	(sp)+,d0-d7/a0-a6
	rte

	.include "display.i"
	.include "fireworks.i"
	.include "show.i"
	.include "music.i"

	.data
	.balign 8
scene:
	.incbin "scene.bin"
	.include "palette.i"
	.include "tables.i"
	.include "music_data.i"
	.even

front_buf:	.long fwbuf0
back_buf:	.long fwbuf1
front_list:	.long list0
back_list:	.long list1

	.bss
	.balign 8
fwbuf0:		.space FWSIZE
fwbuf1:		.space FWSIZE
copper:		.space 8192
list0:		.space ERASEMAX*2+4
list1:		.space ERASEMAX*2+4
frames:		.space 2
last_frame:	.space 2
flip_ready:	.space 2
renders:	.space 4
	.space	4096
stack_top:
