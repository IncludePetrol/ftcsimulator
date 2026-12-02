class_name Classifica
extends RefCounted
## Classifica dei piloti (high score) per sfida, salvata in locale in user://classifica.cfg.
## Ogni voce: {nome, valore, data}. Per "percorso" vince il tempo piu' BASSO, per le altre il
## punteggio piu' ALTO. Una sola voce per pilota (nickname, maiuscole indifferenti): si tiene
## il suo risultato migliore. La classifica online e' in classifica_online.gd.

const FILE := "user://classifica.cfg"
const MAX_VOCI := 20
const SFIDE := {
	"raccolta": {"nome": "Raccolta 2:00", "unita": "POLLEN", "basso_vince": false},
	"percorso": {"nome": "Percorso", "unita": "s", "basso_vince": true},
	"partita": {"nome": "Partita (TeleOp 2:00)", "unita": "punti", "basso_vince": false},
}


static func voci(sfida: String) -> Array:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return []
	var l: Array = cfg.get_value("classifica", sfida, [])
	return migliori_per_pilota(l, SFIDE.get(sfida, {}).get("basso_vince", false))


## Chiave del pilota: lo stesso nickname scritto con maiuscole o spazi diversi e' la stessa persona.
static func chiave(nome: String) -> String:
	return nome.strip_edges().to_lower()


## Ordina dal migliore e tiene solo la voce migliore di ogni pilota.
static func migliori_per_pilota(l: Array, basso: bool) -> Array:
	var ord := l.duplicate()
	ord.sort_custom(func(a, b): return a["valore"] < b["valore"] if basso else a["valore"] > b["valore"])
	var visti := {}
	var out: Array = []
	for v in ord:
		var k := chiave(str(v["nome"]))
		if visti.has(k):
			continue
		visti[k] = true
		out.append(v)
	return out


## Aggiunge un risultato; restituisce la posizione (1 = primo) oppure 0 se fuori classifica o
## se il pilota aveva gia' fatto meglio (resta il suo risultato migliore).
static func aggiungi(sfida: String, nome: String, valore: float) -> int:
	if not SFIDE.has(sfida):
		return 0
	nome = nome.strip_edges()
	if nome.is_empty():
		nome = "Pilota"
	var basso: bool = SFIDE[sfida]["basso_vince"]
	var l := voci(sfida)
	for v in l:
		if chiave(str(v["nome"])) == chiave(nome):
			if (valore >= v["valore"]) if basso else (valore <= v["valore"]):
				return 0
			l.erase(v)
			break
	var voce := {"nome": nome.substr(0, 20), "valore": valore, "data": Time.get_date_string_from_system()}
	l.append(voce)
	l = migliori_per_pilota(l, basso)
	if l.size() > MAX_VOCI:
		l.resize(MAX_VOCI)
	var cfg := ConfigFile.new()
	cfg.load(FILE)
	cfg.set_value("classifica", sfida, l)
	cfg.save(FILE)
	return l.find(voce) + 1


static func migliore(sfida: String) -> Variant:
	var l := voci(sfida)
	return null if l.is_empty() else l[0]


static func azzera() -> void:
	var cfg := ConfigFile.new()
	cfg.save(FILE)


static func formatta(sfida: String, valore: float) -> String:
	if sfida == "percorso":
		return Interfaccia.fmt_tempo(valore)
	return "%d %s" % [int(valore), SFIDE.get(sfida, {}).get("unita", "")]


## Testo della classifica (prime n voci) per il menu.
static func testo(sfida: String, n := 10) -> String:
	var l := voci(sfida)
	if l.is_empty():
		return "  (nessun risultato)"
	var righe := PackedStringArray()
	for i in mini(n, l.size()):
		var v: Dictionary = l[i]
		righe.append("  %d. %-16s %s   %s" % [i + 1, v["nome"], formatta(sfida, v["valore"]), v.get("data", "")])
	return "\n".join(righe)
