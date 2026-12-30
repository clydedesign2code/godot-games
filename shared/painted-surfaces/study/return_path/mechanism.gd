extends RefCounted
## Input advances the three physical quantities. The art layer reads them.
## No timers or animated materials decide whether the player got it right.
enum Phase { RUB, ALIGN, HOIST, READ }
const SLOT := TAU/8.
const DRUM_TURN := TAU
const TRAVEL := .895
const RADIUS := TRAVEL / DRUM_TURN
const GOALS := [3,1,2,5,7,4,0,6]
const START := [0,5,4,2,4,1,2,7]
var phase := Phase.RUB
var target := 3
var slot := 0
var wipe := 0.
var drum := 0.
var angle := 0.
var turned := 0.
var resting := 0.
var after := 0.
var sweep_age := 1.
var age := 0.
var reveal := 0.
var mistakes := 0
var rattle := 0.
var trail_fade := 0.
var mode_clock := 0.
var held := false
var ask_to_release := false
var want_confirm := false
var speed := 0.
var hand := 0.
var sketch := 0.
var show_clue := false
var passed := false

func _init(which:int=0) -> void:
	target=GOALS[posmod(which,GOALS.size())]
	slot=START[posmod(which,START.size())]
	angle=slot*SLOT
	turned=angle
	resting=angle

func aim(dir:int) -> void:
	if phase!=Phase.ALIGN or dir==0:return
	if absf(turned-angle)>1.4*SLOT:return
	var d:=signi(dir)
	# Right moves the top of the wheel to the right (clockwise).
	slot=posmod(slot-d,8)
	turned-=d*SLOT
	want_confirm=false
	rattle=0.
	show_clue=false

func depress() -> void:
	if held:return
	held=true
	if phase==Phase.ALIGN and not ask_to_release and rattle<=0.:
		want_confirm=true

func release() -> void:
	held=false
	ask_to_release=false

func cancel_input() -> void:
	release()
	want_confirm=false

func confirm() -> void:
	want_confirm=false
	if slot!=target:
		mistakes+=1
		rattle=.60
		return
	phase=Phase.HOIST
	mode_clock=0.
	show_clue=false
	resting=angle

func update(dt:float) -> void:
	# Bounded substeps keep a tap and a long hold consistent across frame rates.
	var left:=clampf(dt,0.,.25)
	while left>0.000001:
		var step:=minf(left,1./120.)
		tick(step)
		left-=step

func tick(dt:float) -> void:
	age+=dt
	mode_clock+=dt
	sweep_age+=dt
	rattle=maxf(0.,rattle-dt)
	match phase:
		Phase.RUB:
			hand=move_toward(hand,1. if held else 0.,dt*6.4)
			if held and hand>.35:
				sweep_age=0.
				wipe=minf(1.,wipe+dt*.70*smoothstep(.35,1.,hand))
			if wipe>=1.:
				phase=Phase.ALIGN
				ask_to_release=held
				mode_clock=0.
		Phase.ALIGN:
			hand=move_toward(hand,0.,dt*3.0)
			reveal=minf(.55,reveal+dt)
			angle=move_toward(angle,turned,dt*minf(4.65,.45+absf(turned-angle)*21.))
			if want_confirm and absf(turned-angle)<.00001 and rattle<=0.:
				confirm()
		Phase.HOIST:
			hand=0.
			reveal=minf(.55,reveal+dt)
			var active:=held and mode_clock>=.20
			speed=move_toward(speed,.38,dt*1.25) if active else 0.
			if active:
				drum=minf(1.,drum+speed*dt)
				trail_fade=move_toward(trail_fade,1.,dt*11.)
			else:
				trail_fade=move_toward(trail_fade,0.,dt*3.5)
			angle=resting-drum*DRUM_TURN
			if drum>=1.:
				speed=0.
				phase=Phase.READ
				mode_clock=0.
				ask_to_release=held
				trail_fade=0.
		Phase.READ:
			after+=dt
			# The line only connects once the shutter is fully up.
			sketch=minf(1.,maxf(0.,(after-.24)/1.31))
			passed=sketch>=1.

func height() -> float:
	return RADIUS*DRUM_TURN*drum

func display_angle() -> float:
	var wobble:=0.
	if rattle>0.:
		var u:=1.-rattle/.60
		wobble=.075*sin(u*TAU*2.35)*sin(u*PI)*(1.-u)
	return angle+wobble

func ink_arc() -> Vector4:
	var stroke:=drum*DRUM_TURN
	var strength:=trail_fade*(1.-smoothstep(2.07,3.54,stroke))
	return Vector4(minf(1.,stroke/2.07),smoothstep(.10,2.1,stroke),strength,smoothstep(1.83,3.59,stroke))
