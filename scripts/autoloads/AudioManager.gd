extends Node

# ── Category base gains (dB) ────────────────────────────────────────────────
var gain_waves: float      =  0.0
var gain_ambience: float   = -3.0
var gain_impairment: float =  0.0
var gain_surreal: float    = -4.0
var gain_stingers: float   =  0.0  # exception category — no random variation

# ── Audio library ───────────────────────────────────────────────────────────

const _WAVES_AMBIENCE:      AudioStream = preload("res://assets/audio/waves ambience.mp3")
const _WETWALKING:          AudioStream = preload("res://assets/audio/wetwalking.mp3")
const _ELEGY:               AudioStream = preload("res://assets/audio/elegy for a night swim.mp3")

const _WAVE_HIT_1:          AudioStream = preload("res://assets/audio/wave hit 1.mp3")
const _WAVE_HIT_UNDERWATER: AudioStream = preload("res://assets/audio/wave hit underwater.mp3")
const _WAVE_CRASH_BEHIND:   AudioStream = preload("res://assets/audio/wave crash behind.mp3")

const _GULLS_1:         AudioStream = preload("res://assets/audio/some gulls.mp3")
const _GULLS_2:         AudioStream = preload("res://assets/audio/some gulls2.mp3")
const _LIGHTHOUSE_GONG: AudioStream = preload("res://assets/audio/lighthouse gong.mp3")
const _BUOY_RINGS:      AudioStream = preload("res://assets/audio/the buoy rings.mp3")
const _DRONING:         AudioStream = preload("res://assets/audio/the droning begins.mp3")

const _SMACKEAR:     AudioStream = preload("res://assets/audio/smackear.mp3")
const _SMACKEAR_WET: AudioStream = preload("res://assets/audio/smackear wet.mp3")
const _RUB_EYES:     AudioStream = preload("res://assets/audio/rub eyes.mp3")

const _GURGLE:      AudioStream = preload("res://assets/audio/gurgle.mp3")
const _GURGLING:    AudioStream = preload("res://assets/audio/gurgling.mp3")
const _DEEP_BREATH: AudioStream = preload("res://assets/audio/deep breath.mp3")
const _PLUNGED_1:   AudioStream = preload("res://assets/audio/plunged.mp3")
const _PLUNGED_2:   AudioStream = preload("res://assets/audio/plunged2.mp3")

const _COFFIN_1:        AudioStream = preload("res://assets/audio/coffin.mp3")
const _COFFIN_2:        AudioStream = preload("res://assets/audio/coffin2.mp3")
const _COFFIN_3:        AudioStream = preload("res://assets/audio/coffin3.mp3")
const _WETCOFFIN_1:     AudioStream = preload("res://assets/audio/wetcoffin.mp3")
const _WETCOFFIN_2:     AudioStream = preload("res://assets/audio/wetcoffin2.mp3")
const _WETCOFFIN_3:     AudioStream = preload("res://assets/audio/wetcoffin3.mp3")
const _SOMEBODY:        AudioStream = preload("res://assets/audio/somebody in the depths.mp3")
const _WEIRD_SOUND:     AudioStream = preload("res://assets/audio/weirdsoundd.mp3")
const _STRANGE_RINGING:    AudioStream = preload("res://assets/audio/strange ringing.mp3")
const _STRANGE_MURMURING:  AudioStream = preload("res://assets/audio/strange murmuring.mp3")
const _STRANGE_CHANTING:   AudioStream = preload("res://assets/audio/strange chanting.mp3")

const _HELLO:           AudioStream = preload("res://assets/audio/hello are you there.mp3")

const _SOMETHING_GOOD:    AudioStream = preload("res://assets/audio/something good.mp3")
const _THINGS_ARENT_GOOD: AudioStream = preload("res://assets/audio/things arent good.mp3")
const _YOU_DARE_RETURN:   AudioStream = preload("res://assets/audio/you dare return.mp3")

