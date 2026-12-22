---
name: resumen-semana
description: Resume la semana con la bitácora y los pendientes de la bóveda, y guarda el resumen como nota.
argument-hint: "[pasada, opcional]"
disable-model-invocation: true
model: sonnet
allowed-tools: Read Grep Glob Bash(date *) Edit({{BOVEDA_REGLA}}/_sistema/semanas/**)
---

Resume una semana de trabajo a partir de la bóveda, que está en `{{BOVEDA}}`. Usa siempre esa ruta, aunque la sesión esté abierta en
otra carpeta.

- Hoy: !`date +%F`
- Lunes de esta semana: !`date -d 'sunday -6 days' +%F`
- Semana pedida (vacío = esta semana; "pasada" = la que empezó 7 días antes): $ARGUMENTS

La semana va de lunes a domingo.

1. **Bitácora.** `_sistema/bitacora.md` es larga: busca con Grep los títulos `^## 20` con su número de línea y lee solo el tramo de
   esa semana. Cuenta las entradas.
2. **Pendientes.** Lee `_sistema/pendientes.md`: lo marcado con fecha de esa semana y lo que sigue abierto.
3. **Semana anterior.** Si existe su nota en `_sistema/semanas/`, compara sus 3 prioridades con lo que se hizo.
4. **Guarda** la nota en `_sistema/semanas/semana_<fecha del lunes>.md`. Si ya existe, léela y actualízala, conservando lo que el
   usuario haya escrito a mano. Formato:

```markdown
---
nombre: "Semana del <lunes> al <domingo>"
tipo: sistema
estado: <en curso | cerrada>
actualizado: <hoy>
relacionados: ["[[bitacora|Bitácora]]", "[[pendientes|Pendientes]]"]
---

# Semana del <lunes> al <domingo>

## En una línea
## Hecho
(por proyecto o curso, enlazado a su índice; resultados, no una lista de tareas)
## Decisiones
## Falta
(primero lo que tiene fecha límite)
## Prioridades de la semana anterior
(cumplida, a medias o sin hacer; si no hay nota anterior, dilo)
## 3 prioridades para la próxima semana
(cada una con su porqué)
```

5. **No cambies nada más:** ni la bitácora ni los pendientes. Si ves un pendiente que ya parece hecho, avísalo.

No inventes: si un día no tiene entradas, no supongas qué pasó. Las prioridades son una propuesta tuya; dilo así.
En pantalla muestra solo: una línea de resumen, lo más importante que se hizo, las 3 prioridades y la ruta de la nota.
