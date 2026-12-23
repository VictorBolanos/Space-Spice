---
name: rg-testing
description: How to check Space Spice without opening Retro Gadgets, with the headless simulator in tools/sim (regression checks, screenshots, balance measurements, custom experiments), what it cannot verify, and how to hand a change over for testing in the real game. Use after every code, data or sprite change, and when hunting a bug.
---

# Probar Space Spice

Necesita Node; no hay que instalar nada más. Ejecuta todo desde la carpeta del proyecto.

## Órdenes

| Orden | Qué hace | Tarda |
|---|---|---|
| `node tools/sim/check.js` | Todo, en paralelo. Tiene que acabar en `ALL OK` | 40 s |
| `node tools/sim/check.js rules` | Una parte: `rules`, `lang` (traducción, letras y solapes en los dos idiomas), `board`, `save` (las 3 ranuras), `shop`, `hold` (bodega y mejoras), `flow NAVE` (1-7), `monkey SEMILLA` | Segundos |
| `node tools/sim/play.js balance 6 2 normal` | Viajes por nave, dificultad en número (1 Easy, 2 Normal, 3 Hard) y jugador. Da victorias y, por jefe, el casco perdido | 60 s |
| `node tools/sim/play.js shots CARPETA NAVE SEMILLA` | Un viaje con una captura de cada pantalla | Segundos |

- Guarda las capturas **fuera del proyecto** (por ejemplo en `%TEMP%`) y ábrelas con Read. Que no haya errores no significa que se lea bien.
- La captura es el lienzo entero (192×226) a 4×: debajo de la pantalla grande están Q W E, G y `Screen3`.
- Las 7 naves tienen cabina y mapa distintos: si tocas `Battle` o `Map`, mira las siete.
- Un viaje tiene 9 estrellas: mide de 6 en 6 por nave y un solo jugador cada vez. Sin límites se va a varios minutos.
- La misma semilla da siempre la misma partida.

## Qué hay en `tools/sim/`

| Archivo | Qué es |
|---|---|
| `luajs.js` | Traduce el Lua del juego a JavaScript |
| `rg.js` | Imitación **estricta** del hardware |
| `bot.js` | Un jugador que solo pulsa botones: `beginner`, `novice`, `normal`, `expert`. **Para la dificultad manda `normal`** |
| `check.js`, `play.js` | Las órdenes de arriba |

Son errores: `Color()` al cargar, una celda fuera de la hoja, un LED o canal fuera de rango, un sample que no existe, un `require` circular, un bucle infinito.

## Un experimento

Guárdalo fuera del proyecto y ejecútalo desde su carpeta:

```js
const { createGadget } = require('C:/Users/Victor/Documents/Proyectos/RetroGadgets/Space Spice/tools/sim/rg.js');
const g = createGadget({ root: process.cwd(), seed: 5 });
g.step();                                   // un tick
g.press('z');                               // pulsa y suelta
g.wait(2);                                  // 2 segundos
console.log(g.get('require("/Scripts/Core/Game.lua").name'));
g.lua('require("/Scripts/Core/Game.lua").run.credits = 900');
console.log(g.board());                     // LEDs y displays en texto
g.shot(process.env.TEMP + '/x.png');        // captura
```

En `board()`: `B` azul, `Y` amarillo, `R` rojo, `G` verde, `.` apagado.

`createGadget({ root, seed, dry: true })` comprueba y cuenta los dibujos sin pintar píxeles: mucho más rápido, pero no sirve para capturas.

## Cuando añades algo

- **Una regla nueva:** su comprobación en `check.js rules`.
- **Una pantalla nueva:** que el bot sepa salir de ella (`bot.js`) y que `flow` la visite.
- **Un módulo o una función nueva del motor:** añádela a `rg.js` siendo estricto. Mira antes la documentación oficial (docs.retrogadgets.game) y no supongas.
- **Un fallo:** primero reprodúcelo aquí; después arréglalo.

## Lo que el simulador no puede decir

- Dónde cae exactamente el dibujo en las pantallas pequeñas.
- Cómo suena, y si el volumen es agradable.
- El brillo y el efecto de los LEDs.
- Los fps reales.
- Si el juego es divertido o demasiado difícil con las manos.

Si el juego real se comporta de otra forma que el simulador, **manda el juego**: corrige `rg.js` para que falle igual y luego el código.

## Entregar un cambio

1. `check.js` en `ALL OK`, y el balance o las capturas si tocan.
2. `tools\rgsync.cmd status` y `tools\rgsync.cmd push`.
3. Dile al usuario:
   - Que guarde el gadget en el archivo y lo vuelva a sacar.
   - Qué botones pulsar y qué debería ver.
   - Qué parte no se ha podido comprobar.
   - Las teclas de debug que ayudan: `►` salta de columna en el mapa, `◄` gana el combate, `▲` da créditos, `#` acelera ×4.