# Stingers, keyed by the moment that triggers them (SignalBus.moment_reached).
# A new stinger is one line here plus an emit where the moment happens.
const STINGERS: Dictionary = {
	&"item_collected": _SOMETHING_GOOD,
	&"arrival_reached": _THINGS_ARENT_GOOD,
	&"returned": _YOU_DARE_RETURN,  # nothing emits this yet
}

# ── Grouped pools (populated in _ready to avoid 4.3 const-array issues) ────
var _gulls:     Array[AudioStream]
var _plunged:   Array[AudioStream]
var _coffin:    Array[AudioStream]
var _wetcoffin: Array[AudioStream]

var _ambience_player: AudioStreamPlayer
var _drip: AudioStreamWAV = _make_drip()
var _conch_player: AudioStreamPlayer
var _ring_player: AudioStreamPlayer
var _ring_vol: float = -80.0

# Ear ringing: an 8 kHz triangle wave over violet noise, rising once the
# drown meter passes the point where the hand starts to shake.
const _RING_MIX_RATE: int = 44100
const _RING_TONE_HZ: float = 8000.0
const _RING_TONE_LEVEL: float = 0.55  # triangle wave amplitude
const _RING_NOISE_LEVEL: float = 0.35 # violet noise amplitude
const _RING_DB_START: float = -41.0
const _RING_DB_FULL: float = -21.0
const _RING_FADE_DB_PER_S: float = 30.0
var _elegy_player: AudioStreamPlayer = null
var _rub_eyes_player: AudioStreamPlayer = null

# Continuous plunge loop while an ear is clogged.
const _EAR_PLUNGE_GAIN: float = -10.0
var _ear_plunge_player: AudioStreamPlayer = null
var _was_down: bool = false

# ── Wet footstep loop ────────────────────────────────────────────────────────
var gain_wetwalking: float = -4.0
# Pitch slides from 1.0 at shore to 0.5 (−12 semitones) at 100m.
const _WETWALKING_PITCH_FAR: float = 0.5
const _WETWALKING_FADE_RATE: float = 20.0  # dB per second for volume fade
var _wetwalking_player: AudioStreamPlayer
var _wetwalking_vol: float = -80.0

# ── Drown gurgle loop ────────────────────────────────────────────────────────
const _GURGLING_GAIN_MAX: float = -4.0   # volume at drown = 1.0
const _GURGLING_FADE_RATE: float = 20.0  # dB per second
var _gurgling_player: AudioStreamPlayer
var _gurgling_vol: float = -80.0

# Ear clog — low-pass + panner live on a dedicated "World" bus that all world
# audio routes through. The plunge gets its own bus so it can localise to the
# *clogged* ear rather than being routed to the clear one like everything else.
const _EAR_LP_CUTOFF: float = 300.0
const _EAR_LP_RESONANCE: float = 0.8   # a bit of ringing makes the muffle read clearly
const _UNCLOG_GAIN: float = 3.0         # dB extra on the wet smack that unclogs an ear
const _EAR_CLOG_GAIN: float = 4.0      # dB on the world bus while an ear is clogged
const _WORLD_BUS: StringName  = &"World"
const _PLUNGE_BUS: StringName = &"EarPlunge"
var _ear_lp_idx: int = -1
var _ear_pan_idx: int = -1
var _plunge_pan_idx: int = -1

# ── Wave crash behind — ambient timer near shore ────────────────────────────
const _CRASH_MAX_DIST: float      = 15.0
const _CRASH_INTERVAL_MIN: float  =  6.0
const _CRASH_INTERVAL_MAX: float  = 12.0
const _CRASH_BEHIND_GAIN: float   = -8.0  # offset from gain_waves — quieter than direct hits
var _crash_timer: float = 3.0

const _GURGLE_THRESHOLD: float   = 0.9
const _GURGLE_INTERVAL: float    = 2.5
var _gurgle_timer: float         = 0.0
var _prev_drown: float           = 0.0
var _was_high_drown: bool        = false

