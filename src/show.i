| The show: timeline, choreography, London Eye capsules, spark text.

.equ EYE_X,  160
.equ EYE_Y,  108
.equ MAXT,   320
.equ PHASE,  480                  | four bars of music

| d0.w = 0..n-1
.macro RND n
	bsr	random
	mulu	#\n,d0
	swap	d0
.endm
.macro SHAPE id, group
	moveq	#\id,d0
	moveq	#\group,d1
	bsr	set_shape
.endm

init_show:
	rts

| one 1/50 s step
update_show:
	addq.l	#1,showtime
	tst.w	flash
	beq.s	1f
	subq.w	#1,flash
1:	bsr	timeline
	bsr	update_rockets
	bsr	update_particles
	bra	update_text

timeline:
	move.l	showtime,d0
	cmp.l	#T_MIDNIGHT,d0
	bge	party_time
	cmp.l	#T_COUNT,d0
	bge	countdown
	cmp.l	#T_CHIME+40,d0
	bne.s	1f
	SHAPE	12,GOLDG
	rts
1:	cmp.l	#T_COUNT-60,d0
	bne.s	2f
	SHAPE	0,GOLDG
2:	rts

countdown:
	cmp.l	#T_MIDNIGHT-46,d0         | rockets timed to burst on the stroke
	bne.s	2f
	moveq	#5-1,d6
	lea	opening,a3
1:	movem.w	(a3)+,d0-d4
	bsr	launch
	dbf	d6,1b
	move.l	showtime,d0
2:	sub.l	#T_COUNT,d0
	divu	#50,d0
	move.w	d0,d5                     | seconds elapsed
	swap	d0
	tst.w	d0
	bne.s	4f
	move.w	d5,d0
	addq.w	#1,d0                     | shape 1 = "10" ... shape 10 = "1"
	moveq	#GOLDG,d1
	cmp.w	#7,d5
	blt.s	3f
	moveq	#PINKG,d1
3:	bsr	set_shape
	move.w	#4,chase_shift
	cmp.w	#5,d5
	blt.s	4f
	move.w	#2,chase_shift
	cmp.w	#7,d5
	blt.s	4f
	move.w	#1,chase_shift
4:	rts

party_time:
	cmp.l	#T_MIDNIGHT,d0
	bne.s	5f
	st	party
	move.w	#2,chase_shift
	SHAPE	11,GOLDG
	bsr	eye_burst
	move.b	#SFX_BOOM,sfx_request
	move.l	showtime,d0
5:
	move.l	d0,d1
	sub.l	#T_SONG,d1
	bge.s	1f
	| the opening barrage while Big Ben rings out
	and.w	#15,d1
	bne	9f
	bra	random_rocket
1:	divu	#SONG_LENGTH,d1
	clr.w	d1
	swap	d1                        | position in the song
	move.l	d1,d5
	divu	#PHASE,d5
	move.w	d5,d4                     | d4 = phase 0..11
	swap	d5                        | d5 = ticks into phase

	| messages written in sparks
	cmp.w	#10,d5
	bne.s	3f
	lea	phase_text,a0
	move.b	(a0,d4.w),d0
	beq.s	3f
	and.w	#0xff,d0
	moveq	#GOLDG,d1
	btst	#0,d4
	beq.s	2f
	moveq	#BLUEG,d1
2:	movem.w	d4-d5,-(sp)
	bsr	set_shape
	movem.w	(sp)+,d4-d5
3:	cmp.w	#250,d5
	bne.s	4f
	movem.w	d4-d5,-(sp)
	moveq	#0,d0
	moveq	#GOLDG,d1
	bsr	set_shape
	movem.w	(sp)+,d4-d5
4:	lea	phase_tab,a0
	moveq	#0,d0
	move.b	(a0,d4.w),d0
	lea	modes,a0
	move.l	(a0,d0.w*4),a0
	jmp	(a0)
9:	rts

| A: a rocket on every beat
mode_random:
	move.w	d5,d0
	ext.l	d0
	divu	#30,d0
	swap	d0
	tst.w	d0
	beq	random_rocket
	cmp.w	#15,d0
	bne.s	1f
	btst	#0,d4
	bne	random_rocket
