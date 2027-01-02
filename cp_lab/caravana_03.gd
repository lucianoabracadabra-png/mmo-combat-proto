extends "res://cp_lab/lab.gd"
## Camada experimental. O contrato comum conserva os parâmetros da Caravana 02.
const FILE="user://cp05_records.json"
const TITLES=["Escolta", "Carga selada", "Expresso"]
const RULES=["1 moeda por caixa", "Sem roubos: +3 moedas", "Até 33 s: +2 moedas"]
class Expedition extends "res://cp_lab/kits.gd":
	var contract=0
	var stolen=0
	var swept=0
	var interrupted=0
	var auto_hit=false
	var arc_time=0.0
	var arc_direction=Vector3.FORWARD
	var arc_origin=Vector3.ZERO
	func impact(i):
		super.impact(i)
		if i==1: stolen+=1
	func interrupt():
		var before=break_cd
		super.interrupt()
		if break_cd>before: interrupted+=1
	func bonus_coins():
		if result!="Entrega": return 0
		if contract==1 and stolen==0: return 3
		if contract==2 and time<=33.0: return 2
		return 0
	func reward():
		return super.reward()+bonus_coins()
	func sweep():
		if role()!=0:
			special()
			return
		if guard or aim>=0 or gcd>0 or stop or dash_time>0: return
		if power<1:
			log_event("Arco de Ferro exige 1 de Ímpeto")
			return
		if life[target]<=0: return
		arc_origin=pos
		arc_direction=pos.direction_to(mob[target])
		if arc_direction==Vector3.ZERO: arc_direction=facing
		arc_time=0.25
		gcd=1.5
		power-=1
		var hits=0
		for i in 2:
			if life[i]<=0 or pos.distance_to(mob[i])>3.2: continue
			if pos.distance_to(mob[i])>0.01 and arc_direction.dot(pos.direction_to(mob[i]))<0.258819: continue
			life[i]=maxi(0,life[i]-22)
			hits+=1
		if life[target]==0 and life[1-target]>0: target=1-target
		swept+=hits
		log_event("Arco de Ferro • %d acertos"%hits)
	func tick(dt,move,shield_up):
		arc_time=maxf(0,arc_time-dt)
		if auto_hit and not shield_up and not stop and life[target]>0 and pos.distance_to(mob[target])<=reach():
			attack(false)
		super.tick(dt,move,shield_up)

var equipment
var practice=false
var choice=0
var best={}
var trail=[]
var show_trace=false
var ghost
var dropped_box
var beacon
var metrics
var arc=[]
var previous={}
var sample_at=0.0
var feedback=0.0
func _ready():
	if DisplayServer.get_name()!="headless" and FileAccess.file_exists(FILE):
		var data=JSON.parse_string(FileAccess.get_file_as_string(FILE))
		if data is Dictionary: best=data
	r=Expedition.new()
	super._ready()
	equipment=preload("res://cp_lab/loadout.gd").new()
	add_child(equipment)
	equipment.setup(hero)
	sword.visible=false
	metrics=Label.new()
	hud.get_parent().add_child(metrics)
	metrics.position=Vector2(25,168)
	metrics.add_theme_font_size_override("font_size",17)
	metrics.add_theme_constant_override("outline_size",5)
	metrics.add_theme_color_override("font_outline_color",Color.BLACK)
	ghost=part(self,Vector3.ZERO,Vector3(0.42,1.1,0.42),"71ffca")
	ghost.visible=false
	dropped_box=part(self,Vector3.ZERO,Vector3(0.9,0.85,0.9),"ffcb35")
	beacon=Label3D.new()
	dropped_box.add_child(beacon)
	beacon.position.y=1.3
	beacon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	beacon.no_depth_test=true
	beacon.font_size=42
	beacon.pixel_size=0.009
	beacon.modulate=Color.YELLOW
	for i in 17:
		var marker=part(self,Vector3.ZERO,Vector3(0.15,0.12,0.15),"ffbe4a")
		marker.visible=false
		arc.append(marker)
	draw_state()
func reset_run(bonus):
	super.reset_run(bonus)
	r=Expedition.new(1 if trip%2 else -1,bonus)
	r.contract=choice
	r.gear=equipment.selected
	r.arena=practice
	if practice: r.upgrade=0
	trail=[]
	sample_at=0.0
	feedback=0.0
