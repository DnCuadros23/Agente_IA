# Agente_IA

Sistema personal de "segundo cerebro". Una bóveda de **Obsidian** funciona como memoria única,
y un conjunto de scripts captura, convierte y organiza la información automáticamente.

> Estado: en construcción. Este repo documenta el proceso y comparte el código, las plantillas y la guía.
> No contiene notas personales: la bóveda de cada persona es privada y se queda en su computadora.

## Por qué existe
Quien estudia o trabaja con herramientas de IA suele tener su contexto repartido:
- Cada proyecto vive en un chat separado, aunque los temas estén conectados. Lo que aprendes en
  optimización sirve en machine learning, pero un chat no sabe lo que pasó en el otro.
- El chat y el agente que trabaja con tus archivos tampoco comparten memoria: al cambiar de uno a otro,
  toca explicar todo de nuevo.
- Convertir, ordenar y archivar documentos a mano quita tiempo y se deja de hacer.

## Relevancia
- **Una memoria que es tuya:** las notas son archivos Markdown en tu computadora. Si cambias de
  herramienta, tu información sigue contigo.
- **Menos repetición:** el contexto se escribe una vez y se reutiliza en todos los proyectos.
- **Menor costo:** el agente lee primero un índice y abre solo lo que necesita, en vez de leerlo todo.
- **Replicable:** cualquier persona puede copiar la estructura y adaptarla a sus cursos o proyectos.

## Objetivos
**General:** construir un sistema personal de IA, con Obsidian como memoria única, que centralice el
contexto de todos los proyectos, automatice la captura y las tareas repetitivas, y se use con una sola instrucción.

| # | Objetivo específico | Se cumple cuando… | Estado |
|---|---|---|---|
| 1 | Memoria única | hay al menos 4 proyectos migrados y enlazados entre sí | Cumplido |
| 2 | Captura automática | un archivo en la entrada se convierte y archiva sin pasos manuales | Cumplido |
| 3 | Contexto a mano | un comando carga en qué va un proyecto y qué sigue | Cumplido |
| 4 | Uso eficiente de modelos | las tareas simples usan por defecto el modelo más económico | Cumplido |
| 5 | Conexiones | los audios del celular se transcriben solos y hay conexión con Google Calendar | Cumplido |
| 6 | Interfaz simple | se puede usar por voz y desde una página web | Pendiente |
| 7 | Instalable por otros | otra persona lo instala siguiendo solo este README | En curso |

## Principios
1. **Primero la memoria.** Todo lo demás depende de que la información esté ordenada.
2. **Privacidad.** Las notas nunca se suben; aquí solo se comparte el método y el código.
3. **Un solo punto de entrada.** Dejas los archivos en un lugar y no decides nada más.
4. **Nada se borra sin confirmar.** Los originales se conservan y todo queda en un registro.
5. **Por partes.** Cada fase se prueba y se corrige antes de empezar la siguiente.

## Cómo funciona
Hay **un solo punto de entrada**. Tú dejas los archivos ahí y el sistema hace el resto:

```
00_Bandeja/_entrada/<proyecto>/   ← 1. dejas aquí tus archivos (PDF, DOCX, audio, ipynb, .md…)
            │
            ▼  convertir.ps1
00_Bandeja/_por_archivar/<proyecto>/ ← 2. sala de espera: notas en Markdown listas para archivar
00_Bandeja/_procesados/<proyecto>/← 3. los originales ya convertidos
00_Bandeja/_registro.md           ← 4. una línea por archivo
            │
            ▼  el agente clasifica
01_Proyectos/, 02_Cursos/, …      ← 5. destino final, enlazado desde el índice del proyecto
```

`scripts/convertir.ps1` recorre `_entrada/` y sus subcarpetas, y respeta la subcarpeta del proyecto en la salida:
- **Audios** (`.mp3 .wav .ogg .m4a .flac .aac`): los transcribe con Whisper, en local y en español. Los que están en
  una carpeta que empieza con `ingles` se transcriben en inglés. El idioma se cambia con `-Idioma`.
- **Notebooks** (`.ipynb`): los convierte con nbconvert.
- **PDF:** decide página por página. El texto limpio se extrae en local; las fórmulas, figuras y escaneos se guardan
  como imagen en `00_Bandeja/_por_leer/` para que los lea el agente, y las láminas repetidas de una animación se omiten.
- **Fotos** (`.png .jpg .webp`): quedan por leer.
- **Código y texto** (`.py .cpp .sql .txt`…): se copian completos.
- **Otros documentos** (DOCX, PPTX, XLSX, HTML…): los convierte con markitdown.
- **Markdown** (`.md`): los mueve tal cual, porque ya están listos.

A cada nota le agrega un encabezado YAML (`fuente`, `fecha`, `tipo`), si no lo tiene. Si la conversión falla
o deja una nota vacía, el original se queda en `_entrada/` y se marca como error.

