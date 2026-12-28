| Bootblock: load the demo from the raw disk into chip RAM, relocate, run.
| On entry a1 = trackdisk IORequest, a6 = ExecBase.

.equ LINKBASE, 0x100000

	.text
	.ascii	"DOS\0"
	.long	0                         | checksum (patched by build.py)
	.long	880
	bra.w	start
loadsize:	.long 0                   | patched: bytes to read
memsize:	.long 0                   | patched: chip RAM needed
reloff:		.long 0                   | patched: offset of relocation table

start:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	a1,a5
	move.l	memsize(pc),d0
	move.l	#0x10002,d1               | MEMF_CHIP | MEMF_CLEAR
	jsr	-198(a6)                  | AllocMem
	tst.l	d0
	beq.s	fail
	move.l	d0,a4

	move.l	a5,a1
	move.w	#2,28(a1)                 | CMD_READ
	move.l	loadsize(pc),36(a1)
	move.l	a4,40(a1)
	move.l	#1024,44(a1)
	jsr	-456(a6)                  | DoIO
	tst.l	d0
	bne.s	fail
	move.l	a5,a1
	move.w	#9,28(a1)                 | TD_MOTOR off
	clr.l	36(a1)
	jsr	-456(a6)

	move.l	a4,d2
	sub.l	#LINKBASE,d2
	move.l	reloff(pc),d0
	lea	(a4,d0.l),a0
	move.l	(a0),d1
	clr.l	(a0)+
	bra.s	2f
1:	move.l	(a0),d0
	clr.l	(a0)+                     | the table sits in what becomes BSS
	add.l	d2,(a4,d0.l)
2:	subq.l	#1,d1
	bpl.s	1b

	jsr	-636(a6)                  | CacheClearU
	jmp	(a4)

fail:	move.w	#0x0f00,0xdff180
	bra.s	fail
