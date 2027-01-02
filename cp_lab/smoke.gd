extends SceneTree
var errors=0
var lab
func _init(): call_deferred("test")
func send(k,on=true,physical=true):
	var e=InputEventKey.new()
	e.keycode=k
	if physical: e.physical_keycode=k
	e.pressed=on
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func tap(k):
	send(k)
	send(k,false)
func check(ok,msg):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",msg)
func test():
	lab=load("res://cp_lab/lab.tscn").instantiate()
	root.add_child(lab)
	send(KEY_W)
	tap(KEY_TAB)
	send(KEY_RIGHT)
	for i in 12: await physics_frame
	check(lab.r.pos.z<0.3 and lab.r.target==1 and lab.yaw==0 and lab.r.cart.z<0,"W e Tab sem Enter, seta sem efeito")
	send(KEY_RIGHT,false)
	send(KEY_W,false)
	send(KEY_Q)
	for i in 6: await physics_frame
	var angle=lab.yaw
	send(KEY_Q,false)
	send(KEY_E,true,false)
	for i in 6: await physics_frame
	check(angle>0 and lab.yaw<angle,"Q e E com tecla física ou lógica")
	send(KEY_E,false)
	send(KEY_SPACE)
	await physics_frame
	await physics_frame
	check(lab.r.guard,"guarda")
	send(KEY_SPACE,false)
	tap(KEY_R)
	tap(KEY_SHIFT)
	check(lab.r.dash_cd>0,"passo")
	tap(KEY_R)
	lab.r.mob[0]=lab.r.pos+Vector3.FORWARD
	lab.r.clock[0]=0.5
	tap(KEY_3)
	check(lab.r.rest>0,"interrupção")
	tap(KEY_1)
	for i in 16: await physics_frame
	check(lab.r.life[0]==80,"talho e dano")
	tap(KEY_P)
	var time=lab.r.time
	await physics_frame
	await physics_frame
	check(lab.r.time==time,"pausa")
	tap(KEY_P)
	lab.r.cargo=1
	lab.r.impact(1)
	await physics_frame
	await physics_frame
	check(lab.active and lab.dropped_box.visible,"última caixa recuperável")
	tap(KEY_F)
	check(lab.r.cargo==0,"F distante não recupera")
	lab.r.pos=lab.r.dropped
	tap(KEY_F)
	tap(KEY_F)
	check(lab.r.cargo==1 and lab.r.recovered==1 and lab.r.stolen==1,"F recupera uma vez e mantém roubo")
	lab.r.impact(1)
	lab.r.rescue_left=0.005
	await physics_frame
	await physics_frame
	check(lab.r.result=="Carga perdida","prazo da última caixa")
	tap(KEY_R)
	tap(KEY_TAB)
	lab.r.cart.z=-14
	lab.r.pos=Vector3(2,0,-14)
	lab.r.life=[0,0]
	lab.r.cargo=2
	await physics_frame
	await physics_frame
	tap(KEY_F)
	check(lab.r.supplies,"posto")
	tap(KEY_2)
	check(lab.r.wave==2 and lab.r.cargo==3,"reposição e segunda onda")
	lab.r.cart.z=-32
	await physics_frame
	await physics_frame
	check(not lab.active and lab.bank==3,"entrega simulada")
	tap(KEY_B)
	tap(KEY_ENTER)
	check(lab.bank==1 and lab.r.upgrade==1 and lab.r.mob[0].x<0,"compra e inversão")
	quit(errors)
