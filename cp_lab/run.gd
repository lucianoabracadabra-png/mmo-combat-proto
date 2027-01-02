extends RefCounted
const NAMES=["Bruto","Saqueador"]
const END=32.0
var pos=Vector3(2,0,1)
var cart=Vector3.ZERO
var mob=[Vector3(-4,0,-7),Vector3(4,0,-8)]
var life=[96,70]
var clock=[-1.0,-1.0]
var hp=100
var cargo=3
var time=0.0
var target=0
var aim=-1
var cast=0.0
var heavy=false
var planted=true
var gcd=0.0
var guard=false
var facing=Vector3.FORWARD
var power=0
var upgrade=0
var result=""
var events=[]
var notice=""
var until=0.0
var blocked=0
var rest=0.0
var dash_cd=0.0
var dash_time=0.0
var dash_dir=Vector3.ZERO
var stop=false
var wave=1
var side_sign=1
var supplies=false
var arena=false
var between=false
const RESCUE_SECONDS=6.0
const RESCUE_RADIUS=1.7
var rescue_left=0.0
var dropped=Vector3.ZERO
var recovered=0
const CAMP=Vector3(0,0,-14)
func dash(direction):
	if dash_cd>0 or aim>=0 or stop: return
	dash_dir=direction.normalized() if direction.length()>0 else facing
	dash_time=0.18
	dash_cd=3.0
	log_event("Passo Marcial")
func interact():
	if result!="": return
	if rescue_left>0:
		if pos.distance_to(dropped)>RESCUE_RADIUS:
			log_event("Aproxime-se da caixa amarela")
			return
		rescue_left=0
		recovered+=1
		cargo=mini(3,cargo+1)
		log_event("Caixa recuperada • lacre rompido")
		return
	if arena: return
	if not stop:
		log_event("O posto de apoio fica na metade da estrada")
		return
	if pos.distance_to(CAMP)>3.5:
		log_event("Chegue mais perto do posto amarelo")
		return
	if not supplies:
		supplies=true
		log_event("Escolha um suprimento")
func depart(heal):
	if not supplies: return
	if heal: hp=mini(100,hp+55)
	else: cargo=mini(3,cargo+1)
	supplies=false
	stop=false
	wave=2
	mob=[Vector3(4*side_sign,0,-21),Vector3(-4*side_sign,0,-23)]
	life=[55,44]
	target=0
	clock=[-1.0,-1.0]
	rest=0
	log_event(("Cura" if heal else "Reposição")+" • segunda emboscada")
func _init(side=1,bonus=0):
	upgrade=bonus
	side_sign=side
	for i in 2:
		mob[i].x*=side
func log_event(msg):
	events.append([snapped(time,0.01),msg])
	notice=msg
	until=time+1.4
func swap():
	if life[1-target]>0:
		target=1-target
		log_event("Alvo • "+NAMES[target])
func attack(big):
	if guard or gcd>0 or aim>=0 or dash_time>0: return
	if life[target]<=0: return
	if pos.distance_to(mob[target])>2.9:
		log_event("Fora de alcance")
		return
	heavy=big
	aim=target
	planted=true
	cast=0.85 if big else 0.2
	gcd=1.5
	log_event(("Peso" if big else "Talho")+" → "+NAMES[aim])
func hit():
	var i=aim
	aim=-1
	if pos.distance_to(mob[i])>2.9:
		log_event("Errou • distância • "+NAMES[i])
		return
	var dmg=16
	if heavy:
		dmg=(20 if planted else 9)+power*10
		power=0
	else: power=mini(3,power+1)
	life[i]=maxi(0,life[i]-dmg)
	log_event(NAMES[i]+" −"+str(dmg))
	if life[target]==0 and life[1-target]>0: target=1-target
