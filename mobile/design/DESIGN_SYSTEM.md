# Dim Sum Express · Design system móvil

## Dirección artística

Dashboard móvil premium, sobrio y humano: superficies suaves, profundidad ambiental ligera, composición editorial y navegación cápsula. La referencia se adapta a asistencia; no se copian textos ni contenido financiero.

## Tokens

- Fondo oscuro: `#101B2B` con atmósfera `#172A3C` y luz `#35566C`
- Fondo claro: `#EEF5FB` con transición `#C9DCEB` y luz `#91ACCE`
- Superficie oscura: `#23394D` (transparencia variable)
- Superficie clara: `#F7FBFF` (transparencia variable)
- Superficie suave: `#172A3C`
- Primario corporativo: `#ED2442`
- Primario presionado: `#C91935`
- Primario suave: `#294861`
- Texto principal: `#EAF2FA`
- Texto secundario: `#9FB6C9`
- Éxito: `#2BD576`
- Error: `#FF6B7D`

Espaciado: 4, 8, 12, 16, 20, 24, 32, 40 y 48 dp. Radios: 14, 18, 22 y 28 dp.

## Componentes

- `AtmosphericBackground`: profundidad ambiental global, sin blur indiscriminado.
- `AppColors` y `buildAppTheme`: tokens únicos de color y tipografía.
- `BrandGlyph`: iconos SVG propios para navegación y acciones.
- `_NavigationDock`: navegación cápsula con cuatro destinos equilibrados.
- `_SurfaceCard`: superficies de contenido con borde y sombra discreta.

## Reglas

- La acción principal usa una superficie azul atmosférica; el rojo corporativo queda reservado para estados activos y semántica de marca.
- No usar gradientes saturados, neón ni sombras duras.
- No repetir logo ni subtítulos en cada vista.
- Una sola jerarquía activa en el menú inferior.
- Los registros reales deben mostrar tipo y hora; nunca datos ficticios.
- Toda vista debe respetar SafeArea y tamaños de pantalla de 360–430 dp.
- Las tarjetas interactivas no llevan flechas decorativas; toda su superficie comunica la acción mediante jerarquía, estado de pulsación y contenido.
- Las superficies de contenido usan `BackdropFilter` solo en regiones acotadas, con borde semitransparente y contraste accesible.
- No introducir colores rojos para estados informativos; reservarlos para error, marca o acciones destructivas.
- La navegación flotante debe extenderse sobre el fondo (`extendBody`) y reservar espacio inferior al contenido desplazable.
- No usar fuentes condensadas ni pesos 800 salvo una marca visual puntual; priorizar títulos 600 y texto 400–500.
- El tema se puede previsualizar sin mutar preferencias: `?theme=light`, `?theme=dark` o sin parámetro para `ThemeMode.system`.

## Movimiento

Microinteracciones de 120–180 ms, transiciones de 200–300 ms y curvas naturales. Respetar reducción de movimiento del sistema.

## Criterios de aceptación

La pantalla debe parecer un producto Dim Sum Express propio, no una plantilla Material. Debe conservar autenticación, API, permisos, rutas y modelos existentes.
