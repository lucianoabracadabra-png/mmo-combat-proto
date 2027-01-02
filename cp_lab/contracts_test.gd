extends SceneTree
var errors=0
func check(ok,msg):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",msg)
func _init(): call_deferred("test")
func test():
	var scene=load("res://cp_lab/lab.tscn").instantiate()
	root.add_child(scene)
	scene.set_physics_process(false)
	var r=scene.r
	r.pos=Vector3.ZERO
	r.mob=[Vector3.FORWARD,Vector3.BACK]
	r.power=2
	r.sweep()
	check(r.life==[74,70] and r.power==1,"arco exclui costas")
	r.gcd=0
	r.mob[1]=Vector3(1,0,-1)
	r.sweep()
	check(r.life==[52,48] and r.power==0,"arco duplo")
	r.gcd=0
	r.auto_hit=true
	r.tick(0.01,Vector3.ZERO,false)
	check(r.aim==0,"talho automático")
	r.contract=1
	r.result="Entrega"
	check(r.reward()==6,"carga selada")
	r.impact(1)
	r.cargo=3
	check(r.reward()==3,"reposição não restaura lacre")
	r.contract=2
	r.time=33
	check(r.reward()==5,"prazo inclusivo")
	r.time=33.01
	check(r.reward()==3,"fora do prazo")
	r.result="Carga perdida"
	check(r.reward()==0,"falha sem prêmio")
	r.result="Entrega"
	scene.trail=[[2,1]]
	scene.record_run()
	r.time=34
	scene.record_run()
	check(scene.best[scene.group_id()].secs==33.01,"desempate por tempo")
	r.time=0
	scene.show_trace=true
	scene.draw_state()
	check(scene.ghost.visible and scene.ghost.position.x==2,"posição do fantasma")
	r.upgrade=1
	scene.draw_state()
	check(not scene.ghost.visible,"separar equipamento")
	r.upgrade=0
	r.side_sign=-1
	scene.draw_state()
	check(not scene.ghost.visible,"separar lados")
	quit(errors)