### El registro
`00_Bandeja/_registro.md` es una tabla con una línea por archivo:

```
| fecha | archivo original | tipo | destino | estado |
|---|---|---|---|---|
| 2026-01-15 10:30 | mi-proyecto/apuntes.pdf | documento | 00_Bandeja/_por_archivar/mi-proyecto/apuntes.md | pendiente |
```

El script escribe cada línea como `pendiente`, `por leer` (el agente debe completar esas páginas) o `error`. Los errores se
avisan además en `_sistema/preguntas.md`. Cuando la nota se archiva en su destino final, esa misma línea se cambia a `ok` con la ruta definitiva.

## Estructura de la bóveda
```
<tu-boveda>/
├── 00_Bandeja/
│   ├── _entrada/        ← único lugar donde dejas archivos (una subcarpeta por proyecto)
│   ├── _por_leer/       ← imágenes que debe leer el agente
│   ├── _por_archivar/   ← notas convertidas, a la espera de su destino
│   ├── _procesados/     ← originales ya convertidos
│   └── _registro.md     ← registro de todo lo que entra
├── 01_Proyectos/        ← un proyecto por carpeta
├── 02_Cursos/           ← un curso por carpeta
├── 03_Areas/            ← temas continuos (deporte, finanzas…)
├── 04_Recursos/         ← material de referencia
├── 05_Archivo/          ← lo terminado
├── _sistema/            ← plantillas, bitácora, pendientes, agenda, diario y resúmenes
└── INICIO.md            ← mapa general: una línea por proyecto o curso
```

Cada proyecto tiene un índice `<slug>__indice.md` y un archivo por tema `<slug>__<tema>.md`.
Para enlazar, apunta siempre al archivo: `[[<slug>__indice|Nombre legible]]`. El índice también lleva
`aliases: [Nombre legible]`, pero en Obsidian los alias solo sirven para buscar y sugerir notas.
Las plantillas están en `templates/`.

