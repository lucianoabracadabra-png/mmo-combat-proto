extends Node3D
const Run=preload("res://cp_lab/run.gd")
var r=Run.new()
var cam=Camera3D.new()
var hero=Node3D.new()
var wagon=Node3D.new()
var beasts=[Node3D.new(),Node3D.new()]
var crates=[]
var labels=[]
var legs=[]
var shield
var sword
var hud=Label.new()
var prompt=Label.new()
var yaw=0.0
var bank=0
var trip=1
var active=true
var started=false
var frozen=false
var keys={}
var post
func down(k):
	return keys.get(k,false)
func movement():
	return Vector3(int(down(KEY_D))-int(down(KEY_A)),0,int(down(KEY_S))-int(down(KEY_W))).rotated(Vector3.UP,yaw)
func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		keys.clear()
		if started and active: frozen=true
var purchases=0
func part(parent,p,s,c,kind=0):
	var n=MeshInstance3D.new()
	if kind==0:
		n.mesh=BoxMesh.new()
		n.mesh.size=s
	elif kind==1:
		n.mesh=SphereMesh.new()
		n.scale=s
	else:
		n.mesh=CylinderMesh.new()
		n.mesh.top_radius=0
		n.scale=s
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(c)
	n.material_override=mat
	parent.add_child(n)
	n.position=p
	return n
func _ready():
	for n in [cam,hero,wagon,beasts[0],beasts[1]]: add_child(n)
	var light=DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees=Vector3(-58,-35,0)
	light.light_energy=1.35
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("27333e")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=0.55
	cam.environment=env
	part(self,Vector3(0,-0.12,-15),Vector3(13,0.2,46),"495457")
	for z in range(-34,7,2):
		for x in [-6,6]: part(self,Vector3(x,0,z),Vector3(0.09,0.04,1),"bdc8b6")
	part(self,Vector3(0,0,-32),Vector3(12,0.03,0.4),"52ddad")
	part(hero,Vector3(0,1.15,0),Vector3(0.65,0.8,0.42),"419de0")
	part(hero,Vector3(0,1.78,0),Vector3(0.52,0.3,0.52),"efc69b",1)
	for side in [-1,1]:
		legs.append(part(hero,Vector3(side*0.19,0.4,0),Vector3(0.25,0.8,0.3),"203954"))
		part(hero,Vector3(side*0.43,1.15,0),Vector3(0.18,0.64,0.24),"7dc8ff")
		for z in [-0.58,0.58]: part(wagon,Vector3(side*0.83,0.33,z),Vector3(0.22,0.65,0.6),"282830")
	shield=part(hero,Vector3(0,1,-0.55),Vector3(1.55,1.3,0.12),"45ebff")
	sword=part(hero,Vector3(0.44,0.94,-0.53),Vector3(0.12,0.13,1.28),"ffecae")
	part(wagon,Vector3(0,0.56,0),Vector3(1.65,0.32,2),"845634")
	for i in 3: crates.append(part(wagon,Vector3(0,1,i*0.62-0.62),Vector3(1.38,0.58,0.56),"e2a446"))
	for i in 2:
		part(beasts[i],Vector3(0,0.77,0),Vector3(1.45,1.5,1.45) if i==0 else Vector3(1.4,0.76,1.4),"e36454" if i==0 else "be86ee",i*2)
		var l=Label3D.new()
		beasts[i].add_child(l)
		l.position.y=2.1+i*0.6
		l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test=true
		l.font_size=36
		l.pixel_size=0.009
		labels.append(l)
	var canvas=CanvasLayer.new()
	add_child(canvas)
	for l in [hud,prompt]:
		canvas.add_child(l)
		l.add_theme_font_size_override("font_size",20)
		l.add_theme_constant_override("outline_size",7)
		l.add_theme_color_override("font_outline_color",Color("111820"))
	post=part(self,Vector3(0,0.02,-14),Vector3(6,0.04,5),"c79739")
	for x in [-3,3]: part(post,Vector3(x,1,0),Vector3(0.2,2,0.2),"ffcf46")
	hud.position=Vector2(25,18)
	prompt.position=Vector2(25,586)
	draw_state()
func _input(e):
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): yaw-=e.relative.x*0.006
	var k=0
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
		k=KEY_1
	elif e is InputEventKey and not e.echo:
		k=e.physical_keycode if e.physical_keycode!=0 else e.keycode
	else: return
	keys[k]=e.pressed
	if not e.pressed: return
	if k==KEY_R:
		if active and started:
			r.log_event("Reinício")
			record_run()
		reset_run(r.upgrade if active else purchases)
		return
	if not active:
		if k in [KEY_ENTER,KEY_KP_ENTER]:
			reset_run(purchases)
			started=true
		elif bank>=2 and purchases==0 and k in [KEY_B,KEY_G]:
			purchases=1 if k==KEY_B else 2
			bank-=2
		return
	if k in [KEY_ESCAPE,KEY_P]:
		frozen=not frozen
		return
	if frozen: return
	if r.supplies:
		if k in [KEY_1,KEY_2]:
			r.depart(k==KEY_1)
			keys.erase(k)
		return
	if k in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_TAB,KEY_1,KEY_2,KEY_3,KEY_SPACE,KEY_SHIFT,KEY_ENTER,KEY_KP_ENTER,KEY_F]:
		started=true
	match k:
		KEY_TAB: r.swap()
		KEY_1: r.attack(false)
		KEY_2: r.attack(true)
		KEY_3: r.interrupt()
		KEY_SHIFT: r.dash(movement())
		KEY_F: r.interact()
