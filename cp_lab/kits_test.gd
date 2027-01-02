extends SceneTree
const Run=preload("res://cp_lab/caravana_03.gd").Expedition
var errors=0
func check(ok,msg):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",msg)
func _init(): call_deferred("test")
func tap(code):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	e=e.duplicate()
	e.pressed=false
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func test():
	var lab=load("res://cp_lab/lab.tscn").instantiate()
	root.add_child(lab)
	lab.set_physics_process(false)
	for key in [KEY_5,KEY_6,KEY_7]:
		tap(key)
		for variant in 2:
			if variant: tap(KEY_8)
			lab.draw_state()
			var expected=2*(key-KEY_5)+variant
			var model=lab.equipment.weapons[expected]
			check(lab.r.gear==expected and model.visible and model.get_child_count()>0 and model.get_child(0).mesh.get_surface_count()>0,"malha "+str(expected))
	tap(KEY_O)
	check(not lab.equipment.top,"câmera")
	tap(KEY_1)
	tap(KEY_5)
	check(lab.r.gear==5 and lab.r.aim==0,"equipamento travado")
	tap(KEY_R)
	check(lab.r.gear==5,"preserva seleção")
	tap(KEY_M)
	tap(KEY_6)
	tap(KEY_T)
	lab.r.life=[0,0]
	lab._physics_process(0.02)
	check(lab.r.between and lab.r.arena and lab.r.cart==Vector3.ZERO,"treino estacionário")
	tap(KEY_7)
	tap(KEY_F)
	check(lab.r.gear==4 and lab.r.wave==2 and not lab.r.between,"troca na pausa entre ondas")
	lab.r.life=[0,0]
	lab._physics_process(0.02)
	tap(KEY_F)
	lab.r.life=[0,0]
	lab._physics_process(0.02)
	check(lab.r.result=="Treino concluído" and lab.bank==0,"treino sem renda")
	tap(KEY_M)
	check(not lab.r.arena and not lab.started,"voltar à escolta")
	var r=Run.new()
	r.gear=4
	r.pos=Vector3.ZERO
	r.mob=[Vector3(0,0,-7),Vector3(0,0,-3)]
	r.attack(false)
	r.hit()
	check(r.life==[96,70],"sem dano antes do voo")
	r.fly(0.5)
	check(r.life==[96,59] and r.power==1,"interceptação")
	r.gcd=0
	r.attack(true)
	r.hit()
	r.fly(0.5)
	check(r.life==[69,32] and r.power==0,"perfuração")
	r.shoot(0,10,false,false)
	r.mob[0].x=3
	r.mob[1].x=3
	r.fly(1.0)
	check(r.life==[69,32],"flecha não persegue")
	r=Run.new()
	r.gear=3
	r.pos=Vector3.ZERO
	r.mob=[Vector3.FORWARD*5,Vector3.FORWARD*4]
	r.attack(true)
	r.mob[0].x=4
	r.hit()
	check(r.life==[96,31] and r.mana==70,"marca fixa")
	r.gcd=0
	r.mana=0
	r.attack(false)
	check(r.aim==-1,"sem mana")
	r.mana=50
	r.mob[0]=Vector3.FORWARD
	r.sweep()
	check(r.rest>0 and r.life[0]==72,"nova")
	for gear in 6:
		for side in [-1,1]:
			r=Run.new(side,0)
			r.gear=gear
			r.swap()
			for step in 5500:
				if r.stop and r.pos.distance_to(r.cart)<3.5:
					r.interact()
					r.depart(true)
					r.swap()
				var move=r.pos.direction_to(r.cart+Vector3(2*side,0,1))
				if r.life[r.target]>0:
					var d=r.pos.distance_to(r.mob[r.target])
					if d>r.reach()-0.5: move=r.pos.direction_to(r.mob[r.target])
					elif gear<2 or r.aim>=0: move=Vector3.ZERO
					if d<=r.reach(): r.attack(r.power>=2 or (r.role()==1 and r.mana>=30 and r.clock[r.target]>0))
				r.tick(1.0/60,move,false)
				if r.result!="": break
			check(r.result=="Entrega","arma %d lado %d • %s %d caixas %d HP %.1f s"%[gear,side,r.result,r.cargo,r.hp,r.time])
	for gear in [0,2,4]:
		r=Run.new()
		r.arena=true
		r.gear=gear
		r.swap()
		for frame in 5500:
			if r.between:
				r.next_wave()
				r.swap()
			var m=Vector3.ZERO
			if r.rescue_left>0:
				if r.pos.distance_to(r.dropped)<=r.RESCUE_RADIUS: r.interact()
				else: m=r.pos.direction_to(r.dropped)
			elif r.life[r.target]>0:
				if r.pos.distance_to(r.mob[r.target])>r.reach()-0.3: m=r.pos.direction_to(r.mob[r.target])
				else: r.attack(r.power>=2 or (gear==2 and r.mana>=30 and r.clock[r.target]>0))
			r.tick(1.0/60,m,gear==0 and r.target==0 and r.clock[0]>0 and r.clock[0]<0.25 and r.gcd>0.3)
			if r.result!="": break
		check(r.result=="Treino concluído","treino %d • %s onda %d %.1f s"%[gear,r.result,r.wave,r.time])
	quit(errors)
