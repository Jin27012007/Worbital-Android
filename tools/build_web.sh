#!/usr/bin/env bash
# Exporta a versão web provisória (preset "Web", sem threads) e prepara para hospedagem
# com limite de tamanho por arquivo: o index.wasm é dividido em partes e remontado no
# navegador antes de o Godot carregá-lo.
# Uso: GODOT=/caminho/godot tools/build_web.sh [pasta_saida]
set -euo pipefail
GODOT="${GODOT:-godot}"
OUT="${1:-export/web}"
PART_SIZE="${PART_SIZE:-20000000}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
rm -rf "$OUT"
mkdir -p "$OUT"
"$GODOT" --headless --path . --export-release "Web" "$OUT/index.html"

WASM="$OUT/index.wasm"
SIZE=$(stat -c %s "$WASM")
split -b "$PART_SIZE" -d -a 1 "$WASM" "$OUT/index.wasm.part"
PARTS=()
for f in "$OUT"/index.wasm.part*; do
  mv "$f" "$f.wasm"
  PARTS+=("\"$(basename "$f").wasm\"")
done
rm "$WASM"
# Pacote de dados como JSON (base64): alguns hosts não servem a extensão .pck.
python3 -c "import base64,json,sys; json.dump({'format':'godot-pck-base64','data':base64.b64encode(open(sys.argv[1],'rb').read()).decode()}, open(sys.argv[2],'w'))" "$OUT/index.pck" "$OUT/index.pck.json"
rm "$OUT/index.pck"
PART_LIST=$(IFS=,; echo "${PARTS[*]}")

python3 - "$OUT/index.html" "$PART_LIST" "$SIZE" <<'PY'
import sys
path, parts, size = sys.argv[1], sys.argv[2], sys.argv[3]
html = open(path, encoding="utf-8").read()
patch = """<script>
{
  // Remonta o index.wasm a partir das partes e o index.pck a partir do JSON\n  // antes de o carregador do Godot buscá-los.
  const parts = [%s];
  const size = %s;
  const original = window.fetch.bind(window);
  window.fetch = function (input, init) {
    const url = typeof input === "string" ? input : (input && input.url) || "";
    if (/(^|\\/)index\\.wasm(\\?|$)/.test(url)) {
      return Promise.all(parts.map((p) => original(p).then((r) => {
        if (!r.ok) throw new Error("Falha ao baixar " + p + ": " + r.status);
        return r.arrayBuffer();
      }))).then((bufs) => new Response(new Blob(bufs, { type: "application/wasm" }), {
        status: 200,
        headers: { "Content-Type": "application/wasm", "Content-Length": String(size) },
      }));
    }
    if (/(^|\\/)index\\.pck(\\?|$)/.test(url)) {
      return original("index.pck.json").then((r) => {
        if (!r.ok) throw new Error("Falha ao baixar index.pck.json: " + r.status);
        return r.json();
      }).then((j) => {
        const bin = atob(j.data);
        const bytes = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
        return new Response(bytes, { status: 200, headers: { "Content-Length": String(bytes.length) } });
      });
    }
    return original(input, init);
  };
}
</script>
""" % (parts, size)
html = html.replace('<script src="index.js"></script>', patch + '\t\t<script src="index.js"></script>', 1)
meta = ('<meta name="claude:search" content="Astral Front, jogo de estratégia e artilharia orbital por turnos '
        'jogado no navegador. Você mira e dispara projéteis que curvam com a gravidade de uma estrela e de planetas '
        'em órbita, contra uma IA. Visual espacial escuro com órbitas, planetas coloridos e trajetória pontilhada.">')
html = html.replace("</title>", "</title>\n\t\t" + meta, 1)
open(path, "w", encoding="utf-8").write(html)
PY
echo "Web exportada em $OUT (wasm $SIZE bytes em ${#PARTS[@]} partes)"
ls -la "$OUT"
