extends SceneTree
const C=preload("res://cp_lab/combat06.gd")
var errors=0
func check(ok,label):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",label)
func _init(): call_deferred("test")
func tap(k):
	for pressed in [true,false]:
		var e=InputEventKey.new()
		e.keycode=k
		e.pressed=pressed
		Input.parse_input_event(e)
		Input.flush_buffered_events()
func sim(kit):
	var r=C.new()
	r.gear=kit*2
	r.pos=Vector3(3,0,1)
	r.mob=[Vector3(3,0,-0.6),Vector3(-4,0,-6)]
	r.facing=Vector3.FORWARD
	r.power=3
	r.rest=5
	return r
func advance(r,n):
	for j in n: r.tick(1.0/60,Vector3.ZERO,false)
func test():
	var scene=load("res://cp_lab/classes06.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	for kit in 4:
		tap(KEY_F1+kit)
		scene.draw_state()
		check(scene.r.role()==kit and scene.second.visible==(kit==3),"seleção "+str(kit))
		for slot in 7:
			var r=sim(kit)
			var id=r.skill(slot).id
			if id=="MAG-013": r.spell=1.5
			if id=="MAG-008": r.pos.x=1.5
			if id=="WAR-005": r.mob[0].z=-4
			if id in ["WAR-013","ROG-008","ARC-010"]: r.clock[0]=1.1
			if id=="WAR-016": r.hp=35
			if id=="MAG-004": r.power=0
			var start=r.pos
			var ok=r.use(slot,Vector3.RIGHT)
			advance(r,80)
			match id:
				"WAR-006","ARC-008","ROG-005","MAG-008": ok=ok and r.pos.distance_to(start)>1
				"WAR-016": ok=ok and r.hp>35
				"MAG-007":
					r.hurt(24)
					ok=ok and r.hp==94 and r.ward==0
				"MAG-004": ok=ok and r.power==2
				"MAG-013","ARC-010","ROG-008","WAR-013": ok=ok and r.interrupted==1
				"ROG-006":
					r=sim(3)
					r.use(3,Vector3.ZERO)
					r.impact(0)
					ok=ok and r.opening[0]>0 and r.hp==100 and r.life[0]<96
				"MAG-003","ARC-004": ok=ok and r.slow[0]>0 and r.pace(0)>0
				"ARC-005": ok=ok and r.fired==3
				_: ok=ok and r.life[0]<96
			check(ok,id)
	var a=sim(2)
	a.power=0
	a.mob[0].z=-7
	a.use(0,Vector3.ZERO)
	advance(a,12)
	check(a.fired==1 and a.power==1 and a.life[0]==96,"Foco na soltura")
	a.mob[0].x=5
	advance(a,40)
	check(a.life[0]==96 and a.power==1,"erro preserva Foco")
	a=sim(2)
	a.use(3,Vector3.ZERO)
	advance(a,8)
	a.cancel()
	advance(a,45)
	check(a.fired==1 and a.life[0]<96,"cancelar salva projétil liberado")
	a=sim(1)
	a.mob[0].z=-6
	a.use(0,Vector3.ZERO)
	advance(a,16)
	check(a.resonance[0]==0,"sem ressonância antes do impacto")
	advance(a,30)
	check(a.resonance[0]>0,"ressonância no impacto")
	a=sim(1)
	a.clock[0]=1.0
	check(not a.use(5,Vector3.ZERO),"Lacre ignora golpe físico")
	a=sim(3)
	a.power=0
	a.use(0,Vector3.ZERO)
	advance(a,9)
	check(a.life[0]==87 and a.power==1,"primeira mão")
	advance(a,15)
	check(a.life[0]==78 and a.power==1,"segunda mão sem duplicar Momentum")
	tap(KEY_H)
	scene.draw_state()
	check(scene.help.visible,"guia")
	tap(KEY_H)
	tap(KEY_M)
	check(not scene.practice,"modo escolta")
	tap(KEY_F2)
	tap(KEY_4)
	scene._physics_process(0.016)
	check(scene.bubble.visible,"manto pela barra")
	for kit in 4:
		for arena in [false,true]:
			var r=C.new()
			r.gear=kit*2
			r.arena=arena
			r.swap()
			for frame in 5500:
				if r.between:
					r.next_wave()
					r.swap()
				if r.stop and r.pos.distance_to(r.cart)<3.5:
					r.interact()
					r.depart(true)
					r.swap()
				var m=r.pos.direction_to(r.cart+Vector3(2,0,1))
				if r.rescue_left>0:
					if r.pos.distance_to(r.dropped)<=1.7: r.interact()
					else: m=r.pos.direction_to(r.dropped)
				elif r.life[r.target]>0:
					if r.pos.distance_to(r.mob[r.target])>r.reach()-0.25:
						m=r.pos.direction_to(r.mob[r.target])
					else:
						m=Vector3.ZERO
						if kit==0 and r.hp<65: r.use(6,m)
						if kit==1 and r.spell>0: r.use(5,m)
						if kit==3 and r.power>=2: r.use(6,m)
						if kit==3 and r.clock[0]>0 and r.clock[0]<0.5: r.use(3,m)
						if kit!=3 and r.power>=2: r.use(1,m)
						r.use(0,m)
				r.tick(1.0/60,m,kit==0 and r.target==0 and r.clock[0]>0 and r.clock[0]<0.25)
				if r.result!="": break
			check(r.result in ["Entrega","Treino concluído"],"%s %s %s %d HP %d caixas %.1f s"%[kit,arena,r.result,r.hp,r.cargo,r.time])
	quit(errors)
