# Guía visual móvil — Dim Sum Express

- Mantener Flutter 3.50.1/Dart 3.14 y la arquitectura existente.
- Consumir los tokens de `lib/core/ui/app_theme.dart`; no introducir hexadecimales nuevos en pantallas salvo una razón semántica documentada.
- Usar `AtmosphericBackground` y `_SurfaceCard`/sus equivalentes para profundidad; evitar contenedores opacos repetitivos.
- La navegación debe ser una cápsula flotante, centrada, accesible y separada del borde inferior.
- No usar flechas, chevrons ni iconos dentro de círculos como decoración.
- El rojo corporativo es un acento, no el fondo principal de una tarjeta.
- Validar temas con `?theme=light`, `?theme=dark` y `ThemeMode.system` antes de entregar.
- Preservar APIs, sesión, QR, filtros, avatar, contraseña y datos reales.