func group_id():
	if r.arena: return "treino_%d"%r.gear
	return "%d_%d_%d_%d"%[r.contract,r.side_sign,r.upgrade,r.gear]
func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		var code=e.physical_keycode if e.physical_keycode else e.keycode
		if r.between and code==KEY_F and not frozen:
			r.next_wave()
			keys.clear()
			return
		if r.between and code not in [KEY_5,KEY_6,KEY_7,KEY_8,KEY_O,KEY_R,KEY_P,KEY_ESCAPE]: return
		if practice and code in [KEY_B,KEY_G,KEY_C,KEY_V]: return
		match code:
			KEY_M:
				if (not started or not active) and purchases==0 and (not active or r.upgrade==0):
					practice=not practice
					reset_run(0)
				return
			KEY_O:
				equipment.top=not equipment.top
				return
			KEY_5,KEY_6,KEY_7,KEY_8:
				if active and started and not r.between:
					r.log_event("R para reiniciar e escolher equipamento")
					return
				if code==KEY_8: equipment.selected=equipment.selected ^ 1
				else: equipment.selected=(code-KEY_5)*2
				if active: r.gear=equipment.selected
				return
			KEY_C:
				if practice: return
				if not started or not active:
					choice=(choice+1)%3
					if active: r.contract=choice
				return
			KEY_V:
				show_trace=not show_trace
				return
			KEY_T:
				if active and not frozen and not r.supplies:
					r.auto_hit=not r.auto_hit
					started=true
				return
			KEY_4:
				if active and started and not frozen and not r.supplies: r.sweep()
				return
	if r.between and e is InputEventMouseButton: return
	super._input(e)
func _physics_process(dt):
	if r.between:
		draw_state()
		return
	if active and started and not frozen:
		if r.time>=sample_at and not r.stop:
			trail.append([snappedf(r.pos.x,0.01),snappedf(r.pos.z,0.01)])
			sample_at+=0.1
		feedback=maxf(0,feedback-dt)
		var hp_before=r.hp
		var before=r.cargo
		super._physics_process(dt)
		if r.hp<hp_before or r.cargo<before: feedback=0.35
	else: super._physics_process(dt)
func record_run():
	if OS.has_feature("dedicated_server") or DisplayServer.get_name()=="headless":
		if r.result=="": return
	var id=group_id()
	var data={"id":id,"arma":equipment.catalog[r.gear].id,"flechas":r.fired,"contatos_flecha":r.landed,"contrato":"Treino" if practice else TITLES[r.contract],"viagem":trip,"tempo":r.time,"resultado":r.result,
		"hp":r.hp,"caixas":r.cargo,"roubos":r.stolen,"recuperadas":r.recovered,"renda":r.reward(),"bloqueios":r.blocked,
		"interrupcoes":r.interrupted,"acertos_area":r.swept,"eventos":r.events}
	var path="user://caravana05.jsonl"
	var stream=FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if stream and DisplayServer.get_name()!="headless":
		stream.seek_end()
		stream.store_line(JSON.stringify(data))
	if r.result=="": return
	previous=data
	if r.result!="Entrega": return
	var old=best.get(id,{})
	if r.reward()>old.get("coins",-1) or (r.reward()==old.get("coins",-1) and r.time<old.get("secs",INF)):
		best[id]={"coins":r.reward(),"secs":r.time,"samples":trail}
		if DisplayServer.get_name()=="headless": return
		var f=FileAccess.open(FILE,FileAccess.WRITE)
		if f: f.store_string(JSON.stringify(best))