# ── Ambient stingers — gulls / lighthouse gong every 15-30 s ─────────────────
const _AMBIENT_INTERVAL_MIN: float = 15.0
const _AMBIENT_INTERVAL_MAX: float = 30.0
const _GULLS_GAIN_OFFSET: float    =  -4.4  # 40% quieter in amplitude
const _GULLS2_GAIN_OFFSET: float   = -14.4  # gulls2 additionally -10 dB
const _LP_CHANCE: float            = 0.5   # probability of low-pass per play
const _LP_FREQ_MIN: float          = 300.0
const _LP_FREQ_MAX: float          = 20000.0
var _ambient_timer: float = randf_range(_AMBIENT_INTERVAL_MIN, _AMBIENT_INTERVAL_MAX)

# ── Wave hit intensity ───────────────────────────────────────────────────────
# Normalisation ceiling for force * (eff_h / player_h).
# Waves at or above this product play at full gain_waves volume.
const _WAVE_MAX_INTENSITY: float = 1.5

func _ready() -> void:
	_gulls     = [_GULLS_1, _GULLS_2]
	_plunged   = [_PLUNGED_1, _PLUNGED_2]
	_coffin    = [_COFFIN_1, _COFFIN_2, _COFFIN_3]
	_wetcoffin = [_WETCOFFIN_1, _WETCOFFIN_2, _WETCOFFIN_3]
	SignalBus.wave_hit.connect(_on_wave_hit)
	SignalBus.impairment_changed.connect(_on_impairment_changed)
	SignalBus.game_reset.connect(reset)
	SignalBus.action_performed.connect(_on_action_performed)
	SignalBus.moment_reached.connect(_on_moment_reached)
	_setup_ear_filter()
	_start_waves_ambience()
	_start_wetwalking()
	_start_gurgling()
	_ring_player = AudioStreamPlayer.new()
	_ring_player.stream = _make_ringing()
	_ring_player.volume_db = -80.0
	_ring_player.bus = _setup_ring_bus()
	add_child(_ring_player)
	_conch_player = AudioStreamPlayer.new()
	_conch_player.stream = _HELLO
	_conch_player.volume_db = gain_surreal
	_conch_player.bus = _WORLD_BUS
	add_child(_conch_player)

func _start_gurgling() -> void:
	(_GURGLING as AudioStreamMP3).loop = true
	_gurgling_player = AudioStreamPlayer.new()
	_gurgling_player.stream = _GURGLING
	_gurgling_player.volume_db = -80.0
	_gurgling_player.bus = _WORLD_BUS
	add_child(_gurgling_player)
	_gurgling_player.play()

func _start_wetwalking() -> void:
	(_WETWALKING as AudioStreamMP3).loop = true
	_wetwalking_player = AudioStreamPlayer.new()
	_wetwalking_player.stream = _WETWALKING
	_wetwalking_player.volume_db = -80.0
	_wetwalking_player.bus = _WORLD_BUS
	add_child(_wetwalking_player)
	_wetwalking_player.play()

func _start_waves_ambience() -> void:
	(_WAVES_AMBIENCE as AudioStreamMP3).loop = true
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.stream = _WAVES_AMBIENCE
	_ambience_player.volume_db = gain_ambience
	_ambience_player.bus = _WORLD_BUS
	add_child(_ambience_player)
	_ambience_player.play()

