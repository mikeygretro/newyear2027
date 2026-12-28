| Fireworks: plotting, erasing, spark particles and rockets.
| Positions are 10.6 fixed point, velocities in the same units per frame.

.equ MAXP,   256
.equ MAXR,   10
.equ PSIZE,  16
.equ P_X,0
.equ P_Y,2
.equ P_VX,4
.equ P_VY,6
.equ P_LIFE,8
.equ P_COL,10                     | colour group * 4
.equ P_GRAV,12
| rockets reuse the layout: life = fuse, grav = burst type, 14 = 2nd colour
.equ P_COL2,14

.equ GOLDG,  0
.equ PINKG,  4
.equ GREENG, 8
.equ BLUEG,  12
.equ WHITEG, 16
.equ VIOLG,  20

| d0.w = random word (clobbers d0 only)
random:
	move.l	seed,d0
	mulu.l	#1664525,d0
	add.l	#1013904223,d0
	move.l	d0,seed
	swap	d0
	rts

| ---- plotting: a4 = buffer, a5 = erase list, d0 = x, d1 = y, d2 = colour
| clobbers d0, d1, d3, d4, d5, a0, a1
plot1:
	cmp.w	#320,d0
	bhs.s	1f
	cmp.w	#SCROLL_Y,d1
	bhs.s	1f
	lea	ytab,a0
	move.w	(a0,d1.w*2),d1
	move.w	d0,d3
	lsr.w	#3,d3
	add.w	d3,d1
	move.w	d1,(a5)+
	lea	(a4,d1.w),a0
	not.w	d0
	lea	jt1,a1
	move.l	(a1,d2.w*4),a1
	jmp	(a1)
1:	rts

plot2:
	cmp.w	#319,d0
	bhs.s	1f
	cmp.w	#SCROLL_Y-1,d1
	bhs.s	1f
	lea	ytab,a0
	move.w	(a0,d1.w*2),d1
	move.w	d0,d3
	lsr.w	#3,d3
	add.w	d3,d1
	move.w	d1,(a5)+
	lea	(a4,d1.w),a0
	add.w	#40,d1
	move.w	d1,(a5)+
	and.w	#7,d0
	move.b	#0xc0,d4
	lsr.b	d0,d4
	move.b	d4,d5
	not.b	d5
	lea	jt2,a1
	move.l	(a1,d2.w*4),a1
	jmp	(a1)
1:	rts

.macro BIT1 c, mask, off
	.if (\c) & \mask
	bset	d0,\off(a0)
	.else
	bclr	d0,\off(a0)
	.endif
.endm
.macro BIT2 c, mask, off
	.if (\c) & \mask
	or.b	d4,\off(a0)
	or.b	d4,\off+40(a0)
	.else
	and.b	d5,\off(a0)
	and.b	d5,\off+40(a0)
	.endif
.endm
.macro PLOTTERS c
p1_\c:
	BIT1	\c,1,0
	BIT1	\c,2,PLANE
	BIT1	\c,4,PLANE*2
	BIT1	\c,8,PLANE*3
	rts
p2_\c:
	BIT2	\c,1,0
	BIT2	\c,2,PLANE
	BIT2	\c,4,PLANE*2
	BIT2	\c,8,PLANE*3
	rts
.endm
	.irp	c,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
	PLOTTERS	\c
	.endr

erase_back:
	move.l	back_list,a0
	move.l	back_buf,a1
	lea	PLANE(a1),a2
	lea	PLANE(a2),a3
	lea	PLANE(a3),a4
	moveq	#0,d2
	move.w	(a0)+,d0
	bra.s	2f
1:	move.w	(a0)+,d1
	move.b	d2,(a1,d1.w)
	move.b	d2,(a2,d1.w)
	move.b	d2,(a3,d1.w)
	move.b	d2,(a4,d1.w)
2:	dbf	d0,1b
	rts

| ---- particles ------------------------------------------------------------
| d0 = x, d1 = y, d2 = vx, d3 = vy, d4 = life, d5 = group, d6 = gravity
spawn:
	move.l	a0,-(sp)
	move.w	cursor,d7
	addq.w	#1,cursor                 | ring buffer: the oldest spark is reused
	and.w	#MAXP-1,d7
	lsl.w	#4,d7
	lea	parts,a0
	add.w	d7,a0
	movem.w	d0-d6,(a0)
	move.l	(sp)+,a0
	rts

update_particles:
	clr.w	live
	lea	parts,a0
	move.w	#MAXP-1,d7
