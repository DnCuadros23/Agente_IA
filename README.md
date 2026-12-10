# Agente_IA

Sistema personal de "segundo cerebro". Una bóveda de **Obsidian** funciona como memoria única,
y un conjunto de scripts captura, convierte y organiza la información automáticamente.

> Estado: en construcción (Fase 0). La bóveda con tus notas es tuya y local: este repo solo tiene el código.

## Qué hace hoy
- `scripts/convertir.ps1`: convierte a Markdown lo que sueltes en la Bandeja de tu bóveda.
  - Audios (`.mp3 .wav .ogg .m4a .flac .aac`): los transcribe con Whisper, en local.
  - Notebooks (`.ipynb`): los convierte con nbconvert.
  - Documentos (PDF, DOCX, PPTX, XLSX, HTML…): los convierte con markitdown.
  - Agrega a cada nota un encabezado YAML (`fuente`, `fecha`, `tipo`), mueve el original a
    `_entrada/procesados/` y deja un log en `_sistema/logs/`.

## Estructura de la bóveda
```
<tu-boveda>/
├── 00_Bandeja/          ← lo que entra, ya convertido
│   └── _entrada/        ← aquí sueltas los archivos
│       └── procesados/
├── 01_Proyectos/
├── 02_Cursos/
├── 03_Areas/
├── 04_Recursos/
├── 05_Archivo/
├── _sistema/            ← plantillas, logs y bitácora
└── INICIO.md            ← mapa general
```
Las plantillas de notas e índices están en `templates/`.

## Requisitos
- [Obsidian](https://obsidian.md/): la bóveda es la memoria del sistema.
- [Claude Code](https://docs.claude.com/en/docs/claude-code/overview): el agente que lee, clasifica y trabaja sobre la bóveda.
- Python 3.10 o superior y [ffmpeg](https://ffmpeg.org/) (Whisper lo necesita para leer audio).

## Instalación (Windows)
1. Instala los requisitos.
2. Instala las dependencias:
   ```powershell
   pip install openai-whisper nbconvert "markitdown[all]"
   ```
3. Crea la estructura de carpetas de arriba en tu bóveda de Obsidian.
4. Indica dónde está tu bóveda (si no lo haces, se usa `~\Desktop\Memoria_Agente_IA`):
   ```powershell
   [Environment]::SetEnvironmentVariable("AGENTE_IA_BOVEDA", "C:\ruta\a\tu\boveda", "User")
   ```

## Uso
Suelta tus archivos en `00_Bandeja/_entrada/` y ejecuta:
```powershell
.\scripts\convertir.ps1
```
También puedes pasar la bóveda a mano: `.\scripts\convertir.ps1 -Boveda "C:\otra\boveda"`.

## Hoja de ruta
1. Memoria única: índices y enlaces entre temas.
2. Captura automática: la conversión se dispara sola al soltar un archivo.
3. Comandos y traspaso de contexto entre herramientas.
4. Celular (Syncthing), Calendar, Notion y notificaciones.
5. Voz, página web y finanzas personales.
