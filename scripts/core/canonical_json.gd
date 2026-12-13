class_name CanonicalJson
extends RefCounted
## Serialização JSON canônica (chaves ordenadas, precisão total) e hash SHA-256.


static func stringify(data: Variant) -> String:
	return JSON.stringify(data, "", true, true)


static func sha256_text(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()


static func vec_to_array(v: Vector2) -> Array:
	return [v.x, v.y]


static func array_to_vec(a: Variant) -> Vector2:
	if typeof(a) != TYPE_ARRAY or (a as Array).size() != 2:
		return Vector2(NAN, NAN)
	return Vector2(float(a[0]), float(a[1]))


const FLOAT_PREFIX: String = "f64:"


## Converte recursivamente todo float em "f64:<hex IEEE-754>" para ida e volta bit a bit
## (o parser JSON não garante arredondamento exato de decimais longos).
static func encode_floats(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var b := PackedByteArray()
			b.resize(8)
			b.encode_double(0, v)
			return FLOAT_PREFIX + b.hex_encode()
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = encode_floats(v[k])
			return out
		TYPE_ARRAY:
			var arr := []
			for item in v:
				arr.append(encode_floats(item))
			return arr
	return v


static func decode_floats(v: Variant) -> Variant:
	match typeof(v):
		TYPE_STRING:
			var s: String = v
			if s.begins_with(FLOAT_PREFIX) and s.length() == FLOAT_PREFIX.length() + 16:
				return s.substr(FLOAT_PREFIX.length()).hex_decode().decode_double(0)
			return s
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = decode_floats(v[k])
			return out
		TYPE_ARRAY:
			var arr := []
			for item in v:
				arr.append(decode_floats(item))
			return arr
	return v
