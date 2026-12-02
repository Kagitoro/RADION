class_name FPSounds
extends RefCounted
## Recorded mouth and impact sounds. Other hand effects are synthesized once and cached.

const RATE := 32000
const LENGTHS := {
	"pop": .55, "can_open": .9, "can_crush": .45,
	"lighter_strike": .28, "flame_on": .6, "inhale": 1.1, "exhale": 1.4,
	"flick": .2, "heartbeat": .7,
}
static var cache := {}

## CC0 recordings, see assets/sfx/Credits.txt.
const RECORDED := {
	"gulp": preload("res://assets/sfx/gulp_a.wav"),
	"gulp_b": preload("res://assets/sfx/gulp_b.wav"),
	"gulp_c": preload("res://assets/sfx/gulp_c.wav"),
	"burp": preload("res://assets/sfx/burp.wav"),
	"ahh": preload("res://assets/sfx/drink_exhale.wav"),
	"heave": preload("res://assets/sfx/dry_heave.wav"),
	"splash": preload("res://assets/sfx/floor_splash.wav"),
}

static func get_sound(sound_name: String) -> AudioStreamWAV:
	if RECORDED.has(sound_name):
		return RECORDED[sound_name]
	if not cache.has(sound_name):
		cache[sound_name] = render(LENGTHS[sound_name],Callable(FPSounds,"gen_"+sound_name),sound_name.hash())
	return cache[sound_name]

static func render(seconds: float, generator: Callable, seed_value: int) -> AudioStreamWAV:
	var count := int(seconds*RATE)
	var data := PackedByteArray()
	data.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state := {"low":0.0,"rng":rng}
	for index in range(count):
		var value: float = generator.call(float(index)/RATE,state)
		data.encode_s16(index*2,roundi(clampf(value,-1,1)*32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	return wav

static func white(s: Dictionary) -> float:
	return (s.rng as RandomNumberGenerator).randf_range(-1.0,1.0)

static func noise(s: Dictionary, smoothing: float) -> float:
	s.low = lerpf(s.low,white(s),smoothing)
	return s.low

static func gauss(t: float, at: float, width: float) -> float:
	return exp(-pow((t-at)/width,2))

## Crown cap popping off with a short fizz.
static func gen_pop(t: float, s: Dictionary) -> float:
	var click := sin(TAU*1850*t)*exp(-t*160)*.5
	var body := sin(TAU*(420-300*t)*t)*exp(-t*45)*.35
	var fizz := white(s)*.16*smoothstep(0.0,.02,t)*exp(-t*5.0)
	return click+body+fizz

## Pull-tab crack plus a carbonated hiss.
static func gen_can_open(t: float, s: Dictionary) -> float:
	var crack := white(s)*exp(-t*90)*.8+sin(TAU*2600*t)*exp(-t*120)*.3
	var raw := white(s)
	var hiss := (raw-noise(s,.3))*.3*smoothstep(.01,.04,t)*exp(-t*3.8)
	return crack+hiss

## Aluminium can crumpled in the fist.
static func gen_can_crush(t: float, s: Dictionary) -> float:
	var crinkle := 0.0
	for burst in [.02,.07,.11,.19,.24]:
		crinkle += gauss(t,burst,.008)
	return white(s)*(crinkle*.6+.08*exp(-t*6))

## Flint wheel strike: scrape and a click.
static func gen_lighter_strike(t: float, s: Dictionary) -> float:
	var raw := white(s)
	var scrape := (raw-noise(s,.5))*gauss(t,.03,.025)*.55
	var click := sin(TAU*3200*t)*exp(-t*200)*.25
	return scrape+click

## Gas catching fire: soft whoosh.
static func gen_flame_on(t: float, s: Dictionary) -> float:
	return noise(s,.08)*smoothstep(0.0,.03,t)*exp(-t*5.0)*.9

## Long inhale with the tobacco crackle.
static func gen_inhale(t: float, s: Dictionary) -> float:
	var env := smoothstep(0.0,.2,t)*(1.0-smoothstep(.8,1.1,t))
	var air := noise(s,.25)*.22*env
	var spark := (s.rng as RandomNumberGenerator).randf()
	var crackle := (white(s)*.6 if spark>.9965 else 0.0)*env
	return air+crackle

## Slow exhale of smoke.
static func gen_exhale(t: float, s: Dictionary) -> float:
	return noise(s,.18)*smoothstep(0.0,.12,t)*exp(-t*1.8)*.5

## Cigarette flicked away.
static func gen_flick(t: float, s: Dictionary) -> float:
	return white(s)*exp(-t*60)*.4+sin(TAU*900*t)*exp(-t*80)*.15

## Energy rush heartbeat thump.
static func gen_heartbeat(t: float, _s: Dictionary) -> float:
	var beat := 0.0
	for at in [.0,.22]:
		var local: float = t-at
		if local>=0:
			beat += sin(TAU*55*local)*exp(-local*22)
	return beat*.8
