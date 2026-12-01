class_name Musica
extends AudioStreamPlayer
## Colonna sonora: suona in ordine casuale i brani .ogg / .mp3 di
##   res://assets/musica/   (quelli inclusi nell'app; vedi assets/musica/LEGGIMI.txt per le licenze)
##   user://musica/         (i brani che ognuno aggiunge: Menu -> "Apri cartella musica")
## Volume a parte (Menu -> Musica). Con volume 0 non suona niente.

var _brani: Array[String] = []
var _i := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = "Master"
	finished.connect(_prossimo)
	ricarica()


static func cartella_utente() -> String:
	return ProjectSettings.globalize_path("user://musica")


func ricarica() -> void:
	_brani.clear()
	for f in ResourceLoader.list_directory("res://assets/musica"):
		if f.get_extension().to_lower() in ["ogg", "mp3"]:
			_brani.append("res://assets/musica/" + f)
	DirAccess.make_dir_recursive_absolute(cartella_utente())
	var d := DirAccess.open("user://musica")
	if d:
		for f in d.get_files():
			if f.get_extension().to_lower() in ["ogg", "mp3"]:
				_brani.append("user://musica/" + f)
	_brani.shuffle()
	_i = 0
	stop()
	aggiorna_volume()


func aggiorna_volume() -> void:
	volume_db = linear_to_db(maxf(Parametri.volume_musica, 0.0001)) - 6.0
	if Parametri.volume_musica <= 0.001 or _brani.is_empty():
		stop()
	elif not playing:
		_prossimo()


func _prossimo() -> void:
	if _brani.is_empty() or Parametri.volume_musica <= 0.001:
		return
	var p: String = _brani[_i % _brani.size()]
	_i += 1
	var s: AudioStream
	if p.begins_with("res://"):
		s = load(p)
	elif p.get_extension().to_lower() == "ogg":
		s = AudioStreamOggVorbis.load_from_file(p)
	else:
		s = AudioStreamMP3.load_from_file(p)
	if s == null:
		return
	if s is AudioStreamOggVorbis or s is AudioStreamMP3:
		s.loop = _brani.size() == 1    # un solo brano: in loop
	stream = s
	play()