## Requisitos
- [Obsidian](https://obsidian.md/): la bóveda es la memoria del sistema.
- [Claude Code](https://docs.claude.com/en/docs/claude-code/overview): el agente que lee, clasifica y trabaja sobre la bóveda.
- Python 3.13 (los scripts lo llaman con `py -3.13`; se cambia en `$versionPython`, al inicio de `convertir.ps1`) y [ffmpeg](https://ffmpeg.org/) (Whisper lo necesita para leer audio).

## Instalación (Windows)
1. Instala los requisitos.
2. Instala las dependencias de Python:
   ```powershell
   py -3.13 -m pip install openai-whisper nbconvert pypdfium2 pillow "markitdown[all]"
   ```
3. Crea la estructura de carpetas de arriba en tu bóveda de Obsidian y copia las plantillas de `templates/`.
4. Indica dónde está tu bóveda:
   ```powershell
   [Environment]::SetEnvironmentVariable("AGENTE_IA_BOVEDA", "C:\ruta\a\tu\boveda", "User")
   ```
   Si no defines la variable, el script usa la ruta por defecto que está al inicio de `convertir.ps1`.

## Uso
1. Deja tus archivos en `00_Bandeja/_entrada/<proyecto>/`.
2. Ejecuta:
   ```powershell
   .\scripts\convertir.ps1
   ```
   Opciones: `-Boveda "C:\otra\boveda"` para usar otra bóveda, y `-ModeloWhisper small` para
   transcribir mejor (más lento; los modelos son `tiny`, `base`, `small`, `medium` y `large`).
3. Revisa `00_Bandeja/_registro.md` y archiva las notas pendientes en su proyecto.

### Captura automática
Para no ejecutar `convertir.ps1` a mano, instala la captura una sola vez:
```powershell
.\scripts\instalar-captura.ps1
```
Desde entonces `vigilar.ps1` arranca con tu sesión de Windows, sin ventana, y convierte cada archivo cuando termina
de copiarse a `_entrada/`. Lo que falla se queda ahí y no se reintenta hasta que el archivo cambie.
El detalle queda en `_sistema/logs/captura.log`. Para desinstalarla: `.\scripts\instalar-captura.ps1 -Quitar`.

### Archivado automático
`archivar.ps1` ejecuta el agente sin ventana: transcribe lo `por leer`, archiva lo que tiene destino claro y deja
las dudas en `_sistema/preguntas.md`. Solo puede leer y escribir notas, y si no hay nada pendiente no gasta tokens.
Inicia sesión una vez con `claude auth login` y prográmalo:
```powershell
.\scripts\instalar-archivado.ps1 -Horas 12
```

### Comandos
Comandos para Claude Code que usan tu bóveda desde cualquier carpeta:

| Comando | Qué hace |
|---|---|
| `/guardar [tema]` | Propone qué guardar de la conversación y en qué nota. Con tu confirmación escribe las notas, la bitácora y los pendientes |
| `/contexto <proyecto>` | Lee el índice, los pendientes y lo último de la bitácora de un proyecto, y dice en qué va y qué sigue |
| `/resumen-semana [pasada]` | Resume la semana, propone 3 prioridades y guarda la nota en `_sistema/semanas/` |
| `/hoy` | Dice qué toca ahora, qué sigue y si hay algo importante, en 5 líneas |
| `/semana` | Muestra lo importante de los próximos 7 días y qué conviene preparar |
| `/agendar <qué, día y hora>` | Propone el evento con sus recordatorios, revisa choques y lo crea solo con tu confirmación |

Usan `INICIO.md`, `CLAUDE.md` (las reglas de tu bóveda), `_sistema/bitacora.md` y `_sistema/pendientes.md`. Instálalos una vez, y otra si los cambias:
```powershell
.\scripts\instalar-comandos.ps1
```
Los tres últimos necesitan la conexión de Google Calendar de tu cuenta de Claude y tus reglas en `_sistema/agenda.md`
(copia `templates/agenda.md`): qué calendarios usar, qué es importante y con cuánta anticipación avisar.

Se editan en `comandos/`. Para desinstalarlos: `.\scripts\instalar-comandos.ps1 -Quitar`.

### Resumen del día automático
`resumen-dia.ps1` lee tu Google Calendar, los pendientes y el diario, y te muestra un aviso de Windows: qué toca ahora, qué sigue,
qué tocaba antes, en qué trabajaste de verdad y lo importante. Un bloque del calendario no se da por hecho solo por estar ahí. Lo guarda en `_sistema/hoy.md`, solo en tu PC. Necesita la conexión de Google Calendar en tu
cuenta de Claude y tus reglas en `_sistema/agenda.md`. Prográmalo una vez:
```powershell
.\scripts\instalar-resumen.ps1 -Hora 07:30
```
Si la PC estaba apagada, sale al encenderla. El detalle queda en `_sistema/logs/resumen-dia.log`.
Para quitarlo: `.\scripts\instalar-resumen.ps1 -Quitar`.

### Diario automático
`diario.ps1` resume cada noche lo que conversaste con Claude Code en la carpeta de tu bóveda: qué hiciste, qué estudiaste, qué decidiste y
qué quedó abierto. Lo guarda en `_sistema/diario/AAAA-MM-DD.md` y te avisa. Omite las sesiones automáticas, contrasta con la bitácora y
los pendientes, y conserva lo que escribas en "Mis notas". Si no hubo sesiones, no gasta tokens. Prográmalo una vez:
```powershell
.\scripts\instalar-diario.ps1 -Hora 23:00
```
Para quitarlo: `.\scripts\instalar-diario.ps1 -Quitar`.

### Grabaciones desde el celular (opcional)
[Syncthing](https://syncthing.net/) puede enviar la carpeta de la grabadora a `00_Bandeja/_entrada/grabaciones/`. Compártela como
"solo enviar" en el celular y "solo recibir" en la PC: así, procesar un audio en la PC no lo borra del celular.

### Cuánto gasta
Medido el 22/12/2026 con el plan Pro, una corrida por tarea. El costo es el equivalente en la API que informa Claude Code: con el plan
no se paga aparte, pero sirve para comparar.

| Tarea | Modelo | Tokens de salida | Equivalente en API |
|---|---|---|---|
| Resumen del día | Haiku | 8 420 | USD 0.02 |
| Diario | Sonnet | 2 908 | USD 0.30 |
| Archivar 3 PDF cortos (4 páginas leídas como imagen) | Sonnet | 10 846 | USD 0.33 |
| Archivar una clase de 84 láminas (38 leídas como imagen) | Sonnet | 18 114 | USD 0.72 |
| Sin nada pendiente o sin cambios | ninguno | 0 | 0 |

El archivado no carga las conexiones de tu cuenta de Claude (`--strict-mcp-config`): así empieza con unos 11 000 tokens de contexto en vez de 201 000.
Cada corrida anota su gasto en `_sistema/logs/`.

## Hoja de ruta
| Fase | Qué incluye | Estado |
|---|---|---|
| 0. Arranque | Estructura de la bóveda, plantillas y script de conversión | Terminada |
| 1. Memoria única | Migrar el contexto de los proyectos, con índices y enlaces entre temas | Terminada |
| 2. Captura automática | La conversión se dispara sola al soltar un archivo | Terminada |
| 3. Comandos | Guardar lo trabajado, cargar el contexto de un proyecto y resumir la semana | Terminada |
| 4. Celular y conexiones | Syncthing, Google Calendar, avisos, resumen del día y diario | Terminada |
| 5. Interfaz | [Agentics](docs/arquitectura-web.md): página web, voz y finanzas personales | En diseño |

Este README se actualiza al cerrar cada fase.