1:	rts

| B: the Eye becomes a Catherine wheel
mode_wheel:
	move.w	d5,d0
	ext.l	d0
	divu	#60,d0
	swap	d0
	tst.w	d0
	bne.s	1f
	movem.w	d4-d5,-(sp)
	bsr	random_rocket
	movem.w	(sp)+,d4-d5
1:	move.w	d5,d0
	ext.l	d0
	divu	#120,d0
	lea	wheel_cols,a0
	move.w	d5,d1
	move.w	(a0,d0.w*2),d5            | colour group
	mulu	#3,d1
	move.w	d1,a3                     | wheel angle
	lea	256(a3),a2                | one full turn: four nozzles
2:	move.w	a3,d0
	and.w	#255,d0
	lea	sine,a0
	move.w	(a0,d0.w*2),d1            | sin
	add.w	#64,d0
	and.w	#255,d0
	move.w	(a0,d0.w*2),d0            | cos
	move.w	d0,d2                     | velocity: outwards + along the rim
	asr.w	#8,d2
	move.w	d1,d3
	asr.w	#8,d3
	move.w	d2,d4
	sub.w	d3,d2
	add.w	d4,d3
	muls	#76*4,d0
	swap	d0
	add.w	#EYE_X,d0
	lsl.w	#6,d0
	muls	#76*4,d1
	swap	d1
	add.w	#EYE_Y,d1
	lsl.w	#6,d1
	moveq	#22,d4
	moveq	#1,d6
	bsr	spawn
	lea	64(a3),a3
	cmp.l	a2,a3
	blt.s	2b
	rts

| C: all three barges fire together
mode_barges:
	move.w	d5,d0
	ext.l	d0
	divu	#60,d0
	swap	d0
	tst.w	d0
	bne.s	2f
	RND	7
	move.w	d0,d5                     | type
	RND	6
	lsl.w	#2,d0
	move.w	d0,d6                     | colour
	lea	barges,a3
1:	move.w	(a3)+,d0
	move.w	(a3)+,d1
	move.w	d5,d2
	move.w	d6,d3
	move.w	d6,d4
	bsr	launch
	cmp.l	#barges+12,a3
	bne.s	1b
2:	rts

| D: a sweeping fan of small shells
mode_fan:
	move.w	d5,d0
	and.w	#15,d0
	bne.s	2f
	move.w	d5,d0
	lsr.w	#4,d0                     | step 0..29
	mulu	#17,d0
	add.w	#26,d0
	cmp.w	#295,d0
	blt.s	1f
	sub.w	#540,d0
	neg.w	d0                        | sweep back again
1:	move.w	d5,d1
	lsr.w	#4,d1
	and.w	#3,d1
	lsl.w	#4,d1
	add.w	#36,d1
	moveq	#1,d2                     | ring
	btst	#4,d5
	beq.s	3f
	moveq	#4,d2                     | heart
3:	move.w	d5,d3
	lsr.w	#4,d3
	and.w	#3,d3
	addq.w	#1,d3
	lsl.w	#2,d3                     | pink, green, blue, white
	moveq	#VIOLG,d4
	bra	launch
2:	rts

| E: golden willows and palms
mode_willow:
	move.w	d5,d0
	ext.l	d0
	divu	#40,d0
	swap	d0
	tst.w	d0
	bne.s	1f
	RND	240
	add.w	#40,d0
	move.w	d0,d5
	RND	40
	add.w	#30,d0
	move.w	d0,d1
	RND	2
	addq.w	#2,d0
	move.w	d0,d2                     | willow or palm
	move.w	d5,d0
	moveq	#GOLDG,d3
	moveq	#GOLDG,d4
	bra	launch
1:	rts

| F: the capsules fire outwards on the beat
mode_eye:
	move.w	d5,d0
	ext.l	d0
	divu	#60,d0
	swap	d0
	tst.w	d0
	bne.s	1f
	bsr	eye_burst
	move.b	#SFX_CRACKLE,sfx_request
	rts
