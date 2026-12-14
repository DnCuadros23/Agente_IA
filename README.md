# Agente_IA

Sistema personal de "segundo cerebro". Una bóveda de **Obsidian** funciona como memoria única,
y un conjunto de scripts captura, convierte y organiza la información automáticamente.

> Estado: en construcción. La bóveda con tus notas es tuya y local: este repo solo tiene el código.

## Cómo funciona
Hay **un solo punto de entrada**. Tú dejas los archivos ahí y el sistema hace el resto:

```
00_Bandeja/_entrada/<proyecto>/   ← 1. dejas aquí tus archivos (PDF, DOCX, audio, ipynb, .md…)
            │
            ▼  convertir.ps1
00_Bandeja/<proyecto>/            ← 2. sala de espera: notas en Markdown listas para archivar
00_Bandeja/_procesados/<proyecto>/← 3. los originales ya convertidos
00_Bandeja/_registro.md           ← 4. una línea por archivo
            │
            ▼  el agente clasifica
01_Proyectos/, 02_Cursos/, …      ← 5. destino final, enlazado desde el índice del proyecto
```

`scripts/convertir.ps1` recorre `_entrada/` y sus subcarpetas, y respeta la subcarpeta del proyecto en la salida:
- **Audios** (`.mp3 .wav .ogg .m4a .flac .aac`): los transcribe con Whisper, en local.
- **Notebooks** (`.ipynb`): los convierte con nbconvert.
- **Documentos** (PDF, DOCX, PPTX, XLSX, HTML…): los convierte con markitdown.
- **Markdown** (`.md`): los mueve tal cual, porque ya están listos.

A cada nota le agrega un encabezado YAML (`fuente`, `fecha`, `tipo`), si no lo tiene. Si la conversión falla
o deja una nota vacía, el original se queda en `_entrada/` y se marca como error.

### El registro
`00_Bandeja/_registro.md` es una tabla con una línea por archivo:

```
| fecha | archivo original | tipo | destino | estado |
|---|---|---|---|---|
| 2026-01-15 10:30 | mi-proyecto/apuntes.pdf | documento | 00_Bandeja/mi-proyecto/apuntes.md | pendiente |
```

El script escribe cada línea como `pendiente` (o `error`). Cuando la nota se archiva en su destino final,
esa misma línea se cambia a `ok` con la ruta definitiva.

## Estructura de la bóveda
```
<tu-boveda>/
├── 00_Bandeja/
│   ├── _entrada/        ← único lugar donde dejas archivos (una subcarpeta por proyecto)
│   ├── _procesados/     ← originales ya convertidos
│   └── _registro.md     ← registro de todo lo que entra
├── 01_Proyectos/        ← un proyecto por carpeta
├── 02_Cursos/           ← un curso por carpeta
├── 03_Areas/            ← temas continuos (deporte, finanzas…)
├── 04_Recursos/         ← material de referencia
├── 05_Archivo/          ← lo terminado
├── _sistema/            ← plantillas y bitácora
└── INICIO.md            ← mapa general: una línea por proyecto o curso
```

Cada proyecto tiene un índice `<slug>__indice.md` y un archivo por tema `<slug>__<tema>.md`.
Para enlazar, apunta siempre al archivo: `[[<slug>__indice|Nombre legible]]`. El índice también lleva
`aliases: [Nombre legible]`, pero en Obsidian los alias solo sirven para buscar y sugerir notas.
Las plantillas están en `templates/`.

## Requisitos
- [Obsidian](https://obsidian.md/): la bóveda es la memoria del sistema.
- [Claude Code](https://docs.claude.com/en/docs/claude-code/overview): el agente que lee, clasifica y trabaja sobre la bóveda.
- Python 3.10 o superior y [ffmpeg](https://ffmpeg.org/) (Whisper lo necesita para leer audio).

## Instalación (Windows)
1. Instala los requisitos.
2. Instala las dependencias de Python:
   ```powershell
   pip install openai-whisper nbconvert "markitdown[all]"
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

## Hoja de ruta
1. Memoria única: índices y enlaces entre temas.
2. Captura automática: la conversión se dispara sola al soltar un archivo.
3. Comandos y traspaso de contexto entre herramientas.
4. Celular (Syncthing), Calendar, Notion y notificaciones.
5. Voz, página web y finanzas personales.
