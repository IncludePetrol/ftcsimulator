class_name Musica
extends AudioStreamPlayer
## Colonna sonora, divisa per contesto:
##   "gioco": res://assets/musica/gioco/   (durante le sfide)
##   "menu":  res://assets/musica/menu/    (menu principale)
## piu' i brani personali in user://musica/ (Opzioni -> "Apri cartella musica"), che suonano in
## entrambi. Brani .ogg / .mp3 in ordine casuale; crediti e licenze in assets/musica/LEGGIMI.txt.
## Volume sul bus "Musica" (Opzioni -> Audio); a zero non suona niente.

var contesto := "menu"
var _brani: Array[String] = []
var _i := 0
var _tw: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = "Musica"
	finished.connect(_prossimo)
	ricarica()


static func cartella_utente() -> String:
	return ProjectSettings.globalize_path("user://musica")


func imposta_contesto(c: String) -> void:
	if c == contesto and playing:
		return
	contesto = c
	ricarica()


func ricarica() -> void:
	_brani.clear()
	var dir := "res://assets/musica/" + contesto
	for f in ResourceLoader.list_directory(dir):
		if f.get_extension().to_lower() in ["ogg", "mp3"]:
			_brani.append(dir + "/" + f)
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


## Livello fisso del lettore: il volume scelto e' sul bus (cosi' cambia subito, anche in pausa).
func _db() -> float:
	return 0.0


func aggiorna_volume() -> void:
	volume_db = _db()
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
	# entrata morbida
	volume_db = -40.0
	play()
	if _tw:
		_tw.kill()
	_tw = create_tween()
	_tw.tween_property(self, "volume_db", _db(), 1.5)
