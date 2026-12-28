| Four-channel Paula player, ticked once per frame.
| Events: word ticks, word period (0 = rest), byte instrument, byte volume.
| Explosions borrow channel 2 (the arpeggio) so the drums never drop out.

.equ CH_PTR,0
.equ CH_LOOP,4
.equ CH_TIMER,8
.equ CH_VOL,10                    | 8.8
.equ CH_DECAY,12
.equ CH_SUS,14
.equ CH_INST,16                   | pending instrument entry, 0 = none
.equ CH_PER,20
.equ CHSIZE,24
.equ SFX_CH,2

init_music:
	lea	channels,a0
	lea	track_tab,a1
	lea	0xa8(a6),a2
	moveq	#4-1,d0
1:	move.l	(a1)+,CH_PTR(a0)
	move.l	(a1)+,CH_LOOP(a0)
	move.w	#1,CH_TIMER(a0)
	clr.w	(a2)
	lea	16(a2),a2
	lea	CHSIZE(a0),a0
	dbf	d0,1b
	rts

music_tick:
	moveq	#0,d5                     | channels to restart
	moveq	#0,d6                     | channel number
	lea	channels,a2
1:	clr.l	CH_INST(a2)
	subq.w	#1,CH_TIMER(a2)
	bgt.s	5f
	move.l	CH_PTR(a2),a0
	move.w	(a0)+,d0
	bne.s	2f
	move.l	CH_LOOP(a2),a0
	move.w	(a0)+,d0
2:	move.w	d0,CH_TIMER(a2)
	move.w	(a0)+,d1                  | period
	moveq	#0,d2
	move.b	(a0)+,d2                  | instrument
	moveq	#0,d3
	move.b	(a0)+,d3                  | volume
	move.l	a0,CH_PTR(a2)
	cmp.w	#SFX_CH,d6
	bne.s	3f
	tst.w	sfx_lock
	bne.s	5f                        | an explosion owns the channel
3:	tst.w	d1
	bne.s	4f
	clr.w	CH_VOL(a2)
	clr.w	CH_DECAY(a2)
	bra.s	5f
4:	bsr	note_on
5:	lea	CHSIZE(a2),a2
	addq.w	#1,d6
	cmp.w	#4,d6
	bne.s	1b

	tst.w	sfx_lock
	beq.s	6f
	subq.w	#1,sfx_lock
6:	moveq	#0,d2
	move.b	sfx_request,d2
	beq.s	8f
	clr.b	sfx_request
	cmp.b	#SFX_CRACKLE,d2
	bne.s	7f
	cmp.w	#10,sfx_lock              | do not cut a fresh boom short
	bgt.s	8f
7:	move.l	d2,-(sp)
	bsr	random
	and.w	#127,d0
	add.w	#400,d0                   | every bang has its own pitch
	move.w	d0,d1
	move.l	(sp)+,d2
	moveq	#56,d3
	lea	channels+SFX_CH*CHSIZE,a2
	moveq	#SFX_CH,d6
	bsr	note_on
	move.w	#24,sfx_lock

8:	tst.w	d5
	beq.s	11f
	move.w	d5,DMACON(a6)
	moveq	#8,d0                     | two periods of the lowest note
	bsr	wait_lines
	lea	channels,a2
	lea	0xa0(a6),a3
	moveq	#4-1,d6
9:	move.l	CH_INST(a2),d0
	beq.s	10f
	move.l	d0,a0
	move.l	(a0),(a3)                 | AUDxLC
	move.w	4(a0),4(a3)               | AUDxLEN
	move.w	CH_PER(a2),6(a3)
10:	lea	CHSIZE(a2),a2
	lea	16(a3),a3
	dbf	d6,9b
	or.w	#0x8000,d5
	move.w	d5,DMACON(a6)
	moveq	#3,d0
	bsr	wait_lines

11:	lea	channels,a2
	lea	0xa0(a6),a3
	moveq	#4-1,d6
12:	move.l	CH_INST(a2),d0
	beq.s	13f
	move.l	d0,a0
	move.l	6(a0),(a3)                | loop part, latched at the next wrap
	move.w	10(a0),4(a3)
	bra.s	15f
13:	move.w	CH_VOL(a2),d0             | software envelope
	sub.w	CH_DECAY(a2),d0
	bcs.s	14f
	cmp.w	CH_SUS(a2),d0
	bcc.s	16f
14:	move.w	CH_SUS(a2),d0
	tst.w	CH_DECAY(a2)
	bne.s	16f
	move.w	CH_VOL(a2),d0
16:	move.w	d0,CH_VOL(a2)
15:	move.w	CH_VOL(a2),d0
	lsr.w	#8,d0
	move.w	d0,8(a3)
	lea	CHSIZE(a2),a2
	lea	16(a3),a3
	dbf	d6,12b
	rts

| d1 = period, d2 = instrument, d3 = volume, d6 = channel, a2 = state
note_on:
	lea	instruments,a0
	lsl.w	#4,d2
	add.w	d2,a0
	move.l	a0,CH_INST(a2)
	move.w	d1,CH_PER(a2)
	lsl.w	#8,d3
	move.w	d3,CH_VOL(a2)
	move.w	12(a0),CH_DECAY(a2)
	move.w	14(a0),CH_SUS(a2)
	cmp.w	CH_SUS(a2),d3
	bcc.s	1f
	move.w	d3,CH_SUS(a2)             | quiet notes never swell
1:	bset	d6,d5
	rts

| wait d0 raster lines (Paula needs a moment to stop and latch)
wait_lines:
1:	move.b	VHPOSR(a6),d1
2:	cmp.b	VHPOSR(a6),d1
	beq.s	2b
	dbf	d0,1b
	rts

	.data
	.even
track_tab:
	.long	track0,track0_loop,track1,track1_loop,track2,track2_loop,track3,track3_loop
sfx_request:	.byte 0
	.even
sfx_lock:	.word 0

	.bss
	.even
channels:	.space 4*CHSIZE
	.text