1:	cmp.w	#30,d0
	beq	random_rocket
	rts

| finale: everything at once
mode_finale:
	move.w	d5,d0
	and.w	#11,d0
	beq	random_rocket
	move.w	d5,d0
	ext.l	d0
	divu	#160,d0
	swap	d0
	cmp.w	#80,d0
	beq	eye_burst
	rts

random_rocket:
	RND	260
	add.w	#30,d0
	move.w	d0,-(sp)
	RND	80
	add.w	#30,d0
	move.w	d0,d1
	RND	7
	move.w	d0,d2
	RND	6
	lsl.w	#2,d0
	move.w	d0,d3
	RND	6
	lsl.w	#2,d0
	move.w	d0,d4
	move.w	(sp)+,d0
	bra	launch

| 32 sparks thrown off the rim
eye_burst:
	movem.l	d2-d7/a2,-(sp)
	RND	6
	lsl.w	#2,d0
	move.w	d0,a2                     | colour
	move.w	#10,flash
	moveq	#0,d5
1:	move.w	d5,d0
	lsl.w	#3,d0
	lea	sine,a0
	move.w	(a0,d0.w*2),d3            | sin
	add.w	#64,d0
	and.w	#255,d0
	move.w	(a0,d0.w*2),d2            | cos
	move.w	d2,d0
	muls	#76*4,d0
	swap	d0
	add.w	#EYE_X,d0
	lsl.w	#6,d0
	move.w	d3,d1
	muls	#76*4,d1
	swap	d1
	add.w	#EYE_Y,d1
	lsl.w	#6,d1
	asr.w	#8,d2                     | outward speed, about 1 px/frame
	asr.w	#8,d3
	move.w	d5,-(sp)
	moveq	#46,d4
	move.w	a2,d5
	moveq	#1,d6
	bsr	spawn
	move.w	(sp)+,d5
	addq.w	#1,d5
	cmp.w	#32,d5
	bne.s	1b
	movem.l	(sp)+,d2-d7/a2
	rts

| ---- spark text ------------------------------------------------------------
| d0 = shape (0 = scatter), d1 = colour group. Clobbers d0-d3/d7/a0-a1.
set_shape:
	tst.w	d0
	beq	scatter_text
	move.w	d1,text_col
	lea	shape_tab,a0
	move.l	(a0,d0.w*4),a0
	lea	points,a1
	move.w	(a0)+,d0                  | new count
	move.w	text_count,d1             | old count
	move.w	d0,text_count
	moveq	#0,d2
	bra.s	4f
1:	cmp.w	d1,d2
	blt.s	2f
	move.w	#160*16,(a1)              | new points fly out of the middle
	move.w	#70*16,2(a1)
2:	move.w	(a0)+,d3
	lsl.w	#4,d3
	move.w	d3,4(a1)
	move.w	(a0)+,d3
	lsl.w	#4,d3
	move.w	d3,6(a1)
	addq.l	#8,a1
	addq.w	#1,d2
4:	cmp.w	d0,d2
	blt.s	1b
	rts

scatter_text:
	movem.l	d4-d6/a2,-(sp)
	lea	points,a2
	move.w	text_count,d7
	clr.w	text_count
	move.w	d7,-(sp)
	clr.w	scatter_i
1:	move.w	scatter_i,d0
	cmp.w	(sp),d0
	bge.s	2f
	bsr	random
	move.w	d0,d2
	and.w	#127,d2
	sub.w	#64,d2
	bsr	random
	move.w	d0,d3
	and.w	#127,d3
	sub.w	#80,d3
	move.w	(a2),d0
	lsl.w	#2,d0                     | 12.4 -> 10.6
	move.w	2(a2),d1
	lsl.w	#2,d1
	moveq	#34,d4
	move.w	text_col,d5
	moveq	#2,d6
	bsr	spawn
	lea	24(a2),a2                 | every third point
	addq.w	#3,scatter_i
	bra.s	1b
2:	addq.l	#2,sp
	movem.l	(sp)+,d4-d6/a2
	rts

