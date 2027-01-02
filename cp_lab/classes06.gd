extends "res://cp_lab/caravana_03.gd"
const Combat=preload("res://cp_lab/combat06.gd")
var bar=[]
var second
var field
var bubble
var help
var guide=false
var equipped=0
func _ready():
	super._ready()
	second=equipment.weapons[6].duplicate()
	hero.add_child(second)
	second.position.x=-0.44
	field=equipment.piece(equipment,equipment.rings[0].mesh.duplicate(),"ffb645")
	bubble=part(hero,Vector3(0,1,0),Vector3(1.7,1.95,1.7),"7be0ff",1)
	bubble.material_override.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble.material_override.albedo_color.a=0.3
	prompt.position=Vector2(20,536)
	metrics.position=Vector2(25,154)
	metrics.add_theme_font_size_override("font_size",16)
	prompt.add_theme_font_size_override("font_size",17)
	for j in 7:
		var panel=ColorRect.new()
		hud.get_parent().add_child(panel)
		panel.position=Vector2(14+j*179,626)
		panel.size=Vector2(174,80)
		var label=Label.new()
		panel.add_child(label)
		label.position=Vector2(6,5)
		label.add_theme_font_size_override("font_size",14)
		bar.append(label)
	help=ColorRect.new()
	hud.get_parent().add_child(help)
	help.color=Color("112132f8")
	help.position=Vector2(65,35)
	help.size=Vector2(1150,570)
	var note=Label.new()
	help.add_child(note)
	note.position=Vector2(20,14)
	note.size=Vector2(1110,540)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size",16)
	practice=true
	reset_run(0)
	draw_state()
func reset_run(bonus):
	super.reset_run(bonus)
	r=Combat.new(1 if trip%2 else -1,0 if practice else bonus)
	r.gear=equipment.selected
	equipped=r.gear
	r.contract=choice
	r.arena=practice
	guide=false
func group_id():
	return "06_"+super.group_id()
func _input(e):
	var code=0
	if e is InputEventKey and not e.echo: code=e.physical_keycode if e.physical_keycode else e.keycode
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT: code=KEY_1
	if code==KEY_H and e.pressed:
		guide=not guide
		keys.clear()
		return
	if guide: return
	if code>=KEY_F1 and code<=KEY_F4 or code==KEY_8:
		if e.pressed and (not started or not active or r.between):
			if code==KEY_8:
				if equipped!=6: equipped=equipped^1
			else: equipped=(code-KEY_F1)*2
			equipment.selected=equipped
			if active:
				r.gear=equipped
				r.clear_encounter()
				r.auto_hit=false
		return
	if code==KEY_X and e.pressed:
		if active and not frozen: r.cancel()
		return
	if code==KEY_SHIFT: return
	if code>=KEY_1 and code<=KEY_7:
		if r.supplies and code in [KEY_1,KEY_2]:
			super._input(e)
			return
		if code==KEY_1: keys[KEY_1]=e.pressed and not frozen and not r.between
		if active and e.pressed and not frozen and not r.between and not r.stop:
			started=true
			r.use(code-KEY_1,movement())
		return
	super._input(e)
func _physics_process(dt):
	if guide:
		draw_state()
		return
	r.steering=movement()
	super._physics_process(dt)
