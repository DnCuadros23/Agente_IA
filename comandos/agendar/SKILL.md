---
name: agendar
description: Crea, mueve o borra un evento de Google Calendar a partir de una frase, con recordatorios según su tipo y siempre con el OK del usuario.
argument-hint: "<qué, qué día y a qué hora>"
disable-model-invocation: true
allowed-tools: Read Bash(date *) mcp__claude_ai_Google_Calendar__list_events mcp__claude_ai_Google_Calendar__list_calendars
---

Pedido del usuario: $ARGUMENTS

- Ahora: !`date '+%F %H:%M, día %u de la semana (1 = lunes)'`
- Bóveda: `{{BOVEDA}}`

1. Lee `_sistema/agenda.md` de la bóveda: calendario de destino, tipos de evento, duración y recordatorios.
2. **Entiende el pedido.** Calcula la fecha exacta y di el día de la semana. Pregunta solo si falta el día o la hora, o si la
   frase admite dos fechas. Si no dice cuánto dura, usa la duración de `agenda.md` y márcala como supuesta.
   Una fecha que ya pasó se pregunta, no se adivina.
3. **Busca choques:** lee los eventos de ese día en los calendarios de la lista. Si ya existe el mismo evento, dilo en vez de repetirlo.
4. **Propón y espera el OK:** título, día y hora, calendario, avisos y choques, en pocas líneas. No crees nada todavía.
   Si hay un choque, ofrece qué hacer con el otro evento, pero no lo cambies sin que lo confirme.
5. **Con su OK**, crea el evento con esos recordatorios propios (`overrideReminders`, tipo `popup`), sin invitados ni enlace de
   reunión, salvo que los pida. Vuelve a leerlo y confirma en una línea lo que quedó en el calendario.

Mover o borrar sigue los mismos pasos: muestra cuál es y cómo queda, y espera. Si el evento se repite, pregunta si el cambio es solo
para ese día o para toda la serie.
No pongas en el evento notas de la bóveda, datos de salud, dinero ni familia: el calendario está en internet.
