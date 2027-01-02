extends "res://cp_lab/classes06.gd"
var village
var overlay
var pitch=48.0
var zoom=14.5
var orbit=false
var hover=-1
var lock_on=false
var markers=[]
var danger=[]
var arms=[]
var hp_last=[]
var was_wave=0
var feedbacks=[]
var flash=[0.,0.,0.]
var swing=0.0
var last_cast=0.0
var last_cd=0.0
var cursor=Vector2(-100,-100)
var pivot=Vector3.ZERO
var ready_view=false
var combat_id=0
var maxlife=[96,70]

func band(parent,radius,color):
	var mesh=TorusMesh.new()
	mesh.inner_radius=radius-0.07
	mesh.outer_radius=radius
	mesh.rings=48
	mesh.ring_segments=6
	var obj=equipment.piece(parent,mesh,color)
	obj.position.y=0.085
	return obj
func shape(parent,p,size,color):
	var obj=part(parent,p,size,color,1)
	obj.mesh.radial_segments=8
	obj.mesh.rings=4
	return obj
func _ready():
	super._ready()
	village=preload("res://cp_lab/village07.gd").new()
	add_child(village)
	village.setup(self)
	for i in 2:
		var b=beasts[i]
		b.get_child(0).hide()
		labels[i].hide()
		var body=Node3D.new()
		b.add_child(body)
		arms.append(body)
		if i==0:
			shape(body,Vector3(0,0.95,0),Vector3(1.62,1.56,1.35),"933a28")
			shape(body,Vector3(0,1.6,-0.25),Vector3(0.9,0.8,0.86),"482e2c")
			part(body,Vector3(0,1.2,-0.57),Vector3(0.5,0.5,0.23),"f38336").rotation.z=PI/4
			for side in [-1,1]:
				shape(body,Vector3(side*0.77,1.27,0),Vector3(0.87,1,1),"c95731")
				shape(body,Vector3(side*0.88,0.71,-0.25),Vector3(0.72,0.84,0.84),"5c3930")
				part(body,Vector3(side*0.43,1.88,-0.19),Vector3(0.28,0.27,0.28),"ffe0a6",2).rotation.z=-side*0.58
				shape(body,Vector3(side*0.45,0.26,0),Vector3(0.72,0.57,0.93),"482e2c")
		else:
			part(body,Vector3(0,0.63,0),Vector3(1.37,0.61,1.37),"593277",2)
			shape(body,Vector3(0,1.1,-0.1),Vector3(1.02,1,1.04),"a065ca")
			shape(body,Vector3(0,1.05,-0.46),Vector3(0.75,0.62,0.47),"271e38")
			shape(body,Vector3(0,0.85,0.46),Vector3(0.85,0.91,0.82),"a87542")
			for side in [-1,1]:
				part(body,Vector3(side*0.46,0.68,-0.38),Vector3(0.19,0.21,0.6),"ebcc95").rotation.x=-0.5
		markers.append(band(b,1.04 if i==0 else 0.83,"ffe376"))
		danger.append(band(b,2.45 if i==0 else 1.2,"ff4a27"))
	for side in [-1,1]:
		shape(hero,Vector3(side*0.4,1.42,0),Vector3(0.39,0.4,0.58),"93bcc7")
		shape(hero,Vector3(side*0.2,0.18,-0.06),Vector3(0.36,0.36,0.52),"263344")
	shape(hero,Vector3(0,1.88,0.02),Vector3(0.63,0.48,0.64),"27374b")
	part(hero,Vector3(0,1.07,0.26),Vector3(0.65,0.94,0.13),"125078").rotation.x=-0.17
	band(hero,0.62,"69efff")
	for crate in crates:
		for x in [-0.49,0.49]: part(crate,Vector3(x,0,0),Vector3(0.08,0.61,0.61),"6e452a")
	overlay=preload("res://cp_lab/hud07.gd").new()
	overlay.lab=self
	hud.get_parent().add_child(overlay)
	hud.hide()
	metrics.hide()
	prompt.hide()
	for l in bar: l.get_parent().hide()
	help.z_index=20
	ready_view=true
	pivot=r.pos+Vector3.UP
	cam.fov=57
	draw_state()
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and orbit:
		orbit=false
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func pick(p):
	var best_i=-1
	var score=1.1
	for i in 2:
		if r.life[i]<=0: continue
		var world=r.mob[i]+Vector3.UP
		if cam.is_position_behind(world): continue
		var screen=cam.unproject_position(world)
		var radius=maxf(24,cam.unproject_position(world+cam.global_basis.x*(1.18 if i==0 else 0.9)).distance_to(screen))
		var dist=p.distance_to(screen)/radius
		if overlay.plates[i].has_point(p): return i
		if dist<score:
			score=dist
			best_i=i
	return best_i