func draw_state():
	super.draw_state()
	if not help or not r is Combat: return
	var kit=equipped>>1
	var profile=r.data[kit]
	second.visible=kit==3
	if kit==3:
		second.rotation.x=-1.1+r.hands[1]*5
		equipment.weapons[6].rotation.x=-1.1+r.hands[0]*5
	bubble.visible=r.ward>0 or r.parry>0
	field.visible=false
	if r.aim>=0 and r.skill(r.slot).id=="ARC-007":
		field.visible=true
		field.position=r.mark+Vector3.UP*0.08
	for entry in r.pending:
		if entry.kind=="rain":
			field.visible=true
			field.position=entry.at+Vector3.UP*0.08
	field.scale=Vector3.ONE*3.1
	for i in r.shots.size():
		if i>=equipment.arrows.size(): break
		var obj=equipment.arrows[i]
		obj.material_override.albedo_color=Color("6ddcff" if kit==1 else "ffdc7b")
		obj.scale=Vector3(3,3,0.36) if kit==1 else Vector3.ONE
	for i in 2:
		if r.slow[i]>0: labels[i].text+=" • Lento"
		if r.resonance[i]>0: labels[i].text+=" • Ressonância"
		if r.opening[i]>0: labels[i].text+=" • Brecha"
	if r.spell>0: labels[0].text+="\nMAGIA %.1f"%r.spell
	var pool=["Ímpeto %d/3"%r.power,"Mana %d   Fluxo %d/3"%[r.mana,r.power],"Foco %d/3"%r.power,"Energia %d   Momentum %d/3"%[r.energy,r.power]]
	hud.text="%s    •    %s %d/%d    Vida %d     Carga %d/3     %.1f s     Saldo %d"%[r.ROLES[kit],"Onda" if practice else "Trecho",r.wave,3 if practice else 2,r.hp,r.cargo,r.time,bank]
	hud.text+="\n%s     Recarga %.1f     %s     %s"%[pool[kit],r.gcd,equipment.catalog[equipped].name,"Guarda" if r.guard else ""]
	if r.life.max()>0: hud.text+="\n%s    %.1f m     Alcance %.1f m"%[r.NAMES[r.target],r.pos.distance_to(r.mob[r.target]),r.reach()]
	if r.aim>=0: hud.text+="    %s %.1f s"%[r.skill(r.slot).name,r.cast]
	if r.time<r.until: hud.text+="\n"+r.notice
	metrics.text="Tab alvo   •   T automático "+("ON" if r.auto_hit else "OFF")+"   •   X cancelar   •   H habilidades   •   R reiniciar   •   P pausa"
	if not practice: metrics.text+="\nC  "+TITLES[choice]+"    "+RULES[choice]+"    •    V fantasma    •    Posto %.1f m"%maxf(0,32+r.cart.z)
	prompt.text="WASD mover     Q/E câmera     O visão     Espaço guarda     F interagir"
	if not started or not active or r.between: prompt.text+="\nF1 Guerreiro     F2 Mago     F3 Arqueiro     F4 Ladino     8 arma     M modo antes da partida"
	if not active:
		prompt.text+="\n"+r.result+"    Enter repetir"+("" if practice else "    B blindagem / G guarda (2 moedas)   •   bônus escolhido %d"%purchases)
	elif frozen: prompt.text="Pausa • P ou Esc para voltar"
	elif not started: prompt.text+="\nWASD para iniciar • "+("Proteja a carga em três ondas" if practice else "Escolte a carroça")
	elif r.between: prompt.text+="\nF próxima onda"
	elif r.supplies: prompt.text="1 recuperar vida     2 repor caixa"
	elif r.stop: prompt.text+="\nF junto à carroça para escolher suprimentos"
	elif r.rescue_left>0: prompt.text+="\nF recuperar caixa amarela    %.1f m    %.1f s"%[r.pos.distance_to(r.dropped),r.rescue_left]
	elif not practice and r.pos.distance_to(r.cart)>=5: prompt.text+="\nVolte à carroça"
	var notes=r.ROLES[kit]+"    •    H para voltar     |     Custo em "+["Ímpeto","Mana","Foco","Energia"][kit]+"\n"
	for j in 7:
		var s=profile[j]
		var label=bar[j]
		var delay=maxf(r.cd[j],0.0 if s.id in ["ROG-006","MAG-007","MAG-013","WAR-013","ROG-008","ARC-010"] else r.gcd)
		var locked=r.resource()<s.cost or (s.id=="ROG-004" and not r.power)
		var state="%.1f s"%delay if delay>0 else ("Sem recurso" if locked else "Pronta")
		if delay<=0 and not locked and s.id=="MAG-013" and (r.target!=0 or r.spell<=0): state="Aguarde magia"
		label.text="%d   %s\n%s\n%s   •   custo %d"%[j+1,s.id,s.name,state,s.cost]
		label.get_parent().color=Color("523a3b" if locked else ("35404d" if delay>0 else "174844"))
		notes+="\n%d   %s   %s   •   custo %d   •   recarga %.1f s\n%s\n"%[j+1,s.id,s.name,s.cost,s.cd,s.description]
	help.visible=guide
	if guide: help.get_child(0).text=notes
