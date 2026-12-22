---
name: contexto
description: Carga desde la bóveda el contexto de un proyecto, curso o área y dice en qué va y qué sigue.
argument-hint: "<proyecto, curso o sigla>"
disable-model-invocation: true
allowed-tools: Read Grep Glob
---

Carga el contexto de **$ARGUMENTS** desde la bóveda, que está en `{{BOVEDA}}`. Usa siempre esa ruta, aunque la sesión esté
abierta en otra carpeta. Solo lee: no cambies ningún archivo.

1. **Encuentra el índice.** Busca el nombre en `INICIO.md`. Si es una sigla o no aparece, búscalo en la línea `aliases:` de los
   archivos `*__indice.md`.
   - Si no escribió ningún nombre, muestra los proyectos y cursos activos de `INICIO.md` y pregunta cuál.
   - Si hay varios posibles, pregunta cuál, con opciones. Si no existe, dilo y sugiere los más parecidos. No adivines.
2. **Lee solo esto:**
   - el índice completo;
   - en `_sistema/pendientes.md`, lo que corresponde a ese proyecto;
   - en `_sistema/bitacora.md`, las 3 entradas más nuevas que lo mencionan. El archivo es largo: busca el nombre con Grep y lee
     solo esas líneas.
   No abras las demás notas: di cuáles hay y ábrelas cuando la tarea las necesite.
3. **Responde en unas 5 líneas:**
   - **Qué es** y su estado.
   - **Lo último** que se hizo, con la fecha.
   - **Falta:** los pendientes, primero los que tienen fecha límite.
   - **Próximo paso** recomendado.
   - **Notas leídas**, y las que convendría abrir según lo que se vaya a hacer.

Si el índice, los pendientes y la bitácora se contradicen, dilo en una línea y pregunta cuál vale. Lo que no esté en las notas no lo
completes: di que falta. Cierra preguntando qué se va a hacer hoy.
