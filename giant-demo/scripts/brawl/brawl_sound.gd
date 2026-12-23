extends Node
# Effects are synthesised in layers for now (body, crack, tail). Swap a file into
# `load_or_make` and the rest of the game picks it up.

const RATE := 22050
const DIR := "res://assets/brawl/sound/"
var bank := {}
var voices := []
var next := 0
var last := {}

func _ready() -> void:
	for i in 14:
		var v:=AudioStreamPlayer3D.new()
		v.unit_size=30.
		v.max_distance=500.
		v.attenuation_filter_cutoff_hz=20500.
		add_child(v)
		voices.append(v)
	var make:={
		"hit":func(t,n,l): return n*exp(-t*70.)*.5+sin(TAU*(95.*t+3.*(1.-exp(-t*30.))))*exp(-t*22.)*.8+l*exp(-t*28.)*.7,
		"heavy":func(t,n,l): return n*exp(-t*55.)*.55+sin(TAU*(52.*t+4.*(1.-exp(-t*22.))))*exp(-t*9.)*.95+l*exp(-t*12.)*.8,
		"smack":func(t,n,l): return n*exp(-t*95.)*.95+n*step_noise(t)*exp(-t*30.)*.28+sin(TAU*(120.*t+5.*(1.-exp(-t*40.))))*exp(-t*20.)*.9+l*exp(-t*24.)*.6,
		"crunch":func(t,n,l): return n*exp(-t*80.)*1.+n*exp(-absf(t-.035)*120.)*.45+sin(TAU*(58.*t+6.*(1.-exp(-t*26.))))*exp(-t*8.)*1.1+l*exp(-t*13.)*.9,
		"boot":func(t,n,l): return n*exp(-t*50.)*.5+sin(TAU*(70.*t+7.*(1.-exp(-t*24.))))*exp(-t*11.)*1.15+l*exp(-t*17.)*1.,
		"land":func(t,n,l): return n*exp(-t*40.)*.25+sin(TAU*(34.*t+3.*(1.-exp(-t*14.))))*exp(-t*4.6)*1.+l*exp(-t*5.)*.9,
		"crumble":func(t,n,l): return (l*1.3+n*.25*step_noise(t))*exp(-t*2.4)+sin(TAU*41.*t)*exp(-t*6.)*.6,
		"crack":func(t,n,l): return n*exp(-t*34.)*.6+l*exp(-t*16.)*.8,
		"swing":func(t,n,l): return (n*.35+l*.5)*pow(sin(PI*minf(t/.2,1.)),2.)*.7,
		"whoosh":func(t,n,l): return (n*.3+l*.8)*pow(sin(PI*minf(t/.36,1.)),2.)*.9,
		"step":func(t,n,l): return n*exp(-t*90.)*.16+sin(TAU*(58.*t+1.2*(1.-exp(-t*30.))))*exp(-t*20.)*.8+l*exp(-t*20.)*.45,
		"grip":func(t,n,l): return (n*.4+l)*exp(-t*38.)*.8,
		"bite":func(t,n,l): return n*(exp(-t*60.)+exp(-absf(t-.12)*70.)*.8)*.55+sin(TAU*(180.*t-190.*t*t))*exp(-t*13.)*.4,
		"saved":func(t,_n,_l): return (sin(TAU*392.*t)+sin(TAU*587.*t)*.8*float(t>.07))*exp(-t*7.)*.3,
		"block":func(t,n,l): return (sin(TAU*210.*t)+.6*sin(TAU*347.*t))*exp(-t*18.)*.5+n*exp(-t*70.)*.4+l*exp(-t*20.)*.4,
		"roar":func(t,n,l): return tanh((sin(TAU*(88.*t+1.4*sin(TAU*5.*t)))+.7*sin(TAU*(133.*t+2.*sin(TAU*7.*t)))+l*1.6+n*.12)*1.6)*sin(PI*minf(t/.95,1.))*.8,
		"teeter":func(t,n,l): return (l*.9+n*.1)*(.5+.5*sin(TAU*9.*t))*exp(-t*4.)*.7,
		"growl":func(t,n,l): return tanh((sin(TAU*(140.*t+2.2*sin(TAU*13.*t)))+.6*sin(TAU*(71.*t+1.5*sin(TAU*9.*t)))+l*1.1+n*.1)*1.7)*sin(PI*minf(t/.6,1.))*.6,
		"spit":func(t,n,l): return (n*.7+l*.5)*exp(-t*16.)*(1.-exp(-t*60.))+sin(TAU*(300.*t-260.*t*t))*exp(-t*18.)*.25,
		"pop":func(t,_n,_l): return sin(TAU*(420.*t+900.*t*t))*exp(-t*22.)*.35,
		"chime":func(t,_n,_l): return (sin(TAU*523.*t)+sin(TAU*659.*t)*float(t>.09)+sin(TAU*784.*t)*float(t>.18))*exp(-t*4.)*.2,
		"boom":func(t,n,l): return n*exp(-t*9.)*.35+sin(TAU*(30.*t+4.*(1.-exp(-t*9.))))*exp(-t*2.6)+l*exp(-t*2.8)*1.2,
		"grunt":func(t,n,l): return tanh((sin(TAU*(112.*t-60.*t*t))+.5*sin(TAU*(226.*t-110.*t*t))+l*.7)*1.5)*exp(-t*11.)*(1.-exp(-t*90.))*.6,
	}
	var length:={"land":1.1,"crumble":1.6,"roar":.95,"heavy":.6,"crunch":.65,"boot":.5,"whoosh":.36,"swing":.2,"saved":.7,"growl":.6,"chime":1.1,"boom":1.9}
	for k in make: bank[k]=load_or_make(k,make[k],length.get(k,.4))

static func step_noise(t:float) -> float:
	return .4+.6*absf(sin(t*61.)*sin(t*23.+1.))

func load_or_make(name:String,f:Callable,length:float) -> AudioStream:
	for ext in [".ogg",".wav"]:
		if ResourceLoader.exists(DIR+name+ext): return load(DIR+name+ext)
	var count:=int(RATE*length)
	var bytes:=PackedByteArray()
	bytes.resize(count*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash(name)
	var low:=0.
	for i in count:
		var t:=float(i)/RATE
		var n:=rng.randf_range(-1.,1.)
		low=lerpf(low,n,.10)
		var fade:=minf(1.,(length-t)*40.)*(1.-exp(-t*900.))
		bytes.encode_s16(i*2,int(clampf(tanh(float(f.call(t,n,low*2.2))),-1.,1.)*28000.*fade))
	var w:=AudioStreamWAV.new()
	w.format=AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate=RATE
	w.data=bytes
	return w

func play(name:String,at:Vector3,size:=1.,force:=1.) -> void:
	if not bank.has(name): return
	var now:=Time.get_ticks_msec()
	if now-int(last.get(name,-999))<45: return
	last[name]=now
	var v:AudioStreamPlayer3D=voices[next]
	next=(next+1)%voices.size()
	v.stream=bank[name]
	v.position=at
	# Bigger bodies sound lower and louder.
	v.pitch_scale=clampf(pow(size,-.42),.35,1.8)*randf_range(.94,1.06)
	v.volume_db=clampf(-7.+7.*log(maxf(force,.05))/log(4.)+3.*log(maxf(size,.2)),-26.,5.)
	v.play()
