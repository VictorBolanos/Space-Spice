---
name: rg-luau
description: Retro Gadgets Luau API reference, engine gotchas and code conventions for Space Spice (update loop, require paths, VideoChip, ROM sheets and samples, buttons, FlashMemory, AudioChip, screens). Use before writing or reviewing any Lua code in this project.
---

# Luau en Space Spice

## Estructura

- **Script raíz:** `GameController.lua`. Su cuerpo se ejecuta una vez; después el motor llama a `update()` en cada tick.
- **Módulos de la placa:** `gdt.<Modulo><N>`, por ejemplo `gdt.LedStrip0`. La lista completa sale de `python tools/gadget_info.py`.
- **`require("/Scripts/Core/BD.lua")`:** ruta absoluta desde la raíz del gadget, siempre literal. El resultado queda en caché.
- **Sin `require` circulares.** Las dependencias van en un sentido: `Core` ← `Game` ← `Screens` ← `GameController`. Si una pantalla necesita abrir otra, usa `Game:Go("nombre", ...)`.
- **Clases:** `Clase.__index = Clase` y `Clase:new(...)` con `setmetatable`.

## Añadir una pantalla

```lua
local Nueva = {music = "calm"}     -- calm, battle

function Nueva:Enter(data) self.time = 0 end      -- lo que se pasa a Game:Go("nueva", data)

function Nueva:Update(dt)                          -- lógica y botones
    self.time = self.time + dt
    if Input:Take("z") then Sound:Play("ok") Game:Go("map") end
end

function Nueva:Draw()                              -- solo dibujo, y las luces de los botones
    Utils:Space(self.time * 2)
    Utils:Text(10, 10, "Hello", C.on)
    Board:Light("z")
end

return Nueva
```

Regístrala en `Game.screens`, dentro de `GameController.lua`.

- **`Enter` tiene que rellenar todos los campos** que usan `Update` y `Draw`: la tabla es la misma cada vez que se entra.
- **`Draw` no cambia el estado del juego:** el modo de balance del simulador no lo ejecuta.
- A S D y G ya las atiende `Game:Power` antes que la pantalla. Tab también está cogida.

## Tiempo

- Todo en **segundos**, sumando `dt`. Nunca cuentes ticks ni des por hechos 60 fps.
- `dt` llega limitado a 0,1 y multiplicado por la velocidad de debug.
- **`sleep` está prohibido:** congela el gadget entero.
- Para parpadeos: `Game:Blink(veces_por_segundo)`.

## Tipos

- `vec2(x, y)`: `X` e `Y` son de solo lectura. No compares dos `vec2` para saber si algo está elegido: usa índices.
- `Color(r, g, b)`, de 0 a 255. **No funciona mientras se cargan los archivos.** Los colores del juego están en `BD.C` y se crean en el primer `update()`:
  - Bien: `local C = BD.C` arriba y `C.on` dentro de una función.
  - Mal: `local azul = BD.C.on` arriba (es `nil`), o una tabla de datos con colores ya leídos.
- Índices desde 1. Las celdas de una hoja, desde 0.

## Dibujo

El lienzo se borra y se pinta entero en cada tick; lo último queda encima. Usa `Utils` antes que el chip:

| Función | Notas |
|---|---|
| `Utils:Sprite(sheet, x, y, col, row, tint)` | `sheet` de `Assets`; celda desde 0 |
| `Utils:Text(x, y, text, tint)` | Esquina superior izquierda. 4 px por letra, 7 px por línea, `\n` baja de línea |
| `Utils:TextCenter`, `Utils:TextRight` | Una sola línea |
| `Utils:Wrap(text, cols)` | Parte por palabras. Está en caché: no le pases textos que cambian en cada tick |
| `Utils:Box(x1, y1, x2, y2, c)` | Las dos esquinas incluidas |
| `Utils:Bar(x, y, w, h, k, c)` | `k` de 0 a 1 |
| `Utils:Space(scroll)` | Fondo de estrellas |

Del chip se usan además `DrawLine`, `DrawRect`, `DrawCircle`, `FillCircle` y `SetPixel`, con `vec2` de números enteros.

## Botones

- `Input:Take("z")`: verdadero en el tick de la pulsación, y la consume.
- `Input:Horizontal()` y `Input:Vertical()`: -1, 0 o 1.
- `Input:Held("z")`: mantenido.
- Nombres: `z x c options pause a s d up right down left q w e g`.
- **No leas `gdt.LedButtonN.ButtonDown`**: sigue siendo verdadero para todo el que lo mire en ese tick, y una pulsación haría dos cosas.

## Sonido

- `Sound:Play("ok")`: clave de `BD.SFX`. El mismo efecto no se repite en menos de 0,06 s.
- La música sale sola del campo `music` de la pantalla (clave de `BD.MUSIC`), con fundido.
- El canal 0 es de la música.

## Guardado

- `Save:Slot(n)` y `Save:SetSlot(n, texto)` son las 3 partidas; `Save:Write()` escribe todo. Cada partida es un texto que hace `Run:Pack` y lee `Run:Restore(n)`.
- **La memoria convierte en número** un texto que lo parezca.
- Nada de metatablas: por eso `Ship` tiene `Export` e `Import`.
- Si cambia la forma de los datos, sube `BD.VERSION`.

## Convenciones

- Código, comentarios y textos en inglés, y solo ASCII (menos `Spanish.lua`).
- `Utils` traduce todo lo que dibuja: un texto fijo no necesita nada más que su línea en `Spanish.lua`. Con datos, `Lang:F("Star %s/%s", a, b)`; nunca `"Star " .. a`, que no se puede traducir. No compares textos traducidos ni guardes ninguno.
- Cada archivo empieza con `-- Nombre.lua - para qué sirve`.
- Métodos en `PascalCase`, campos y variables locales en `camelCase`, constantes en `MAYUSCULAS`.
- Todo `local`. La única global es `update`.
- Comenta el porqué, no el qué.
- **Ningún número de balance fuera de `BD.lua`.** Las posiciones de dibujo sí van en su pantalla.