func draw_state():
	super.draw_state()
	if not metrics: return
	dropped_box.visible=active and r.rescue_left>0
	if dropped_box.visible:
		dropped_box.position=r.dropped+Vector3.UP*0.43
		var distance=r.pos.distance_to(r.dropped)
		var offset=(r.dropped-r.pos).rotated(Vector3.UP,-yaw)
		var sideways="direita" if offset.x>0 else "esquerda"
		var ahead="frente" if offset.z<0 else "trás"
		var direction=sideways if abs(offset.x)>abs(offset.z) else ahead
		beacon.text="F • %.1f s"%r.rescue_left
		if not frozen:
			var action="F  RECUPERAR" if distance<=r.RESCUE_RADIUS else "Corra para "+direction
			prompt.text+="\n%s     •     Caixa a %.1f m     •     %.1f s     %s"%[action,distance,r.rescue_left,"ÚLTIMA CAIXA" if r.cargo==0 else ""]
	var top=best.get(group_id(),{})
	var samples=top.get("samples",[])
	var index=int(r.time*10)
	ghost.visible=not practice and show_trace and active and index<samples.size()
	if ghost.visible:
		var p=samples[index]
		ghost.position=Vector3(p[0],0.62,p[1])
	for i in arc.size():
		arc[i].visible=r.arc_time>0
		if arc[i].visible:
			arc[i].position=r.arc_origin+Vector3.UP*0.18+r.arc_direction.rotated(Vector3.UP,deg_to_rad(-75+i*150.0/16))*3.2
	hud.modulate=Color("ffad86") if feedback>0 else Color.WHITE
	var title="C  trocar contrato" if not active or not started else "Em viagem"
	var trace="ligado" if show_trace else "desligado"
	var record="sem entrega comparável" if top.is_empty() else "%d moedas em %.1f s"%[top.coins,top.secs]
	metrics.text="%s   •   %s   /   %s\n4  Arco de Ferro    T  Talho automático %s    V  fantasma %s\nRecorde deste lado e equipamento • %s"%[title,TITLES[choice],RULES[choice],"ON" if r.auto_hit else "OFF",trace,record]
	if active and started:
		metrics.text+="\nRoubos %d    Recuperadas %d    Bloqueios %d    Interrupções %d    Acertos em área %d"%[r.stolen,r.recovered,r.blocked,r.interrupted,r.swept]
	if not active and not previous.is_empty():
		metrics.text+="\nÚltima • %s   %.1f s   %d roubos   %d interrupções   +%d de bônus"%[previous.contrato,previous.tempo,previous.roubos,previous.interrupcoes,r.bonus_coins()]

	equipment.sync(r)
	if equipment.top:
		var center=r.pos+r.pos.direction_to(r.cart)*minf(2,r.pos.distance_to(r.cart))
		center+=Vector3(0,0,-2).rotated(Vector3.UP,yaw)
		cam.position=center+Vector3(0,16,3).rotated(Vector3.UP,yaw)
		cam.look_at(center)
	var kit=equipment.selected >> 1
	var skills=r.MOVES[kit]
	var resource="Ímpeto %d/3"%r.power
	if kit==1: resource="Mana %d/100"%r.mana
	elif kit==2: resource="Foco %d/3"%r.power
	hud.text=hud.text.replace("Ímpeto %d/3"%r.power,resource)
	prompt.text=prompt.text.replace("Talho",skills[0]).replace("Golpe de Peso",skills[1])
	metrics.text=metrics.text.replace("Arco de Ferro",skills[2]).replace("Talho automático","Auto")
	var title_line="%s  •  %s  •  %.1f m    O  câmera"%[r.ROLES[kit],equipment.catalog[equipment.selected].name,r.REACH[equipment.selected]]
	if not active or not started or r.between: title_line+="    5 Guerreiro   6 Mago   7 Arqueiro   8 trocar arma"
	metrics.text=title_line+"\n"+metrics.text
	if r.aim>=0: hud.text+="    %s  %.1f s"%[r.MOVES[r.role()][int(r.heavy)],r.cast]

	post.visible=not practice and r.wave==1
	if not started or not active:
		if not frozen: prompt.text+="    M  treino ou caravana" if not purchases and (not active or not r.upgrade) else ""
	if practice:
		hud.text=hud.text.replace("CARAVANA","TREINO").replace("Trecho %d/2"%r.wave,"Onda %d/3"%r.wave).replace("Posto 32.0 m","Defenda a carga").replace("Aproxime-se da carroça","")
		metrics.text=title_line+"\n4  "+skills[2]+"    T  Auto "+("ON" if r.auto_hit else "OFF")+"    •    Defenda a carroça por três ondas em 90 s"
		if not frozen:
			prompt.text=prompt.text.replace("Proteja as caixas até o posto verde.","A carroça fica parada.")
			if r.between: prompt.text="Onda vencida    •    5 / 6 / 7  escolher kit    8  trocar arma    F  próxima onda (+45 de vida)"
			elif not active: prompt.text=r.result+"    •    Enter  repetir    M  caravana    R  preparar"