func _process(delta: float) -> void:
	_update_ringing(delta)
	if StaggerSystem.is_knocked_down != _was_down:  # plunge loop follows the knock-down
		_was_down = StaggerSystem.is_knocked_down
		_update_ear_plunge()
	if not GameManager.is_playing:
		return
	_crash_timer -= delta
	if _crash_timer <= 0.0:
		_crash_timer = randf_range(_CRASH_INTERVAL_MIN, _CRASH_INTERVAL_MAX)
		_try_crash_behind()
	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_ambient_timer = randf_range(_AMBIENT_INTERVAL_MIN, _AMBIENT_INTERVAL_MAX)
		_play_ambient_stinger()
	if DrownMeter.value >= _GURGLE_THRESHOLD:
		_gurgle_timer -= delta
		if _gurgle_timer <= 0.0:
			_gurgle_timer = _GURGLE_INTERVAL
			play_impairment_gurgle()
	else:
		_gurgle_timer = 0.0
	_update_wetwalking(delta)
	_update_gurgling(delta)
	var drown: float = DrownMeter.value
	if drown > 0.5:
		_was_high_drown = true
	if _prev_drown >= 0.8 and drown < 0.8:
		_play(_pick(_wetcoffin), gain_surreal + 10.0, true)
		SignalBus.coughed.emit()
	if _prev_drown >= 0.6 and drown < 0.6:
		play_surreal_coffin()
	if _prev_drown > 0.0 and drown == 0.0:
		if _was_high_drown:
			play_impairment_breath()
		_was_high_drown = false
	_prev_drown = drown

# ── Public play methods ─────────────────────────────────────────────────────

func play_wave_hit(wave_data: WaveData) -> void:
	var player_h: float = GameManager.player_height()
	var eff_h: float    = WavePhysics.effective_height(wave_data.height, GameManager.water_level())
	var stream: AudioStream = _WAVE_HIT_UNDERWATER if eff_h >= player_h else _WAVE_HIT_1

	# Volume scales with force * relative height, floored at 0.
	# sqrt gives perceptual linearity: small waves are quiet but audible.
	var intensity: float    = clampf(wave_data.force * (eff_h / player_h) / _WAVE_MAX_INTENSITY, 0.0, 1.0)
	var volume_db: float    = gain_waves + linear_to_db(maxf(sqrt(intensity), 0.0001))
	_play(stream, volume_db, true)

func play_ambience_gulls() -> void:      _play(_pick(_gulls), gain_ambience, true)
func play_ambience_buoy() -> void:       _play(_BUOY_RINGS, gain_ambience, true)
func play_ambience_droning() -> void:    _play(_DRONING, gain_ambience, true)

# Rub eyes — plays while the player wipes their eyes, fades out on release.
func play_rub_eyes() -> void:
	if _rub_eyes_player and is_instance_valid(_rub_eyes_player):
		_rub_eyes_player.queue_free()
	var p := AudioStreamPlayer.new()
	p.stream = _RUB_EYES
	p.volume_db = gain_impairment
	p.bus = _WORLD_BUS
	p.finished.connect(func() -> void:
		if _rub_eyes_player == p:
			_rub_eyes_player = null
		p.queue_free()
	, CONNECT_ONE_SHOT)
	_rub_eyes_player = p
	add_child(p)
	p.play()

func fade_rub_eyes(duration: float) -> void:
	if not _rub_eyes_player or not is_instance_valid(_rub_eyes_player):
		return
	var p: AudioStreamPlayer = _rub_eyes_player
	_rub_eyes_player = null
	var tween := create_tween()
	tween.tween_property(p, "volume_db", -80.0, duration)
	tween.tween_callback(p.queue_free)

# Ear smack — fires when the player clears an ear. Wet variant if the ear was
# clogged. Left ear plays as-is; right ear is imaged to the right side.
func play_ear_smack(is_right_ear: bool, was_wet: bool) -> void:
	var stream: AudioStream = _SMACKEAR_WET if was_wet else _SMACKEAR
	var vol: float = gain_impairment + (_UNCLOG_GAIN if was_wet else 0.0)
	if not is_right_ear:
		_play(stream, vol, false)
		return
	# Right ear: route through a temporary panned bus, freed when the sound ends.
	var bus_name := StringName("EarSmack_%d" % [randi()])
	AudioServer.add_bus()
	var bus_idx: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(bus_idx, bus_name)
	AudioServer.set_bus_send(bus_idx, _WORLD_BUS)
	var pan := AudioEffectPanner.new()
	pan.pan = 1.0
	AudioServer.add_bus_effect(bus_idx, pan)
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = vol
	player.bus = bus_name
	player.finished.connect(func() -> void:
		AudioServer.remove_bus(AudioServer.get_bus_index(bus_name))
		player.queue_free()
	)
	add_child(player)
	player.play()