1:	move.w	P_LIFE(a0),d0
	beq.s	4f
	subq.w	#1,d0
	move.w	d0,P_LIFE(a0)
	beq.s	4f
	addq.w	#1,live
	move.w	P_VX(a0),d0
	move.w	d0,d1
	asr.w	#5,d1
	sub.w	d1,d0
	move.w	d0,P_VX(a0)
	add.w	d0,P_X(a0)
	move.w	P_VY(a0),d0
	move.w	d0,d1
	asr.w	#5,d1
	sub.w	d1,d0
	add.w	P_GRAV(a0),d0
	move.w	d0,P_VY(a0)
	add.w	d0,P_Y(a0)
	cmp.w	#320*64,P_X(a0)
	bhs.s	3f
	cmp.w	#SCROLL_Y*64,P_Y(a0)
	blt.s	4f
3:	clr.w	P_LIFE(a0)
4:	lea	PSIZE(a0),a0
	dbf	d7,1b
	rts

| d0/d1 = pixel position 3 (or 6) frames behind particle a2
.macro TRAIL3
	move.w	P_VX(a2),d0
	move.w	d0,d1
	add.w	d0,d0
	add.w	d1,d0
	neg.w	d0
	add.w	P_X(a2),d0
	asr.w	#6,d0
	move.w	P_VY(a2),d1
	move.w	d1,d3
	add.w	d1,d1
	add.w	d3,d1
	neg.w	d1
	add.w	P_Y(a2),d1
	asr.w	#6,d1
.endm
.macro TRAIL6
	move.w	P_VX(a2),d0
	move.w	d0,d1
	add.w	d0,d0
	add.w	d1,d0
	add.w	d0,d0
	neg.w	d0
	add.w	P_X(a2),d0
	asr.w	#6,d0
	move.w	P_VY(a2),d1
	move.w	d1,d3
	add.w	d1,d1
	add.w	d3,d1
	add.w	d1,d1
	neg.w	d1
	add.w	P_Y(a2),d1
	asr.w	#6,d1
.endm

| Detail adapts to the number of live sparks to hold the frame rate.
draw_particles:
	moveq	#3,d0                     | quiet sky: every 4th spark reflects
	sf	busy
	move.w	live,d1
	add.w	text_count,d1
	cmp.w	#110,d1
	blt.s	1f
	moveq	#7,d0
	st	busy
1:	move.w	d0,refl_mask
	lea	parts,a2
	moveq	#0,d6                     | index
1:	move.w	P_LIFE(a2),d7
	beq	9f
	movem.w	P_X(a2),d0-d1
	asr.w	#6,d0
	asr.w	#6,d1
	lea	levels,a3
	add.w	P_COL(a2),a3
	moveq	#0,d2
	cmp.w	#40,d7
	blt.s	3f
	move.b	2(a3),d2                  | young: fat bright head, long tail
	bsr	plot2
	TRAIL3
	move.b	1(a3),d2
	bsr	plot1
	tst.b	busy
	bne	6f
	TRAIL6
	move.b	(a3),d2
	bsr	plot1
	bra	6f
3:	cmp.w	#18,d7
	blt.s	4f
	move.b	2(a3),d2
	bsr	plot1
	TRAIL3
	move.b	(a3),d2
	bsr	plot1
	bra	6f
4:	move.w	d6,d2                     | dying: glitter
	add.w	frames,d2
	and.w	#3,d2
	cmp.w	#2,d2
	bge	9f
	move.b	1(a3,d2.w),d3
	moveq	#0,d2
	move.b	d3,d2
	bsr	plot1
	bra	9f
6:	move.w	d6,d0                     | some sparks mirror in the river
	and.w	refl_mask,d0
	bne	9f
	move.w	P_Y(a2),d1
	asr.w	#6,d1
	cmp.w	#186,d1
	bge	9f
	neg.w	d1
	add.w	#188,d1
	lsr.w	#2,d1
	add.w	#WATER_Y+1,d1
	move.w	P_X(a2),d0
	asr.w	#6,d0
	move.w	d1,d3
	add.w	frames,d3
	lsr.w	#1,d3
	and.w	#3,d3
	add.w	d3,d0
	move.b	1(a3),d2
	bsr	plot2
9:	lea	PSIZE(a2),a2
	addq.w	#1,d6
	cmp.w	#MAXP,d6
	bne	1b
	rts

| ---- rockets --------------------------------------------------------------
| d0 = x pixel, d1 = burst height, d2 = type, d3 = colour, d4 = 2nd colour
launch:
	lea	rockets,a0
	moveq	#MAXR-1,d7
1:	tst.w	P_LIFE(a0)
	beq.s	2f
	lea	PSIZE(a0),a0
	dbf	d7,1b
	rts
2:	move.w	d3,P_COL(a0)
	move.w	d4,P_COL2(a0)
	move.w	d2,P_GRAV(a0)
	lsl.w	#6,d0
	move.w	d0,P_X(a0)
	move.w	#212*64,P_Y(a0)
	move.w	#212,d0                   | climb height in pixels
	sub.w	d1,d0
	ext.l	d0
	lsl.l	#6,d0
	divu	#46,d0
	add.w	#3*46/2,d0
	neg.w	d0
	move.w	d0,P_VY(a0)
	bsr	random
	and.w	#31,d0
	sub.w	#16,d0
	move.w	d0,P_VX(a0)
	move.w	#46,P_LIFE(a0)
	rts

