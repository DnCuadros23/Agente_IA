"""Extrae lo conversado con Claude Code en un día: mensajes del usuario y respuestas finales, sin herramientas.

Uso: py -3.13 diario_extraer.py <carpeta de sesiones> <AAAA-MM-DD> <salida.txt>
Escribe el texto en la salida e imprime la hora del último mensaje. Si ese día no hubo sesiones, no imprime nada.
Omite las sesiones automáticas (claude -p) y los subagentes.
"""
import datetime as dt
import json
import re
import sys
from pathlib import Path

MAX_USUARIO, MAX_CLAUDE, MAX_TOTAL = 700, 1200, 90_000
RUIDO = re.compile(r"<(system-reminder|command-message|command-name|local-command-\w+|task-notification)\b.*?</\1>", re.S)
CLAVE = re.compile(r"(?i)((?:contraseñ\w*|password|clave|token|api[ _-]?key|pin)\s*(?:es|:|=)\s*)\S+")


def texto(mensaje):
    c = mensaje.get("content", "")
    if isinstance(c, list):
        c = "\n".join(b.get("text", "") for b in c if b.get("type") == "text")
    return CLAVE.sub(r"\1[oculto]", RUIDO.sub("", c)).strip()


def recortar(t, n):
    return t if len(t) <= n else t[:n] + " […]"


def main(carpeta, dia, salida):
    dia = dt.date.fromisoformat(dia)
    inicio = dt.datetime.combine(dia, dt.time()).timestamp()
    sesiones, ultimo = [], None
    for archivo in Path(carpeta).glob("*.jsonl"):
        if archivo.stat().st_mtime < inicio:
            continue
        turnos, pendiente, automatica = [], None, False
        with archivo.open(encoding="utf-8", errors="replace") as f:
            for linea in f:
                # filtro barato antes de leer el JSON: hay sesiones de cientos de MB
                if '"type":"user"' not in linea and '"type":"assistant"' not in linea:
                    continue
                try:
                    d = json.loads(linea)
                except ValueError:
                    continue
                if d.get("type") not in ("user", "assistant") or d.get("isSidechain") or d.get("isMeta"):
                    continue
                if d.get("entrypoint") == "sdk-cli":
                    automatica = True
                    break
                hora = dt.datetime.fromisoformat(d["timestamp"].replace("Z", "+00:00")).astimezone()
                if hora.date() != dia:
                    continue
                t = texto(d.get("message", {}))
                # el resumen que deja Claude Code al compactar no es un mensaje del usuario
                if not t or d.get("isCompactSummary") or t.startswith("This session is being continued"):
                    continue
                if d["type"] == "user":
                    if pendiente:
                        turnos.append(pendiente)
                        pendiente = None
                    turnos.append((hora, "USUARIO", recortar(t, MAX_USUARIO)))
                else:
                    pendiente = (hora, "CLAUDE", recortar(t, MAX_CLAUDE))  # solo queda el último de cada turno
        if pendiente:
            turnos.append(pendiente)
        if automatica or not turnos:
            continue
        sesiones.append(turnos)
        ultimo = max(ultimo or turnos[-1][0], turnos[-1][0])
    if not sesiones:
        return
    sesiones.sort(key=lambda s: s[0][0])
    cupo = MAX_TOTAL // len(sesiones)
    partes = []
    for i, turnos in enumerate(sesiones, 1):
        cuerpo = "\n\n".join(f"[{h:%H:%M}] {quien}: {t}" for h, quien, t in turnos)
        if len(cuerpo) > cupo:  # conserva el inicio y, sobre todo, el final
            cuerpo = cuerpo[: cupo // 3] + "\n\n[… parte omitida …]\n\n" + cuerpo[-2 * cupo // 3 :]
        partes.append(f"### Sesión {i} ({turnos[0][0]:%H:%M} a {turnos[-1][0]:%H:%M})\n\n{cuerpo}")
    Path(salida).write_text("\n\n".join(partes), encoding="utf-8")
    print(ultimo.strftime("%Y-%m-%dT%H:%M:%S"))


if __name__ == "__main__":
    main(*sys.argv[1:4])
