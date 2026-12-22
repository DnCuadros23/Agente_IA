"""Convierte un PDF a Markdown sin perder información en silencio.

Decide página por página:
  - texto limpio            -> se extrae aquí, en local
  - fórmula, figura o escaneo -> se guarda como imagen y queda marcada POR LEER, para que la lea el agente
  - lámina de una animación -> se omite si TODO su contenido está en la página siguiente

Uso: py pdf_a_md.py entrada.pdf salida.md carpeta_imagenes ruta_para_enlaces
Imprime: paginas;texto;por_leer;omitidas
"""
import ctypes
import re
import sys
from collections import Counter
from pathlib import Path

import pypdfium2 as pdfium
import pypdfium2.raw as raw

MINIMO_TEXTO = 60        # menos caracteres que esto: escaneo, figura o página vacía
AREA_FIGURA = 0.04       # una imagen que ocupa más de esta parte de la página es contenido
TRAZOS_FIGURA = 8        # trazos propios (sin contar la plantilla) a partir de los que hay un diagrama
LADO_IMAGEN = 1400       # píxeles del lado mayor de la imagen que leerá el agente
FUENTE_MATE = re.compile(r'CMMI|CMSY|CMEX|MSAM|MSBM|CMBSY|Math|Symbol|STIX|EUFM', re.I)
SIGNO_MATE = re.compile(r'[∑∏∫√∞∂∇≤≥≠≈≡∈∉⊆⊂∪∩∀∃→⇒⇔ΘΩΣΠΔαβγδελμπρστφχψωθ⌊⌋⌈⌉²³ᵀ⁻¹₀-₉ŷȳ×·±]')
VINETAS = set('•◦▶►■□–-*·')


def fuente(textpage, i):
    buf = ctypes.create_string_buffer(128)
    raw.FPDFText_GetFontInfo(textpage.raw, i, buf, 128, ctypes.c_int())
    return buf.value.decode('utf-8', 'ignore')


def indices(tp):
    """Cuenta subíndices y superíndices: un carácter pegado al anterior, más pequeño y en otra altura."""
    total, antes = 0, None
    caja = raw.FS_RECTF()
    for i in range(tp.count_chars()):
        c = chr(raw.FPDFText_GetUnicode(tp.raw, i) or 32)
        if c.isspace() or not raw.FPDFText_GetLooseCharBox(tp.raw, i, caja):
            antes = None
            continue
        x0, x1, y0, y1 = caja.left, caja.right, caja.bottom, caja.top
        alto = y1 - y0
        if antes and c.isalnum():
            ax1, ay0, ay1 = antes
            grande = ay1 - ay0
            if 0 < alto < 0.85 * grande and abs(x0 - ax1) < 0.35 * grande and abs(y0 - ay0) > 0.03 * grande \
                    and y0 < ay1 and y1 > ay0:
                total += 1
        antes = (x1, y0, y1)
    return total


def color(objeto, leer_color):
    v = [ctypes.c_uint() for _ in range(4)]
    leer_color(objeto.raw, *v)
    return tuple(x.value for x in v)


def marco(objeto):
    a, b, c, d = objeto.get_bounds() if hasattr(objeto, 'get_bounds') else objeto.get_pos()
    return round(a), round(b), round(c), round(d)


def analizar(pagina):
    tp = pagina.get_textpage()
    texto = tp.get_text_range().replace('\r\n', '\n').replace('\ufffe', '-').strip()
    mate = len(SIGNO_MATE.findall(texto))
    for i in range(tp.count_chars()):
        c = chr(raw.FPDFText_GetUnicode(tp.raw, i) or 32)
        if not c.isspace() and c not in VINETAS and FUENTE_MATE.search(fuente(tp, i)):
            mate += 1
    mate += indices(tp)
    ancho, alto = pagina.get_size()
    imagenes, trazos = [], []
    for o in pagina.get_objects(max_depth=4):
        if o.type == raw.FPDF_PAGEOBJ_IMAGE:
            try:
                imagenes.append(marco(o))
            except Exception:
                imagenes.append((0, 0, round(ancho), round(alto)))
        elif o.type in (raw.FPDF_PAGEOBJ_PATH, raw.FPDF_PAGEOBJ_SHADING):
            try:
                # posición y colores: así se nota si una animación solo cambia el color de una figura
                trazos.append((marco(o), color(o, raw.FPDFPageObj_GetFillColor), color(o, raw.FPDFPageObj_GetStrokeColor)))
            except Exception:
                trazos.append(('?', id(o)))
    return dict(texto=texto, letras=len(''.join(texto.split())), mate=mate, imagenes=imagenes, trazos=trazos,
                area=ancho * alto, palabras=Counter(texto.split()))


def main(entrada, salida, carpeta, enlace):
    pdf = pdfium.PdfDocument(entrada)
    pags = [analizar(p) for p in pdf]
    n = len(pags)
    # Lo que se repite en más de la mitad de las páginas es plantilla (logo, fondo), no contenido
    veces = Counter(b for p in pags for b in set(p['imagenes']))
    veces_trazo = Counter(b for p in pags for b in set(p['trazos']))
    for p in pags:
        propias = [b for b in p['imagenes'] if n < 4 or veces[b] <= n / 2]
        p['dibujo'] = sum(1 for b in p['trazos'] if n < 4 or veces_trazo[b] <= n / 2)
        p['figura'] = any(abs((c - a) * (d - b)) > AREA_FIGURA * p['area'] for a, b, c, d in propias) \
            or p['dibujo'] >= TRAZOS_FIGURA

    lineas, omitidas, leer, limpias = [], [], [], 0
    carpeta = Path(carpeta)
    for i, p in enumerate(pags, 1):
        sig = pags[i] if i < n else None
        if sig and p['letras'] >= MINIMO_TEXTO and not (p['palabras'] - sig['palabras']) \
                and (p['dibujo'] < TRAZOS_FIGURA or set(p['trazos']) <= set(sig['trazos'])) and set(p['imagenes']) <= set(sig['imagenes']):
            omitidas.append(i)
            continue
        lineas.append(f'\n## Página {i}\n')
        motivo = 'poco texto' if p['letras'] < MINIMO_TEXTO else 'fórmulas' if p['mate'] else 'figura' if p['figura'] else ''
        if not motivo:
            limpias += 1
            lineas.append(p['texto'] + '\n')
            continue
        leer.append(i)
        carpeta.mkdir(parents=True, exist_ok=True)
        nombre = f'pag-{i:03d}.png'
        pagina = pdf[i - 1]
        pagina.render(scale=LADO_IMAGEN / max(pagina.get_size())).to_pil().convert('RGB').quantize(64).save(carpeta / nombre)
        lineas.append(f'> POR LEER ({motivo})\n\n![[{enlace}/{nombre}]]\n')
    cab = [f'# {Path(entrada).stem}\n',
           f'> {n} páginas: {limpias} con texto, {len(leer)} por leer como imagen, {len(omitidas)} omitidas por repetirse en la siguiente.']
    if omitidas:
        cab.append('> Omitidas: ' + ', '.join(map(str, omitidas)) + '. Están en el original.')
    Path(salida).write_text('\n'.join(cab + lineas), encoding='utf-8', newline='\n')
    print(f'{n};{limpias};{len(leer)};{len(omitidas)}')


if __name__ == '__main__':
    main(*sys.argv[1:5])