# Own bus for the ringing: reverb, then straight to Master, so the ear clog filter
# (on the world bus) never touches it. We hear it even with both ears clogged.
func _setup_ring_bus() -> StringName:
	AudioServer.add_bus()
	var idx: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, &"Ringing")
	AudioServer.set_bus_send(idx, &"Master")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.85
	rev.damping = 0.35
	rev.wet = 0.4
	rev.dry = 0.8
	AudioServer.add_bus_effect(idx, rev)
	return &"Ringing"

func _update_ringing(delta: float) -> void:
	var start: float = CursorManager.SHAKE_START  # same point the hand starts to shake
	var t: float = clampf((DrownMeter.value - start) / (1.0 - start), 0.0, 1.0) if GameManager.is_playing else 0.0
	var target: float = lerpf(_RING_DB_START, _RING_DB_FULL, sqrt(t)) if t > 0.0 else -80.0
	_ring_vol = move_toward(_ring_vol, target, _RING_FADE_DB_PER_S * delta)
	_ring_player.volume_db = _ring_vol
	if _ring_vol > -79.0 and not _ring_player.playing:
		_ring_player.play()
	elif _ring_vol <= -79.0 and _ring_player.playing:
		_ring_player.stop()

# Synthesised: 2s of 8 kHz triangle wave plus violet noise (differentiated white noise).
# 2s holds a whole number of 8 kHz cycles at 44.1 kHz, so the loop is seamless.
func _make_ringing() -> AudioStreamWAV:
	var n: int = _RING_MIX_RATE * 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var white := PackedFloat32Array()
	white.resize(n)
	for i: int in n:
		white[i] = rng.randf_range(-1.0, 1.0)
	var violet := PackedFloat32Array()
	violet.resize(n)
	var violet_peak: float = 0.001
	for i: int in n:
		violet[i] = white[i] - white[posmod(i - 1, n)]
		violet_peak = maxf(violet_peak, absf(violet[i]))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i: int in n:
		var phase: float = fposmod(float(i) * _RING_TONE_HZ / _RING_MIX_RATE, 1.0)
		var tri: float = 4.0 * absf(phase - 0.5) - 1.0
		var mix: float = tri * _RING_TONE_LEVEL + violet[i] / violet_peak * _RING_NOISE_LEVEL
		data.encode_s16(i * 2, int(clampf(mix, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = _RING_MIX_RATE
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = n
	wav.data = data
	return wav

# Menu feedback: a soft water drip, lower and louder on click than on hover.
# Straight to Master so a clogged ear doesn't muffle the UI; plays while paused.
func play_menu_drip(clicked: bool) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _drip
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.volume_db = -12.0 if clicked else -22.0
	p.pitch_scale = 0.75 if clicked else randf_range(1.1, 1.3)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

# Synthesised: a short sine that bends upward and dies away.
func _make_drip() -> AudioStreamWAV:
	var rate: int = 22050
	var count: int = int(rate * 0.09)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(count)
		phase += TAU * lerpf(450.0, 1100.0, t * t) / rate
		var env: float = minf(t / 0.05, 1.0) * pow(1.0 - t, 2.0)
		data.encode_s16(i * 2, int(sin(phase) * env * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func play_impairment_gurgle() -> void:   _play(_GURGLE, gain_impairment + 5.0, true)
func play_impairment_plunged() -> void:  _play(_pick(_plunged), gain_impairment, true)
func play_impairment_breath() -> void:   _play(_DEEP_BREATH, gain_impairment + 5.0, true)

func play_surreal_coffin() -> void:
	_play(_pick(_coffin), gain_surreal + 5.0, true)
	SignalBus.coughed.emit()
func play_surreal_somebody() -> void:    _play(_SOMEBODY, gain_surreal, true)
func play_surreal_weird() -> void:       _play(_WEIRD_SOUND, gain_surreal, true)
func play_surreal_ringing() -> void:     _play(_STRANGE_RINGING, gain_surreal, true)

func _on_moment_reached(moment: StringName) -> void:
	if STINGERS.has(moment):
		_play(STINGERS[moment], gain_stingers, false)

func play_elegy_loop() -> void:
	if _elegy_player and is_instance_valid(_elegy_player):
		_elegy_player.queue_free()
	(_ELEGY as AudioStreamMP3).loop = true
	_elegy_player = AudioStreamPlayer.new()
	_elegy_player.stream = _ELEGY
	_elegy_player.volume_db = gain_surreal
	_elegy_player.bus = _WORLD_BUS
	add_child(_elegy_player)
	_elegy_player.play()

func fade_out_elegy(duration: float) -> void:
	if not _elegy_player or not is_instance_valid(_elegy_player):
		return
	var p: AudioStreamPlayer = _elegy_player
	_elegy_player = null
	var tween := create_tween()
	tween.tween_property(p, "volume_db", -80.0, duration)
	tween.tween_callback(p.queue_free)

func reset() -> void:
	_conch_player.stop()
	fade_out_elegy(0.5)
	_prev_drown       = 0.0
	_was_high_drown   = false
	_gurgle_timer     = 0.0
	_crash_timer      = randf_range(_CRASH_INTERVAL_MIN, _CRASH_INTERVAL_MAX)
	_ambient_timer    = randf_range(_AMBIENT_INTERVAL_MIN, _AMBIENT_INTERVAL_MAX)
	_wetwalking_vol   = -80.0
	if _wetwalking_player:
		_wetwalking_player.volume_db = -80.0
	_gurgling_vol = -80.0
	if _gurgling_player:
		_gurgling_player.volume_db = -80.0

# ── Signal handlers ─────────────────────────────────────────────────────────

func _on_wave_hit(wave_data: WaveData) -> void:
	play_wave_hit(wave_data)
	var player_h: float = GameManager.player_height()
	var eff_h: float    = WavePhysics.effective_height(wave_data.height, GameManager.water_level())
	if eff_h >= player_h:
		play_impairment_plunged()

# ── Internal ────────────────────────────────────────────────────────────────

const _VARIATION_MAX: float = 0.15

func _try_crash_behind() -> void:
	var dist: float = GameManager.distance
	if dist >= _CRASH_MAX_DIST:
		return
	# Linear fade: full volume at shore, silent at CRASH_MAX_DIST.
	var vol_linear: float = 1.0 - dist / _CRASH_MAX_DIST
	var volume_db: float  = gain_waves + _CRASH_BEHIND_GAIN + linear_to_db(maxf(vol_linear, 0.0001))
	_play(_WAVE_CRASH_BEHIND, volume_db, true)

func _play(stream: AudioStream, base_db: float, vary: bool) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.bus = _WORLD_BUS
	var variation_db: float = 0.0
	if vary:
		variation_db = linear_to_db(1.0 - randf() * _VARIATION_MAX)
	player.volume_db = base_db + variation_db
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()

const _SURREAL_DIST_1: float = 70.0  # strange murmuring
const _SURREAL_DIST_2: float = 80.0  # strange ringing / somebody in the depths
const _SURREAL_DIST_3: float = 90.0  # strange chanting

func _play_ambient_stinger() -> void:
	var stream: AudioStream
	var base_db: float
	var dist: float = GameManager.distance
	if dist >= _SURREAL_DIST_3:
		stream = _STRANGE_CHANTING
		base_db = gain_surreal
	elif dist >= _SURREAL_DIST_2:
		base_db = gain_surreal
		match randi() % 2:
			0: stream = _STRANGE_RINGING
			1: stream = _SOMEBODY
	elif dist >= _SURREAL_DIST_1:
		stream = _STRANGE_MURMURING
		base_db = gain_surreal
	else:
		base_db = gain_ambience
		match randi() % 3:
			0: stream = _GULLS_1;        base_db += _GULLS_GAIN_OFFSET
			1: stream = _GULLS_2;        base_db += _GULLS2_GAIN_OFFSET
			2: stream = _LIGHTHOUSE_GONG

	var variation_db: float = linear_to_db(1.0 - randf() * _VARIATION_MAX)
	var volume_db: float    = base_db + variation_db

	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = _WORLD_BUS

	if randf() < _LP_CHANCE:
		# Spin up a temporary bus with a low-pass effect so the filter is
		# isolated to this one player and freed with it.
		var bus_name: StringName = "AmbLP_%d" % [randi()]
		AudioServer.add_bus()
		var bus_idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_idx, bus_name)
		AudioServer.set_bus_send(bus_idx, _WORLD_BUS)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = randf_range(_LP_FREQ_MIN, _LP_FREQ_MAX)
		AudioServer.add_bus_effect(bus_idx, lp)
		player.bus = bus_name
		player.finished.connect(func() -> void:
			AudioServer.remove_bus(AudioServer.get_bus_index(bus_name))
			player.queue_free()
		)
	else:
		player.finished.connect(player.queue_free)

	add_child(player)
	player.play()

func _update_gurgling(delta: float) -> void:
	var target_vol: float = lerpf(-80.0, _GURGLING_GAIN_MAX, DrownMeter.value) if DrownMeter.value > 0.001 else -80.0
	_gurgling_vol = move_toward(_gurgling_vol, target_vol, _GURGLING_FADE_RATE * delta)
	_gurgling_player.volume_db = _gurgling_vol

func _update_wetwalking(delta: float) -> void:
	var walking: bool = Input.is_action_pressed(&"walk_forward") and not StaggerSystem.is_knocked_down and not StaggerSystem.is_recovering()
	var target_vol: float = gain_wetwalking if walking else -80.0
	if _wetwalking_vol < target_vol:
		_wetwalking_vol = minf(_wetwalking_vol + _WETWALKING_FADE_RATE * delta, target_vol)
	else:
		_wetwalking_vol = maxf(_wetwalking_vol - _WETWALKING_FADE_RATE * delta, target_vol)
	_wetwalking_player.volume_db = _wetwalking_vol
	_wetwalking_player.pitch_scale = lerpf(1.0, _WETWALKING_PITCH_FAR,
			clampf(GameManager.distance / 100.0, 0.0, 1.0))

func _setup_ear_filter() -> void:
	# World bus: everything heard "through the ears" routes here, so the clog
	# low-pass / panner affect it. Sends to Master.
	AudioServer.add_bus()
	var world: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(world, _WORLD_BUS)
	AudioServer.set_bus_send(world, &"Master")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = _EAR_LP_CUTOFF
	lp.resonance = _EAR_LP_RESONANCE
	AudioServer.add_bus_effect(world, lp)
	_ear_lp_idx = AudioServer.get_bus_effect_count(world) - 1
	AudioServer.set_bus_effect_enabled(world, _ear_lp_idx, false)
	var pan := AudioEffectPanner.new()
	pan.pan = 0.0
	AudioServer.add_bus_effect(world, pan)
	_ear_pan_idx = AudioServer.get_bus_effect_count(world) - 1
	AudioServer.set_bus_effect_enabled(world, _ear_pan_idx, false)

	# Plunge bus: bypasses the world panner (straight to Master) so the clog sound
	# can sit in the clogged ear.
	AudioServer.add_bus()
	var plunge: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(plunge, _PLUNGE_BUS)
	AudioServer.set_bus_send(plunge, &"Master")
	var ppan := AudioEffectPanner.new()
	ppan.pan = 0.0
	AudioServer.add_bus_effect(plunge, ppan)
	_plunge_pan_idx = AudioServer.get_bus_effect_count(plunge) - 1

# Conch shell: putting a hand to either ear brings up the voice, one at a time.
func _on_action_performed(action: StringName) -> void:
	if action != &"clear_left_ear" and action != &"clear_right_ear":
		return
	if ItemManager.is_enabled(&"conch") and not _conch_player.playing:
		_conch_player.play()

func _on_impairment_changed(type: StringName, _state: bool) -> void:
	if type == &"left_ear" or type == &"right_ear":
		_update_ear_filter()
		_update_ear_plunge()

# Loop plunge / plunge2 back to back at -10 dB while an ear is clogged and we're knocked down.
func _update_ear_plunge() -> void:
	var left: bool  = ImpairmentSystem.left_ear_impaired
	var right: bool = ImpairmentSystem.right_ear_impaired
	var clogged: bool = (left or right) and StaggerSystem.is_knocked_down

	# Pan the clog sound to the clogged ear (centred when both).
	var plunge: int = AudioServer.get_bus_index(_PLUNGE_BUS)
	var pan: float = 0.0
	if left and not right:
		pan = -1.0
	elif right and not left:
		pan = 1.0
	(AudioServer.get_bus_effect(plunge, _plunge_pan_idx) as AudioEffectPanner).pan = pan
	AudioServer.set_bus_effect_enabled(plunge, _plunge_pan_idx, left != right)

	var have: bool = _ear_plunge_player != null and is_instance_valid(_ear_plunge_player)
	if clogged and not have:
		_ear_plunge_player = AudioStreamPlayer.new()
		_ear_plunge_player.stream = _pick(_plunged)
		_ear_plunge_player.volume_db = _EAR_PLUNGE_GAIN
		_ear_plunge_player.bus = _PLUNGE_BUS
		_ear_plunge_player.finished.connect(_on_ear_plunge_finished)
		add_child(_ear_plunge_player)
		_ear_plunge_player.play()
	elif not clogged and have:
		_ear_plunge_player.queue_free()
		_ear_plunge_player = null

func _on_ear_plunge_finished() -> void:
	if _ear_plunge_player == null or not is_instance_valid(_ear_plunge_player):
		return
	_ear_plunge_player.stream = _pick(_plunged)
	_ear_plunge_player.play()

func _update_ear_filter() -> void:
	var world: int = AudioServer.get_bus_index(_WORLD_BUS)
	var left: bool  = ImpairmentSystem.left_ear_impaired
	var right: bool = ImpairmentSystem.right_ear_impaired
	AudioServer.set_bus_volume_db(world, _EAR_CLOG_GAIN if left or right else 0.0)
	if left and right:
		# Both clogged: muffle everything, stay centered.
		AudioServer.set_bus_effect_enabled(world, _ear_lp_idx, true)
		AudioServer.set_bus_effect_enabled(world, _ear_pan_idx, false)
	elif left:
		# Left clogged, right clear: clear ear hears fine, silence the clogged side.
		AudioServer.set_bus_effect_enabled(world, _ear_lp_idx, false)
		AudioServer.set_bus_effect_enabled(world, _ear_pan_idx, true)
		(AudioServer.get_bus_effect(world, _ear_pan_idx) as AudioEffectPanner).pan = 1.0
	elif right:
		# Right clogged, left clear: clear ear hears fine, silence the clogged side.
		AudioServer.set_bus_effect_enabled(world, _ear_lp_idx, false)
		AudioServer.set_bus_effect_enabled(world, _ear_pan_idx, true)
		(AudioServer.get_bus_effect(world, _ear_pan_idx) as AudioEffectPanner).pan = -1.0
	else:
		AudioServer.set_bus_effect_enabled(world, _ear_lp_idx, false)
		AudioServer.set_bus_effect_enabled(world, _ear_pan_idx, false)

func _pick(pool: Array[AudioStream]) -> AudioStream:
	return pool[randi() % pool.size()]