update_rockets:
	lea	rockets,a2
	moveq	#MAXR-1,d7
1:	tst.w	P_LIFE(a2)
	beq	4f
	move.w	d7,-(sp)
	subq.w	#1,P_LIFE(a2)
	bne.s	2f
	bsr	burst
	bra.s	3f
2:	addq.w	#3,P_VY(a2)
	move.w	P_VX(a2),d0
	add.w	d0,P_X(a2)
	move.w	P_VY(a2),d0
	add.w	d0,P_Y(a2)
	btst	#0,P_LIFE+1(a2)
	beq.s	3f
	movem.w	P_X(a2),d0-d1             | shed a golden spark
	move.w	d0,-(sp)
	bsr	random
	and.w	#31,d0
	sub.w	#16,d0
	move.w	d0,d2
	move.w	(sp)+,d0
	moveq	#20,d3
	moveq	#16,d4
	moveq	#GOLDG,d5
	moveq	#1,d6
	bsr	spawn
3:	move.w	(sp)+,d7
4:	lea	PSIZE(a2),a2
	dbf	d7,1b
	rts

draw_rockets:
	lea	rockets,a2
	moveq	#MAXR-1,d7
1:	tst.w	P_LIFE(a2)
	beq.s	2f
	movem.w	P_X(a2),d0-d1
	asr.w	#6,d0
	asr.w	#6,d1
	moveq	#13,d2
	bsr	plot2
	TRAIL3
	moveq	#3,d2
	bsr	plot1
	TRAIL6
	moveq	#2,d2
	bsr	plot1
2:	lea	PSIZE(a2),a2
	dbf	d7,1b
	rts

| Explode rocket a2. Also used for bursts placed directly by the show.
burst:
	lea	burst_tab,a0
	move.w	P_GRAV(a2),d0
	move.l	(a0,d0.w*4),a3            | a3 = direction table
	lea	life_tab,a0
	move.w	(a0,d0.w*2),burst_life
	lea	grav_tab,a0
	move.w	(a0,d0.w*2),burst_grav
	lea	split_tab,a0
	move.w	(a0,d0.w*2),burst_split
	lea	sound_tab,a0
	move.b	(a0,d0.w),sfx_request
	move.w	#14,flash
	move.w	(a3)+,burst_count
	clr.w	burst_index
1:	bsr	random
	move.w	d0,d1
	and.w	#7,d0
	subq.w	#4,d0
	add.w	(a3)+,d0
	move.w	d0,d2                     | vx
	lsr.w	#8,d1
	and.w	#7,d1
	subq.w	#4,d1
	add.w	(a3)+,d1
	move.w	d1,d3                     | vy
	bsr	random
	and.w	#15,d0
	add.w	burst_life,d0
	move.w	d0,d4
	move.w	P_COL(a2),d5
	move.w	burst_index,d0
	cmp.w	burst_split,d0
	blt.s	2f
	move.w	P_COL2(a2),d5
2:	move.w	burst_grav,d6
	movem.w	P_X(a2),d0-d1
	bsr	spawn
	addq.w	#1,burst_index
	subq.w	#1,burst_count
	bne.s	1b
	rts

	.data
	.even
| dim, mid, bright firework colour index per group
levels:
	.byte	1,2,3,0,  4,5,6,0,  7,8,9,0,  10,11,12,0,  11,12,13,0,  4,14,14,0
|		peony ring willow palm heart core atom
life_tab:	.word	50,48,92,70,56,52,52
grav_tab:	.word	2,1,3,3,1,2,1
split_tab:	.word	24,999,999,999,999,26,20
sound_tab:	.byte	SFX_BOOM,SFX_BOOM,SFX_CRACKLE,SFX_BOOM,SFX_BOOM,SFX_BOOM,SFX_CRACKLE
	.even
ytab:
	.set	line,0
	.rept	256
	.word	line
	.set	line,line+40
	.endr
jt1:	.long	0,p1_1,p1_2,p1_3,p1_4,p1_5,p1_6,p1_7,p1_8,p1_9,p1_10,p1_11,p1_12,p1_13,p1_14,p1_15
jt2:	.long	0,p2_1,p2_2,p2_3,p2_4,p2_5,p2_6,p2_7,p2_8,p2_9,p2_10,p2_11,p2_12,p2_13,p2_14,p2_15
seed:	.long	0x20270101

	.bss
	.even
parts:		.space MAXP*PSIZE
rockets:	.space MAXR*PSIZE
cursor:		.space 2
live:		.space 2
refl_mask:	.space 2
busy:		.space 2
burst_life:	.space 2
burst_grav:	.space 2
burst_split:	.space 2
burst_count:	.space 2
burst_index:	.space 2
	.text
