extends "res://cp_lab/run.gd"
# Pares do Artefatário. As regras de cada arma são hipóteses locais.
const ROLES=["Guerreiro","Mago","Arqueiro","Ladino"]
const MOVES=[["Talho","Golpe de Peso","Arco de Ferro"],["Pulso","Erupção","Nova"],["Disparo","Perfuração","Rajada"],["Duas Pontas","Ferro Duplo","Corte de Passagem"]]
const REACH=[2.9,2.9,8.0,10.0,10.0,13.0,2.35]
var gear=0
var mana=100.0
var shots=[]
var zones=[]
var beam=0.0
var endpoint=Vector3.ZERO
var mark=Vector3.ZERO
var fired=0
var landed=0
func role():
	return gear >> 1
func reach():
	return REACH[gear]
func attack(big):
	if role()==0:
		var ready=aim<0
		super.attack(big)
		if gear==1 and ready and aim>=0:
			cast+=0.18
			gcd=1.75
		return
	if guard or gcd>0 or aim>=0 or dash_time>0 or stop or life[target]<=0: return
	if pos.distance_to(mob[target])>reach():
		log_event("Fora de alcance")
		return
	if role()==1:
		var cost=30 if big else 12
		if mana<cost:
			log_event("Mana insuficiente")
			return
		mana-=cost
		mark=mob[target]
		cast=(0.82 if big else 0.28)+(0.18 if gear==3 else 0.0)
		gcd=1.65 if big else (1.25 if gear==3 else 1.0)
	else:
		cast=(0.68 if big else 0.14)+(0.18 if gear==5 else 0.0)
		gcd=1.65 if big else (1.15 if gear==5 else 0.9)
	aim=target
	heavy=big
	planted=true
	log_event(MOVES[role()][int(big)]+" → "+NAMES[aim])
func damage(i,amount):
	if life[i]<=0: return
	life[i]=maxi(0,life[i]-amount)
	log_event(NAMES[i]+" −"+str(amount))
	if life[target]==0 and life[1-target]>0: target=1-target
func hit():
	if role()==0:
		var victim=aim
		var before=life[victim]
		super.hit()
		if gear==1 and life[victim]<before and life[victim]>0: damage(victim,6 if not heavy else 10)
		return
	var victim=aim
	aim=-1
	if role()==1 and heavy:
		explode(mark,2.9,39 if gear==3 else 32)
		return
	if life[victim]<=0 or pos.distance_to(mob[victim])>reach():
		log_event("Alvo perdido")
		return
	if role()==1:
		beam=0.16
		endpoint=mob[victim]
		damage(victim,19 if gear==3 else 15)
	else:
		var amount=15 if gear==5 else 11
		if heavy:
			amount+=10+power*6
			power=0
		if gear==5 and not planted: amount-=4
		shoot(victim,amount,heavy,not heavy)
func explode(at,radius,amount):
	zones.append([at,radius,0.26])
	for i in 2:
		if life[i]>0 and at.distance_to(mob[i])<=radius:
			damage(i,amount)
func special():
	if gcd>0 or aim>=0 or guard or dash_time>0 or stop or life.max()==0: return
	if role()==1:
		if mana<24:
			log_event("Nova exige 24 de mana")
			return
		mana-=24
		gcd=1.5
		explode(pos,4.0,24)
		if life[0]>0 and pos.distance_to(mob[0])<=4:
			clock[0]=-1.0
			rest=1.3
	elif role()==2:
		if power<1:
			log_event("Rajada exige 1 de Foco")
			return
		var count=0
		for i in 2:
			if life[i]>0 and pos.distance_to(mob[i])<=reach():
				shoot(i,18,false,false)
				count+=1
		if count>0:
			power-=1
			gcd=1.5
		else: log_event("Fora de alcance")
func shoot(i,amount,pierce,gain):
	var dir=pos.direction_to(mob[i])
	if dir==Vector3.ZERO: dir=facing
	shots.append({"p":pos,"dir":dir,"left":reach(),"damage":amount,"pierce":pierce,"gain":gain,"mask":0})
	fired+=1
func fly(dt):
	for a in shots.duplicate():
		var step=minf(18*dt,a.left)
		var contacts=[]
		for i in 2:
			if life[i]<=0 or (a.mask & (1<<i))!=0: continue
			var offset=mob[i]-a.p
			var along=offset.dot(a.dir)
			var sq=0.75*0.75-offset.length_squared()+along*along
			if sq<0: continue
			var span=sqrt(sq)
			if along+span>=0 and along-span<=step: contacts.append([maxf(0,along-span),i])
		contacts.sort_custom(func(a1,b1): return a1[0]<b1[0])
		for item in contacts:
			var i=item[1]
			a.mask|=1<<i
			damage(i,a.damage)
			landed+=1
			if a.gain: power=mini(3,power+1)
			if not a.pierce:
				a.left=0
				break
		a.p+=a.dir*step
		a.left-=step
		if a.left<=0:
			if a.mask==0: log_event("Flecha perdida")
			shots.erase(a)
func tick(dt,move,shield_up):
	if result!="" or between: return
	beam=maxf(0,beam-dt)
	for zone in zones.duplicate():
		zone[2]-=dt
		if zone[2]<=0: zones.erase(zone)
	if not stop:
		mana=minf(100,mana+7*dt)
		fly(dt)
	super.tick(dt,move,shield_up)
	if stop or between:
		shots.clear()
		aim=-1
		cast=0

func next_wave():
	if not arena or not between: return
	between=false
	wave+=1
	pos=Vector3(2,0,1)
	mob=[Vector3(-5,0,3),Vector3(5,0,-5)] if wave==2 else [Vector3(0,0,-5),Vector3(0.6,0,-8)]
	life=[75,48] if wave==2 else [100,65]
	clock=[-1.0,-1.0]
	target=0
	rest=0
	hp=mini(100,hp+45)
	mana=100
	power=0
	gcd=0
	dash_cd=0
	dash_time=0
	break_cd=0
	guard=false
	log_event("Onda %d"%wave)
