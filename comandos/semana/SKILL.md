---
name: semana
description: Muestra lo importante de los próximos 7 días y qué conviene preparar, con Google Calendar y los pendientes de la bóveda.
disable-model-invocation: true
model: sonnet
allowed-tools: Read Grep ToolSearch Bash(date *) Bash(sleep *) mcp__claude_ai_Google_Calendar__list_events mcp__claude_ai_Google_Calendar__list_calendars
---

Prepara al usuario para los próximos 7 días. Solo lees: no crees, cambies ni borres eventos ni archivos.
(Para mirar hacia atrás existe `/resumen-semana`.)

- Hoy: !`date '+%F, día %u de la semana (1 = lunes)'`
- Hasta: !`date -d '+7 days' +%F`
- Bóveda: `{{BOVEDA}}`

1. Lee `_sistema/agenda.md` de la bóveda: dice qué calendarios usar, qué cuenta como importante y cómo leer los eventos.
2. Lee con Google Calendar los eventos de esos 7 días en cada calendario de la lista.
3. En `_sistema/pendientes.md` mira los `- [ ]` abiertos, primero los que tienen fecha.

Si no ves las herramientas de Google Calendar, búscalas con ToolSearch ("google calendar list_events"); si no aparecen, espera unos
segundos y busca otra vez, porque la conexión puede estar cargando. Si aun así no responde, dilo en una línea y usa solo los pendientes. No inventes eventos.

Responde en **12 líneas como máximo**:
- **En una línea:** cómo viene la semana (días de trabajo, días libres, carga).
- **Importante:** exámenes, reuniones, ponencias y fechas límite, en orden, con día y hora. Si no hay, dilo.
- **Prepara con tiempo:** hasta 3 cosas, cada una con el día en que conviene hacerla según los huecos reales. Son propuestas tuyas.
- **Choques:** eventos que se cruzan, con el día y una solución posible. Si no hay, omite la línea.

La rutina que se repite no se detalla: basta con decir qué días no se podrá cumplir.
