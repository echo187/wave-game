class_name Music
extends RefCounted

# Decode a WAV at runtime (bypasses the importer, which truncates large files).
static func load_wav(path: String) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Music: cannot open " + path)
		return null
	var channels := 1
	var sample_rate := 44100
	var bits := 16
	var data_offset := -1
	# Skip the 12-byte RIFF header: "RIFF" + size + "WAVE"
	f.seek(12)
	while f.get_position() < f.get_length():
		var chunk_id: int = f.get_32()
		var chunk_size: int = f.get_32()
		if chunk_id == 0x20746d66: # "fmt "
			f.get_16() # audio format
			channels = f.get_16()
			sample_rate = f.get_32()
			f.get_32() # byte rate
			f.get_16() # block align
			bits = f.get_16()
			var extra: int = chunk_size - 16
			if extra > 0:
				f.seek(f.get_position() + extra)
		elif chunk_id == 0x61746164: # "data"
			data_offset = f.get_position()
			break
		else:
			f.seek(f.get_position() + chunk_size)
	if data_offset < 0:
		push_error("Music: no data chunk in " + path)
		return null
	f.seek(data_offset)
	var data := f.get_buffer(f.get_length() - data_offset)
	f.close()
	var stream := AudioStreamWAV.new()
	stream.mix_rate = sample_rate
	stream.stereo = channels > 1
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = data.size() / 2 / channels
	return stream
