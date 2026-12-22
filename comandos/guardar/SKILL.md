---
name: guardar
description: Propone qué guardar de esta conversación en la bóveda y, con el OK del usuario, escribe las notas, la bitácora y los pendientes.
argument-hint: "[tema o aclaración, opcional]"
disable-model-invocation: true
---

Guarda en la bóveda lo que vale la pena de esta conversación. La bóveda está en `{{BOVEDA}}`: usa siempre esa ruta,
aunque la sesión esté abierta en otra carpeta.

Indicación del usuario (puede estar vacía): $ARGUMENTS

Si en esta conversación escribe otra persona y no el dueño de la bóveda, no guardes nada: dilo y termina.

## Paso 1. Prepara (sin escribir nada)
1. Si no tienes en contexto el `CLAUDE.md` de la bóveda, léelo: manda sobre nombres, YAML, enlaces y formato de la bitácora.
2. Elige qué guardar: decisiones y su porqué, resultados, explicaciones, errores y cómo se resolvieron, próximos pasos.
   Deja fuera lo que ya está en la bóveda, los intentos sin valor y las contraseñas o claves.
3. Busca el destino con `INICIO.md` y el índice del proyecto, curso o área. Busca si ya existe una nota del tema:
   ampliarla es mejor que crear otra. Si lo nuevo contradice una nota, señálalo y pregunta cuál vale.

## Paso 2. Propón y espera
Muestra una tabla corta y no escribas hasta que el usuario responda:

| Nota | ¿Nueva o ampliada? | Qué se guarda |
|---|---|---|

Debajo, en una línea cada uno: la entrada de la bitácora, los pendientes que se marcan o agregan, y las dudas de destino con
opciones (la recomendada primero). Si no hay nada que valga la pena, dilo y ofrece solo la bitácora.
Termina preguntando si lo guardas así. Si corrige algo, cambia solo eso.

## Paso 3. Escribe (solo con su OK)
1. **Notas:** detalladas, no resumidas. Vuelve a leer cada nota justo antes de cambiarla y agrega sin quitar lo que ya tenía.
   Separa lo que dijo el usuario, lo que agregaste tú y lo que no se comprobó.
2. **Enlaces:** cada nota nueva se enlaza desde su índice. Si el proyecto o curso es nuevo, agrega su línea en `INICIO.md`.
3. **Bitácora:** una entrada arriba de `_sistema/bitacora.md`, después del encabezado y con su mismo formato.
4. **Pendientes:** en `_sistema/pendientes.md` marca lo hecho con la fecha y agrega lo nuevo.
5. No borres notas ni toques `CLAUDE.md`. No copies nada de la bóveda a un repositorio, una web ni una conexión.

Al terminar, di en máximo 5 líneas qué notas cambiaste, qué quedó sin guardar y el próximo paso.
