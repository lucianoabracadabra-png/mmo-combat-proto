extends "res://cp_lab/view07.gd"
# Visual-only motion layer: authoritative positions and damage remain in Combat.
var motion_ready=false
var gait=0.0
var previous_pos=Vector3.ZERO
var motion_id=0
var body_parts=[]
var bases=[]
var pose=0.0
var pose_slot=0
var previous_events=0
var fx=[]
var fx_age=[]
var fx_origin=[]
var fx_dir=[]
var fx_kind=[]
func _ready():
	super._ready()
	for n in hero.get_children():
		if n is MeshInstance3D and n != shield and n != sword and n.position.y>0.12:
			body_parts.append(n)
			bases.append(n.transform)
	for i in 18:
		var m=SphereMesh.new()
		m.radius=0.09
		m.height=0.18
		m.radial_segments=6
		m.rings=3
		var node=equipment.piece(self,m,"ffdd99")
		node.hide()
		fx.append(node)
		fx_age.append(0.0)
		fx_origin.append(Vector3.ZERO)
		fx_dir.append(Vector3.ZERO)
		fx_kind.append(0)
	previous_pos=r.pos
	motion_ready=true
func burst(at,dir,kind):
	for i in fx.size():
		if fx_age[i]>0: continue
		fx_age[i]=0.38
		fx_origin[i]=at
		fx_dir[i]=dir
		fx_kind[i]=kind
		fx[i].material_override.albedo_color=Color(["ffd18b","70dcff","f8e28a","dca6ff"][kind])
		fx[i].show()
		return
func _physics_process(dt):
	super._physics_process(minf(dt,0.05))
	if not motion_ready: return
	if motion_id!=r.get_instance_id():
		motion_id=r.get_instance_id()
		previous_pos=r.pos
		previous_events=0
		pose=0
		for i in fx.size():
			fx_age[i]=0
			fx[i].hide()
	if frozen or guide: return
	var displacement=r.pos-previous_pos
	previous_pos=r.pos
	var speed=displacement.length()/maxf(dt,0.001)
	var stride=clampf(speed/5.4,0,1)
	gait+=displacement.length()*5.8
	var local=displacement.rotated(Vector3.UP,-hero.rotation.y)
	var kit=r.role()
	for j in range(previous_events,r.events.size()):
		var message=str(r.events[j][1])
		if message.begins_with("WAR-") or message.begins_with("MAG-") or message.begins_with("ARC-") or message.begins_with("ROG-"):
			if not message.ends_with("soltura"):
				pose=0.42
				pose_slot=r.slot
		if message.contains(" −") and not message.contains("HP"):
			for k in 5:
				burst(r.mob[r.target]+Vector3.UP*0.85,Vector3(cos(k*TAU/5),0.5,sin(k*TAU/5)),kit)
	previous_events=r.events.size()
	pose=maxf(0,pose-dt)
	var phase=sin(PI*pose/0.42)
	var wind=clampf(r.cast/0.6,0,1) if r.aim>=0 else 0.0
	for j in body_parts.size():
		var n=body_parts[j]
		n.transform=bases[j]
		var p=bases[j].origin
		var side=signf(p.x)
		if p.y<0.85:
			n.rotation.x=sin(gait+ (PI if side<0 else 0.0))*0.55*stride
			n.position.y+=maxf(0,sin(gait+(PI if side<0 else 0.0)))*0.10*stride
			n.position.z+=cos(gait+(PI if side<0 else 0.0))*0.12*stride
		else:
			n.position.y+=absf(sin(gait))*0.055*stride
			n.rotation.z+=clampf(-local.x*2.0,-0.18,0.18)
			if absf(p.x)>0.3:
				n.rotation.x+=-sin(gait+(PI if side<0 else 0.0))*0.35*stride
				n.rotation.x+=wind*0.6-phase*(0.9 if kit==0 or kit==3 else 0.45)
			else:
				n.rotation.y+=phase*(0.28 if kit==0 or kit==3 else 0.12)
		if r.guard and p.y>0.85: n.position.y-=0.08
	var weapon=equipment.weapons[equipped]
	weapon.position.y=1.0+absf(sin(gait))*0.055*stride
	weapon.rotation.z=phase*(0.65 if kit==0 else 0.18)
	if kit==1: weapon.rotation.x+=wind*0.6-phase*0.55
	if kit==3:
		weapon.rotation.y+=phase*0.8
		second.rotation.y=-phase*0.8
	if r.dash_time>0 and int(gait*3)%2==0:
		burst(r.pos+Vector3.UP*0.12,-r.dash_dir,kit)
	for i in fx.size():
		if fx_age[i]<=0: continue
		fx_age[i]=maxf(0,fx_age[i]-dt)
		var t=0.38-fx_age[i]
		fx[i].position=fx_origin[i]+fx_dir[i]*t*2.8+Vector3.UP*(t*0.8-t*t*2)
		fx[i].scale=Vector3.ONE*maxf(0.05,fx_age[i]/0.38)
		fx[i].visible=fx_age[i]>0
