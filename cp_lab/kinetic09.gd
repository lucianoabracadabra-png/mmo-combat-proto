extends "res://cp_lab/motion08.gd"
# Presentation only. Explicit combat signals, no parsing of localized logs.
var seen_action=0
var seen_release=0
var seen_contact=[0,0]
var kinetic_run=0
var recoil=0.0
var recoil_dir=Vector3.ZERO
var smooth_velocity=Vector3.ZERO
var kinetic_pos=Vector3.ZERO
var trace_nodes=[]
var trace_life=[]
var trace_cursor=0
var trace_wait=0.0
var last_tip=Vector3.ZERO
var tip_valid=false
var kinetic_ready=false
func _ready():
	super._ready()
	for i in 24:
		var m=BoxMesh.new()
		m.size=Vector3(0.065,0.065,1)
		var n=equipment.piece(self,m,"ffdf99")
		n.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		n.hide()
		trace_nodes.append(n)
		trace_life.append(0.0)
	kinetic_ready=true
func trace_segment(a:Vector3,b:Vector3,color:Color):
	var length=a.distance_to(b)
	if length<0.025 or length>3.0: return
	var i=trace_cursor
	trace_cursor=(trace_cursor+1)%trace_nodes.size()
	var n=trace_nodes[i]
	n.position=(a+b)*0.5
	n.look_at(b,Vector3.UP if absf(a.direction_to(b).dot(Vector3.UP))<0.95 else Vector3.RIGHT)
	n.scale=Vector3(1,1,length)
	n.material_override.albedo_color=color
	trace_life[i]=0.16
	n.show()
func _physics_process(delta):
	var dt=minf(delta,0.05)
	super._physics_process(dt)
	if not kinetic_ready: return
	if kinetic_run!=r.get_instance_id():
		kinetic_run=r.get_instance_id()
		seen_action=0
		seen_release=0
		seen_contact=[0,0]
		kinetic_pos=r.pos
		smooth_velocity=Vector3.ZERO
		recoil=0
		tip_valid=false
		for i in trace_nodes.size():
			trace_life[i]=0
			trace_nodes[i].hide()
	if frozen or guide: return
	var displacement=r.pos-kinetic_pos
	kinetic_pos=r.pos
	smooth_velocity=smooth_velocity.lerp(displacement/maxf(dt,0.001),1-exp(-dt*12))
	var kit=r.role()
	var local=smooth_velocity.rotated(Vector3.UP,-hero.rotation.y)
	if seen_action!=r.visual_action:
		seen_action=r.visual_action
		tip_valid=false
	if seen_release!=r.visual_release:
		seen_release=r.visual_release
		recoil=0.32
		recoil_dir=r.facing
		if kit in [1,2]:
			for k in 4:
				burst(r.pos+Vector3.UP*1.15+r.facing*0.6,r.facing.rotated(Vector3.UP,(k-1.5)*0.18),kit)
	for i in 2:
		if seen_contact[i]!=r.visual_contact[i]:
			seen_contact[i]=r.visual_contact[i]
			for k in 6:
				burst(r.visual_contact_pos[i]+Vector3.UP*0.9,Vector3(cos(k*TAU/6),0.35,sin(k*TAU/6)),kit)
	recoil=maxf(0,recoil-dt)
	var u=1-recoil/0.32
	var strike_phase=sin(PI*pow(u,0.55)) if recoil>0 else 0.0
	var recover=sin(PI*clampf((u-0.55)/0.45,0,1))*0.18 if recoil>0 else 0.0
	var prepare=clampf(r.cast/0.25,0,1) if r.aim>=0 else 0.0
	var dash_weight=1.0 if r.dash_time>0 else 0.0
	var crouch=[0.04,0.0,0.05,0.14][kit]
	for j in body_parts.size():
		var n=body_parts[j]
		var p=bases[j].origin
		if p.y>0.85:
			n.position.y-=crouch+dash_weight*0.10
			n.rotation.x+=clampf(-local.z*0.035,-0.22,0.22)+dash_weight*0.22
			n.rotation.z+=clampf(-local.x*0.035,-0.20,0.20)
			n.position.z+=(-0.14 if kit in [0,3] else 0.10)*strike_phase
			if absf(p.x)>0.3:
				n.rotation.x+=prepare*[0.55,0.85,0.65,0.30][kit]-strike_phase*[0.9,0.65,0.35,0.85][kit]+recover
				if kit==3: n.rotation.y+=signf(p.x)*strike_phase*0.45
	var w=equipment.weapons[equipped]
	w.rotation.x+=prepare*0.35-strike_phase*[0.65,0.40,0.25,0.55][kit]+recover
	w.rotation.y+=strike_phase*[1.1,0.12,0.08,0.65][kit]
	w.position.z+=strike_phase*(-0.18 if kit in [0,3] else 0.12)
	if kit==3:
		second.rotation.x-=r.hands[1]*4
		second.rotation.y-=strike_phase*0.55
	trace_wait=maxf(0,trace_wait-dt)
	if kit in [0,3] and recoil>0 and active and started:
		var tip=w.global_position+w.global_basis*Vector3(0,0.85,0)
		if trace_wait<=0:
			if tip_valid: trace_segment(last_tip,tip,Color("ffe4a0" if kit==0 else "c9aaff"))
			last_tip=tip
			tip_valid=true
			trace_wait=0.025
	else: tip_valid=false
	for i in trace_nodes.size():
		if trace_life[i]<=0: continue
		trace_life[i]=maxf(0,trace_life[i]-dt)
		var n=trace_nodes[i]
		var color=n.material_override.albedo_color
		color.a=trace_life[i]/0.16
		n.material_override.albedo_color=color
		n.visible=trace_life[i]>0