func _input(e):
	if not ready_view: return
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_RIGHT:
		orbit=e.pressed and not guide
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if orbit else Input.MOUSE_MODE_VISIBLE
		hover=-1
		return
	if e is InputEventMouseMotion:
		if orbit:
			yaw-=e.relative.x*0.006
			pitch=clampf(pitch+e.relative.y*0.25,15,86)
			lock_on=false
		elif not guide: cursor=e.position
		return
	if e is InputEventMouseButton and not guide:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if e.pressed: zoom=clampf(zoom*(0.89 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.12),4.5,23)
			return
		if e.button_index==MOUSE_BUTTON_LEFT and e.pressed and not orbit and not r.supplies:
			var i=pick(e.position)
			if i>=0:
				r.target=i
				if e.double_click and active and not frozen and not r.stop and not r.between:
					r.auto_hit=true
					started=true
				return
	if e is InputEventKey and e.pressed and not e.echo and not guide:
		var code=e.physical_keycode if e.physical_keycode else e.keycode
		match code:
			KEY_O:
				pitch=82 if pitch<69 else 37
				return
			KEY_L:
				lock_on=not lock_on
				return
			KEY_HOME:
				pitch=48
				zoom=14.5
				yaw=0
				lock_on=false
				return
			KEY_Q,KEY_E: lock_on=false
			KEY_TAB:
				if not started and active:
					r.swap()
					return
	super._input(e)
func _physics_process(dt):
	if not ready_view: return
	if lock_on and r.life[r.target]>0 and not guide:
		var dir=r.mob[r.target]-r.pos
		if dir.length()>0.3: yaw=lerp_angle(yaw,atan2(-dir.x,-dir.z),1-exp(-dt*6))
	super._physics_process(dt)
func draw_state():
	super.draw_state()
	if not ready_view: return
	var dt=minf(0.05,get_physics_process_delta_time())
	var rad=deg_to_rad(pitch)
	var offset=Vector3(0,sin(rad),cos(rad)).rotated(Vector3.UP,yaw)
	var front=Vector3.FORWARD.rotated(Vector3.UP,yaw)
	var aim=r.pos+Vector3.UP*0.86+front*zoom*0.145
	if lock_on and r.life[r.target]>0: aim=r.pos.lerp(r.mob[r.target],0.42)+Vector3.UP
	if pivot.distance_to(aim)>6 or not started: pivot=aim
	pivot=pivot.lerp(aim,1-exp(-dt*16))
	cam.position=pivot+offset*zoom
	cam.look_at(pivot)
	if not orbit: hover=pick(cursor)
	var subjects=[r.pos,r.cart]
	var values=[r.life[0],r.life[1],r.hp]
	if was_wave!=r.wave or hp_last.is_empty() or combat_id!=r.get_instance_id():
		combat_id=r.get_instance_id()
		was_wave=r.wave
		maxlife=r.life.duplicate()
		hp_last=values.duplicate()
		feedbacks.clear()
	for i in 3:
		flash[i]=maxf(0,flash[i]-dt)
		var loss=hp_last[i]-values[i]
		if loss!=0:
			feedbacks.append({"pos":(r.pos if i==2 else r.mob[i])+Vector3.UP*1.6,"life":0.85,"loss":loss,"hero":i==2})
			flash[i]=0.16
	hp_last=values
	for f in feedbacks.duplicate():
		f.life-=dt
		if f.life<=0: feedbacks.erase(f)
	for i in 2:
		if r.life[i]<=0: continue
		subjects.append(r.mob[i])
		var d=(r.pos if i==0 else r.cart)-r.mob[i]
		if d.length()>0.01: arms[i].rotation.y=atan2(-d.x,-d.z)
		markers[i].visible=i==r.target or hover==i
		markers[i].material_override.albedo_color=Color("ffe267" if i==r.target else "fcffff")
		danger[i].visible=r.clock[i]>0 or (i==0 and r.spell>0)
		danger[i].material_override.albedo_color=Color("db84ff" if i==0 and r.spell>0 else "ff402b")
		arms[i].position.y=0.05*sin(7*r.time+i)+flash[i]
		arms[i].rotation.x=-0.27 if danger[i].visible else flash[i]*1.7
		for part_node in arms[i].get_children():
			part_node.material_override.emission_enabled=flash[i]>0.04
			part_node.material_override.emission=Color("ffb873")
		arms[i].scale=Vector3.ONE*(1+flash[i]*0.6)
	village.clear_sight(cam.position,subjects)
	if (r.gcd>last_cd+0.15 and r.aim<0) or (last_cast>0 and r.aim<0): swing=0.26
	last_cd=r.gcd
	last_cast=r.cast if r.aim>=0 else 0
	swing=maxf(0,swing-dt)
	if r.role()==0:
		var weapon=equipment.weapons[equipped]
		weapon.rotation.y=0.2+sin(swing*PI/0.26)*1.3
		weapon.rotation.x+=swing*1.5
	if r.role()==2:
		equipment.weapons[equipped].rotation.x=-0.25-swing*1.7
		equipment.weapons[equipped].position.z=-0.53+swing
	else: equipment.weapons[equipped].position.z=-0.22
	overlay.queue_redraw()
