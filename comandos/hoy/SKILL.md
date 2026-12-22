---
name: hoy
description: Dice en pocas líneas qué toca ahora, qué sigue y si hay algo importante, con Google Calendar y los pendientes de la bóveda.
disable-model-invocation: true
model: haiku
allowed-tools: Read Grep ToolSearch Bash(date *) Bash(sleep *) mcp__claude_ai_Google_Calendar__list_events mcp__claude_ai_Google_Calendar__list_calendars
---

Di qué toca hoy. Solo lees: no crees, cambies ni borres eventos ni archivos.

- Ahora: !`date '+%F %H:%M, día %u de la semana (1 = lunes)'`
- Bóveda: `{{BOVEDA}}`

1. Lee `_sistema/agenda.md` de la bóveda: dice qué calendarios usar, qué cuenta como importante y cómo leer los eventos.
2. Lee con Google Calendar los eventos de **hoy** (de 00:00 a 23:59) en cada calendario de la lista. Después busca los
   importantes de los próximos 3 días con `list_events` y su filtro `fullText`, una búsqueda por cada palabra clave, para no traer la rutina completa.
3. En `_sistema/pendientes.md` busca con Grep los `- [ ]` que tengan una fecha límite dentro de los próximos 7 días. Omite los que están en pausa.

Si no ves las herramientas de Google Calendar, búscalas con ToolSearch ("google calendar list_events"); si no aparecen, espera unos
segundos y busca otra vez, porque la conexión puede estar cargando. Si aun así no responde, dilo en una línea y muestra solo los pendientes. No inventes eventos.

Responde en **5 líneas como máximo**, sin tablas ni listas de todo el día:
- **Ahora:** lo que está en curso y hasta qué hora, o "libre".
- **Sigue:** solo el próximo bloque, con su hora.
- **Importante:** exámenes, reuniones o ponencias de hoy y de los próximos 3 días, y pendientes por vencer. Si no hay, "nada".
- **Ojo:** solo si dos eventos se cruzan. Si no hay choques, omite la línea.

No juzgues si cumplió o no lo planificado.
