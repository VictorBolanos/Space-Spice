---
name: rg-board
description: Map of the physical board of Space Spice (every LED strip, LED, segment display, button, small screen, knob and debug keypad), what each one means in the game, and the rules to light them and to lay out the 192x64 screen. Use when touching LEDs, displays, buttons, the debug board, the HUD or the layout of any screen.
---

# La placa y la pantalla

`python tools/gadget_info.py` da la lista real de módulos, con placa, posición y cara. Solo lee.

## Regla principal

**`Board:Update` escribe todas las salidas en cada tick a partir del estado de la nave.** Ninguna pantalla toca un LED ni un display. Las pantallas solo usan:

- `Board:Light("z", color)` en `Draw()`: enciende un botón durante ese tick. Sin color, blanco.

**Los LEDs decorativos son fijos:** todos encendidos o todos apagados, según "Board lights" en las opciones (`Save.lights`). Nada de animaciones, destellos ni cambios según la situación: el usuario las rechazó. `check.js board` lo vigila.

Si algo nuevo tiene que verse en la placa, guárdalo en la nave o en el viaje y píntalo en `Board.lua`.

## Código de colores

| Color | Significado |
|---|---|
| Azul `C.on` | Funciona |
| Amarillo `C.off` | Apagado, disponible |
| Rojo `C.broken` | Dañado |
| Verde `C.good` | Avance o algo bueno |

## Salidas

| Módulo | LEDs | Qué muestra |
|---|---|---|
| `LedStrip0` | 8 | Energía: usada, libre, dañada |
| `LedStrip1` | 4 | Salud del sistema |
| `LedStrip2, 5, 6, 7, 8` | 5 cada una | Casco, 25 puntos en ese orden. Los que pasan de 25 se pintan en violeta encima |
| `LedStrip3` | 4 | Planeta |
| `LedStrip4` | 4 | Los 3 primeros, estrella dentro del sector (verde, amarillo o violeta según el sector); el 4.º, rojo si aquí hay jefe final |
| `LedStrip9, 10, 11` | 5 | Carga de las armas 1, 2 y 3, o su reparación |
| `Led0`, `Led1` | — | Junto a la energía y junto al sistema |
| `SegmentDisplay0` | 4 dígitos | Reloj. Los grupos son 1, 2, 4 y 5; el 3 son los dos puntos |
| `SegmentDisplay1, 2, 3` | 1 dígito | Munición o, si el arma se está reparando, los segundos que faltan |
| `SegmentDisplay4` | 4 dígitos | Créditos |
| Otros LEDs (`Led2-33`, `Led35`) | — | Decorativos (`DECORATION`), fijos |

- **Las tiras empiezan en 1.** Escribir fuera de rango es un error: usa el `Strip(strip, count, colorAt)` local de `Board.lua`.
- `Utils:Digits(display, digits, number, color)` limita el número a los dígitos que hay.
- El tamaño de la placa manda en el balance: casco ≤ 50 (dos capas de 25), energía ≤ 8, munición ≤ 9, salud del arma 5 y del sistema 4.

## Botones

| Nombre en `Input` | Módulo | Tecla |
|---|---|---|
| `z x c` | `LedButton0-2` | Z X C. C abre la bodega desde el mapa y la tienda, y cambia el idioma en el título |
| `options` / `pause` | `LedButton3` / `LedButton4` | Tab / Esc |
| `a s d` | `LedButton5-7` | A S D |
| `up right down left` | `LedButton8-11` | Flechas |
| `q w e` | `ScreenButton0-2` | Q W E |
| `g` | `ScreenButton4` | G |

`Knob0` es el volumen general; va de -100 a 100.

Las luces de A S D las lleva `Board` con el estado del arma. Las demás, cada pantalla.

## Iconos de Q W E y G

`DrawIcon` (`Board.lua`) pinta el aparato con uno de estos aspectos:

- **Funciona:** con sus colores. **Apagado:** con el tinte `C.dim`.
- **Roto o sin energía por el reactor:** oscuro, y el dibujo normal **sube desde abajo** según se recupera (`Utils:IconFill`), con los **segundos que faltan** encima. Los datos salen de `ship:Recovery(device)`: si cambias la reparación, cámbialo también ahí o la cuenta atrás mentirá.
- **Marco verde en G:** el dron antiaéreo está listo o el camuflaje te esconde.

## El lienzo

`VideoChip0` mide **192×226** y lo comparten todas las pantallas:

- `Screen0-2`: **los primeros 192×64**, tres paneles de 64×64. Entre los paneles hay marco físico: evita poner texto pequeño cruzando x = 64 o x = 128 si puede ir a otro sitio.
- Q, W, E, G y `Screen3`: 16×16 cada una, en su `Offset`. Léelo siempre del módulo; no lo escribas a mano.

## Medidas de las pantallas

- Letra: 4 px de ancho por carácter, 7 px por línea. En 192 px caben 48 caracteres.
- `Message`: 28 columnas con planeta y 37 sin él, hasta 7 líneas; con opciones, texto + opciones ≤ 6.
- `Options`: 7 filas cada 7 px, desde y = 8, y el aviso de guardado en y = 50. No cabe ninguna más.
- `Slots`: título y 3 ranuras de 14 px (dos líneas cada una).
- **El castellano es más largo que el inglés:** al colocar un texto, mira las capturas en los dos idiomas. `check.js lang` busca solapes.
- `Shop` y `Cargo`: rejilla de 17 px desde (20,7) y 21 columnas de información desde x = 103. En `Cargo`, la primera fila es lo montado (Q W E y G) y las otras dos, la bodega.
- `Upgrades`: 5 filas; no cabe ninguna más.
- `Hangar`: se ven 5 naves y se desplaza de lado.
- `Battle`: la ventana de la cabina va de y = 0 a 40 más o menos; las ayudas salen en y = 34 y el objetivo en el salpicadero (`readout` de cada nave).
- `Map`: el número de estrella (`1/9`) va arriba a la izquierda, junto a su icono. El mapa va de x = 25 a 116 y de y = 14 a 48; la ficha del planeta, a la derecha.

Tras cambiar una pantalla, saca capturas y míralas (skill `rg-testing`).

## Placa de debug

`Scripts/Debug/Debuger.lua`. `Keypad0.ButtonsDown[columna][fila]`, desde 1. La tabla de teclas está en `docs/AUDIT.md`, sección 5.4. Los `Lcd0-3` admiten 32 caracteres.

El juego tiene que funcionar sin esta placa: comprueba siempre que `gdt.Keypad0` existe.

## Libres

`Serial0` y `Wifi0` no se usan.
