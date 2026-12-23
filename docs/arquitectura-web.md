# Agentics: arquitectura de la web

> Diseño inicial de la Fase 5. Todavía no hay código y puede cambiar.

Agentics es una web local con un asistente de voz como pantalla principal. Usa la bóveda de Obsidian como memoria y Claude Code como agente.
Todo corre en la computadora de cada persona.

```
Navegador (PC)          Celular (red privada)
        └───────┬───────────────┘
                ▼
     Servidor local (FastAPI)
     asistente · voz · captura · registros
        │              │              │
        ▼              ▼              ▼
   Claude Code      Bóveda         SQLite
        │          (Markdown)   (dinero, hábitos)
        ▼
  Google Calendar
```

## Piezas
| Pieza | Tecnología | Por qué |
|---|---|---|
| Servidor | Python y FastAPI | Reutiliza Whisper y los scripts del repo |
| Pantallas | React, TypeScript y Vite | Componentes reutilizables por apartado |
| Esfera | Three.js | Muestra si el asistente escucha, piensa o habla |
| Asistente | Claude Code instalado | Cada persona usa su propia instalación y su sesión |
| Registros | SQLite local | Sumas y gráficos sin gastar tokens |

## Uso cuidadoso de tokens
Cada frase toma el camino más barato que la resuelva:

| Nivel | Ejemplo | Quién responde |
|---|---|---|
| 0 | "¿Qué me toca hoy?" | La computadora, sin modelo |
| 1 | Consultas simples | Haiku |
| 2 | Preguntas sobre las notas | Sonnet |
| 3 | Trabajo largo | Se deriva a Claude Code |

## Privacidad
- Las finanzas se guardan y calculan en la computadora. Ese apartado no tiene conexión con el agente.
- Desde el celular solo se pueden anotar gastos, no verlos.
- El asistente pide confirmación antes de escribir notas o crear eventos.
- El repo solo lleva datos inventados de demostración.

## Orden de construcción
1. Panel del día con esfera sencilla y lectura en voz alta
2. Asistente por texto
3. Voz con conversación seguida
4. Esfera completa
5. Captura de fotos y audios
6. Finanzas
7. Hábitos y ejercicio
8. Acceso desde el celular