func impact(i):
	if i==1:
		cargo-=1
		dropped=Vector3(4.5 if mob[1].x>=0 else -4.5,0,cart.z+1.0)
		rescue_left=RESCUE_SECONDS
		log_event("Roubo • recupere a caixa com F")
	else:
		var angle=rad_to_deg(facing.angle_to(pos.direction_to(mob[0])))
		var ok=guard and angle<=60
		if ok: blocked+=1
		var damage=(0 if upgrade==2 else 4) if ok else 15
		hp=maxi(0,hp-damage)
		log_event(("Bloqueio" if ok else "Impacto")+" %d° • −%d HP"%[angle,damage])
func pace(i):
	return 3.85 if i==0 else 3.0
func tick(dt,move,shield):
	if result!="": return
	if not stop: time+=dt
	if rescue_left>0:
		rescue_left=maxf(0,rescue_left-dt)
		if rescue_left==0: log_event("A caixa foi levada")
	break_cd=maxf(0,break_cd-dt)
	dash_cd=maxf(0,dash_cd-dt)
	gcd=maxf(0,gcd-dt)
	guard=shield and aim<0
	if not guard:
		var id=aim if aim>=0 else target
		if life[id]>0 and pos.distance_to(mob[id])>0.01: facing=pos.direction_to(mob[id])
		elif move.length()>0: facing=move.normalized()
	if dash_time>0:
		pos+=dash_dir*minf(dt,dash_time)*16
		dash_time=maxf(0,dash_time-dt)
	else: pos+=move.limit_length()*dt*(2.8 if guard else 5.4)
	if pos.distance_to(cart)<1.42:
		var away=cart.direction_to(pos)
		pos=cart+(Vector3.BACK if away==Vector3.ZERO else away)*1.42
	pos.x=clampf(pos.x,-6,6)
	pos.z=clampf(pos.z,-9 if arena else -35,5)
	if aim>=0:
		if move.length()>0: planted=false
		cast-=dt
		if cast<=0: hit()
	if stop: return
	if not arena and cargo>0 and pos.distance_to(cart)<5:
		cart.z-=1.65*dt
		if wave==1 and cart.z<=-14:
			cart.z=-14
			if life.max()==0 and rescue_left<=0:
				stop=true
				log_event("Posto de apoio • F")
				return
		if wave==2 and cart.z<=-END and rescue_left>0: cart.z=-END
	for i in 2:
		if life[i]<=0 or (i==1 and cargo<=0): continue
		if i==0 and rest>0:
			rest-=dt
			continue
		var goal=pos if i==0 else cart
		if clock[i]<0:
			if mob[i].distance_to(goal)>1.6:
				mob[i]=mob[i].move_toward(goal,dt*pace(i))
			else: clock[i]=1.15 if i==0 else (8.0 if upgrade==1 else 6.0)
		else:
			clock[i]-=dt
			if i==1: mob[i]=cart+Vector3(1.6*signf(mob[i].x),0,0)
			if clock[i]<=0:
				if mob[i].distance_to(goal)<=2.45: impact(i)
				else: log_event("Bruto errou • distância")
				clock[i]=-1.0
				if i==0: rest=1.1
	if hp<=0: result="Guerreiro caiu"
	elif cargo<=0 and rescue_left<=0: result="Carga perdida"
	elif -cart.z>=END and rescue_left<=0: result="Entrega"
	elif arena and life.max()==0 and rescue_left<=0:
		if wave==3: result="Treino concluído"
		else: between=true
	elif time>=90: result="Prazo encerrado"
	if result!="": log_event(result)
func reward():
	return cargo if result=="Entrega" else 0
var break_cd=0.0
func interrupt():
	if break_cd>0 or aim>=0 or guard or life[target]<=0 or dash_time>0: return
	if pos.distance_to(mob[target])>2.9:
		log_event("Interrupção • fora de alcance")
	elif clock[target]<0:
		log_event("Espere o aviso de golpe ou roubo")
	else:
		break_cd=9.0
		clock[target]=-1.0
		if target==0: rest=2.2
		else: mob[1].x=4.6*signf(mob[1].x)
		log_event("Interrompeu "+NAMES[target])
