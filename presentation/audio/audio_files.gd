class_name AudioFiles
extends RefCounted
## Finds and loads sound files by folder scan. Works in exported builds, where
## the folder lists `name.wav.import` / `name.wav.remap` instead of the source.
## Missing folders and files give empty results, never errors.

const EXTENSIONS: Array[String] = ["wav", "ogg"]
const MUSIC_EXTENSIONS: Array[String] = ["mp3", "ogg", "wav"]


## Sorted, unique resource paths of the sounds directly inside `dir`.
static func list_sounds(dir: String, extensions: Array[String] = EXTENSIONS) -> Array[String]:
	var found: Dictionary = {}
	if not DirAccess.dir_exists_absolute(dir):
		return []
	for file: String in DirAccess.get_files_at(dir):
		var name: String = source_name(file)
		if name.get_extension().to_lower() in extensions:
			found[dir.path_join(name)] = true
	var out: Array[String] = []
	for path: String in found:
		out.append(path)
	out.sort()
	return out


## `file` without a trailing .import or .remap (exported builds list those).
static func source_name(file: String) -> String:
	for suffix: String in [".import", ".remap"]:
		if file.ends_with(suffix):
			return file.trim_suffix(suffix)
	return file


## The streams of `dir` that load; empty if none.
static func load_streams(dir: String) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for path: String in list_sounds(dir):
		if ResourceLoader.exists(path):
			var stream: AudioStream = load(path) as AudioStream
			if stream != null:
				out.append(stream)
	return out


## `stream` set to loop over its whole length, without needing an import setting.
static func looped(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamWAV:
		var wav: AudioStreamWAV = (stream as AudioStreamWAV).duplicate()
		var bytes_per_sample: int = 1
		if wav.format == AudioStreamWAV.FORMAT_16_BITS:
			bytes_per_sample = 2
		if wav.stereo:
			bytes_per_sample *= 2
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / bytes_per_sample)
		return wav
	if stream is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = (stream as AudioStreamOggVorbis).duplicate()
		ogg.loop = true
		return ogg
	if stream is AudioStreamMP3:
		var mp3: AudioStreamMP3 = (stream as AudioStreamMP3).duplicate()
		mp3.loop = true
		return mp3
	return stream
