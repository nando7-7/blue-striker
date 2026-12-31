class_name PortraitTransfer
extends RefCounted
## Portraits use small reliable messages, including over EOS P2P. Keep each
## message below the transport limit and assemble only bounded square JPEGs.

const CHUNK_BYTES := 800


class Assembler:
	var _bytes := PackedByteArray()
	var _total := 0

	func push(part: Dictionary) -> PackedByteArray:
		if part.is_empty():
			return PackedByteArray()
		if part.offset == 0:
			_bytes = PackedByteArray()
			_total = part.total
		if _total != part.total or part.offset != _bytes.size():
			return PackedByteArray()
		_bytes.append_array(part.data)
		if _bytes.size() != _total:
			return PackedByteArray()
		var result := _bytes
		_bytes = PackedByteArray()
		_total = 0
		return result if PortraitTransfer.valid_image(result) else PackedByteArray()


static func encode(id: int, image: PackedByteArray, offset: int) -> PackedByteArray:
	return Wire.Writer.new().u8(Protocol.Msg.PORTRAIT).u16(id).u16(offset).u16(image.size()) \
			.bytes(image.slice(offset, mini(offset + CHUNK_BYTES, image.size()))).data()


static func decode(data: PackedByteArray) -> Dictionary:
	var r := Wire.Reader.new(data)
	if r.u8() != Protocol.Msg.PORTRAIT:
		return {}
	var id := r.u16()
	var offset := r.u16()
	var total := r.u16()
	var count := r.remaining()
	if not r.ok or total < 1 or total > Protocol.MAX_AVATAR_BYTES or count < 1 \
			or count > CHUNK_BYTES or offset + count > total:
		return {}
	return {"id": id, "offset": offset, "total": total, "data": r.bytes(count)}


## Check JPEG dimensions before handing network data to the image decoder.
static func valid_image(data: PackedByteArray) -> bool:
	if data.size() < 12 or data.size() > Protocol.MAX_AVATAR_BYTES or data[0] != 0xff or data[1] != 0xd8:
		return false
	var pos := 2
	while pos + 3 < data.size():
		if data[pos] != 0xff:
			return false
		while pos < data.size() and data[pos] == 0xff:
			pos += 1
		if pos + 2 >= data.size():
			return false
		var marker := data[pos]
		pos += 1
		var length := (int(data[pos]) << 8) | int(data[pos + 1])
		if length < 2 or pos + length > data.size():
			return false
		if marker in [0xc0, 0xc1, 0xc2]:
			if length < 8:
				return false
			var height := (int(data[pos + 3]) << 8) | int(data[pos + 4])
			var width := (int(data[pos + 5]) << 8) | int(data[pos + 6])
			return width == height and width > 0 and width <= 128
		if marker == 0xda or marker == 0xd9:
			return false
		pos += length
	return false