func reset_run(bonus):
	r=Run.new(1 if trip%2 else -1,bonus)
	keys.clear()
	purchases=0
	active=true
	started=false
	frozen=false
	yaw=0
func record_run():
	var path="user://caravana02.jsonl"
	var f=FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(JSON.stringify({"viagem":trip,"bonus":r.upgrade,"resultado":r.result,"tempo":r.time,"hp":r.hp,"carga":r.cargo,"renda":r.reward(),"bloqueios":r.blocked,"eventos":r.events}))
func _physics_process(dt):
	yaw+=(int(down(KEY_Q))-int(down(KEY_E)))*dt*2
	if active and started and not frozen:
		var m=movement()
		if down(KEY_1) and not r.supplies and r.pos.distance_to(r.mob[r.target])<=r.reach(): r.attack(false)
		r.tick(dt,m,down(KEY_SPACE))
		for i in 2: legs[i].rotation.x=sin(r.time*12+i*PI)*0.45*m.limit_length().length()
		if r.result!="":
			active=false
			bank+=r.reward()
			record_run()
			trip+=1
	draw_state()
func draw_state():
	post.visible=r.wave==1
	hero.position=r.pos
	hero.rotation.y=atan2(-r.facing.x,-r.facing.z)
	shield.visible=r.guard
	sword.rotation.x=r.cast if r.aim>=0 else 0.0
	wagon.position=r.cart
	for i in 3: crates[i].visible=i<r.cargo
	for i in 2:
		beasts[i].position=r.mob[i]
		beasts[i].visible=r.life[i]>0
		labels[i].modulate=Color.YELLOW if r.clock[i]>=0 else Color.WHITE
		labels[i].text=("▶ " if r.target==i else "")+Run.NAMES[i]+"  "+str(r.life[i])
		if r.clock[i]>=0: labels[i].text+=("\nGOLPE " if i==0 else "\nROUBO ")+"%.1f"%r.clock[i]
	var center=r.pos+r.pos.direction_to(r.cart)*minf(1.7,r.pos.distance_to(r.cart)*0.38)
	cam.position=center+Vector3(0,9,10).rotated(Vector3.UP,yaw)
	cam.look_at(center+Vector3.UP*0.5)
	hud.text="CARAVANA   /   %02d      Vida %d      Caixas %d/3      Posto %.1f m      %.1f s      Saldo %d"%[trip if active else trip-1,r.hp,r.cargo,maxf(0,32+r.cart.z),r.time,bank]
	hud.text+="\nÍmpeto %d/3     Recarga %.1f     %s     %s"%[r.power,r.gcd,"GUARDA" if r.guard else "","Aproxime-se da carroça" if r.pos.distance_to(r.cart)>=5 else ""]
	if r.time<r.until: hud.text+="\n"+r.notice
	hud.text+="\nTrecho %d/2     Passo %.1f s     %s"%[r.wave,r.dash_cd,("Alvo  %s  %.1f m"%[Run.NAMES[r.target],r.pos.distance_to(r.mob[r.target])]) if r.life.max()>0 else "Caminho livre"]
	prompt.text="WASD  mover     Q/E  câmera     Tab  alvo     Espaço  guarda     Shift  passo     R  reiniciar     P  pausa\n1 ou clique  Talho (segure para repetir)     2  Golpe de Peso     3  Interromper (%.1f s)     F  interagir"%r.break_cd
	if not active:
		prompt.text+="\n%s  •  +%d moedas  •  %d bloqueios     Enter  viajar de novo\n"%[r.result,r.reward(),r.blocked]
		prompt.text+=["Por 2 moedas     B  atrasar roubo     G  bloquear todo dano frontal","Blindagem comprada","Guarda reforçada comprada"][purchases]
	elif frozen: prompt.text="PAUSA     P ou Esc para continuar"
	elif not started: prompt.text+="\nMova-se com WASD para começar. Proteja as caixas até o posto verde."
	elif r.supplies: prompt.text="SUPRIMENTOS     1  recuperar até 55 de vida      2  repor uma caixa     •     A viagem continua após a escolha."
	elif r.stop: prompt.text+="\nAproxime-se da carroça na área amarela e aperte F para escolher suprimentos."
	elif r.wave==1 and r.cart.z<=-14: prompt.text+="\nElimine as ameaças para liberar o posto de apoio."