update_text:
	lea	points,a0
	move.w	text_count,d7
	bra.s	2f
1:	move.w	4(a0),d0
	sub.w	(a0),d0
	asr.w	#2,d0
	add.w	d0,(a0)
	move.w	6(a0),d0
	sub.w	2(a0),d0
	asr.w	#2,d0
	add.w	d0,2(a0)
	addq.l	#8,a0
2:	dbf	d7,1b
	rts

draw_text:
	lea	points,a2
	lea	levels,a3
	add.w	text_col,a3
	move.w	text_count,d6
	move.w	frames,d7
	bra.s	3f
1:	movem.w	(a2),d0-d1
	lsr.w	#4,d0
	lsr.w	#4,d1
	moveq	#0,d2
	move.b	2(a3),d2
	move.w	d6,d3
	lsl.w	#3,d3
	sub.w	d6,d3
	add.w	d7,d3
	and.w	#31,d3
	cmp.w	#4,d3
	bge.s	2f
	moveq	#13,d2                    | white sparkle
2:	bsr	plot2
	addq.l	#8,a2
3:	dbf	d6,1b
	rts

| ---- drawing ----------------------------------------------------------------
draw_show:
	move.l	back_buf,a4
	move.l	back_list,a5
	addq.l	#2,a5
	bsr	draw_stars
	bsr	draw_capsules
	bsr	draw_particles
	bsr	draw_rockets
	bsr	draw_text
	move.l	back_list,a0
	move.l	a5,d0
	sub.l	a0,d0
	subq.l	#2,d0
	lsr.w	#1,d0
	move.w	d0,(a0)                   | entries to erase next time
	rts

draw_stars:
	lea	stars,a2
	moveq	#12-1,d6
1:	movem.w	(a2)+,d0-d1
	move.w	frames,d2
	lsr.w	#2,d2
	add.w	d6,d2
	add.w	d6,d2
	add.w	d6,d2
	and.w	#15,d2
	cmp.w	#3,d2
	bge.s	2f
	moveq	#13,d2
	bsr	plot1
2:	dbf	d6,1b
	rts

| 32 glowing pods riding round the wheel
draw_capsules:
	moveq	#32-1,d6
	move.w	frames,d7
	lsr.w	#2,d7
	lea	sine,a2
1:	move.w	d6,d2
	lsl.w	#3,d2
	add.w	d7,d2
	and.w	#255,d2
	move.w	(a2,d2.w*2),d1
	add.w	#64,d2
	and.w	#255,d2
	move.w	(a2,d2.w*2),d0
	muls	#79*4,d0
	swap	d0
	add.w	#EYE_X-1,d0
	muls	#79*4,d1
	swap	d1
	add.w	#EYE_Y-1,d1
	moveq	#15,d2
	movem.w	d6-d7,-(sp)
	bsr	plot2
	movem.w	(sp)+,d6-d7
	dbf	d6,1b
	rts

	.data
	.even
| x, height, type, colour, second colour
opening:
	.word	60,60,0,PINKG,WHITEG, 110,40,5,BLUEG,GOLDG, 160,52,6,GOLDG,PINKG
	.word	215,36,0,GREENG,VIOLG, 265,66,4,PINKG,PINKG
barges:	.word	66,64, 160,38, 262,64
stars:	.word	14,30, 72,12, 96,58, 118,20, 142,8, 186,16, 228,52, 244,30
	.word	268,10, 306,70, 30,70, 204,4
wheel_cols:
	.word	GOLDG,PINKG,GREENG,BLUEG
modes:	.long	mode_random,mode_wheel,mode_barges,mode_fan,mode_willow,mode_eye,mode_finale
| one entry per four bars of the song
phase_tab:
	.byte	0,0,1,2, 4,3,5,1, 2,3,4,6
phase_text:
	.byte	0,0,0,13, 0,0,15,0, 0,14,0,11
showtime:
	.long	0

	.bss
	.even
points:		.space MAXT*8
text_count:	.space 2
text_col:	.space 2
scatter_i:	.space 2
	.text
