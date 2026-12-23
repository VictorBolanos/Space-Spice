# CLAUDE.md — Space Spice

Maquinita retro tipo **FTL** para **Retro Gadgets**, en **Luau**. Se elige una de 7 naves y se recorren **9 estrellas** de 4 planetas (tienda, mapa con rutas, sucesos, combate en tiempo real). Cada estrella acaba en un jefe; la 3, la 6 y la 9, en uno de los 3 **jefes finales**, en orden al azar.

El código y los comentarios van en **inglés**; la documentación y el chat, en **castellano**. El juego se puede poner en inglés o en castellano: los textos se escriben en inglés y su traducción va en `Spanish.lua`.

El informe completo (hardware, fallos del código original, balance y hoja de ruta) está en `docs/AUDIT.md`. No hace falta leerlo para tocar código.

## Reglas de trabajo

- **No hagas commit, push ni PR** sin el OK explícito del usuario en la conversación. El repositorio es `VictorBolanos/Space-Spice`, rama `main`. Las copias `.rgadget` no se suben: pasan de 100 MB.
- **Después de cada cambio de código:** `node tools/sim/check.js` (unos 40 s) tiene que acabar en `ALL OK`. Si cambia el balance, también `node tools/sim/play.js balance` (ver la skill `rg-testing`: hazlo por partes, un viaje es largo). Si cambia algo que se ve, saca capturas y míralas. Ver la skill `rg-testing`.
- **El simulador no es el juego.** Al entregar, di qué botones pulsar y qué debería verse, y qué parte solo se puede comprobar en Retro Gadgets.
- **El balance y los textos van en `BD.lua`.** Ningún otro archivo tiene números de balance ni lógica que dependa de un nombre (`if name == ...`).
- **Todo texto nuevo necesita su línea en `Scripts/Core/Spanish.lua`** (clave: el texto inglés exacto). Los textos con datos pasan por `Lang:F("Price %sc", 80)`. `check.js lang` avisa si falta alguno o no cabe.
- **Los sprites originales no se pisan:** están en `art/`. Las hojas derivadas se rehacen con `tools/build_sprites.py` y `tools/build_ships.py`.
- **Las naves son máquinas serias, nunca animales:** ni patas, ni ojos, ni bocas, ni nombres de bicho.
- **Las luces decorativas no se mueven ni parpadean:** o todas encendidas o todas apagadas.
- `docs/original-code/` es el código de antes, solo como referencia histórica.

## Archivos

| Archivo | Rol |
|---|---|
| `GameController.lua` | Script raíz: registra las pantallas y lleva el bucle |
| `Scripts/Core/BD.lua` | **Todos los datos**: colores, reglas, armas, sistemas, naves, enemigos, estrellas, sucesos, tienda, sonidos, ayudas |
| `Scripts/Core/Game.lua` | Estado compartido (`run`, `battle`, `screen`, `clock`), cambio de pantalla, opciones y botones de energía |
| `Scripts/Core/Input.lua` | Botones por nombre; `Take()` consume la pulsación |
| `Scripts/Core/Board.lua` | Todas las salidas que no son la pantalla grande |
| `Scripts/Core/Utils.lua` | Texto, cajas, barras, sprites y displays |
| `Scripts/Core/Assets.lua` | Nombre corto de cada hoja |
| `Scripts/Core/Sound.lua` | Música con fundidos y efectos |
| `Scripts/Core/Lang.lua` | Idioma: `T` (texto), `F` (texto con datos), `Upper` |
| `Scripts/Core/Spanish.lua` | Diccionario inglés → castellano |
| `Scripts/Core/Save.lua` | FlashMemory: récord, opciones, idioma y 3 viajes |
| `Scripts/Game/Combat.lua` | Reglas del combate. No dibuja ni suena: deja sucesos en `events` |
| `Scripts/Game/Ship.lua`, `Weapon.lua`, `ShipSystem.lua` | Nave (jugador y enemigos), energía, daño y reparación |
| `Scripts/Game/Run.lua`, `Star.lua`, `Planet.lua` | El viaje (jefes, puntos técnicos, salto de estrella), la estrella y sus paradas |
| `Scripts/Screens/*.lua` | `Title, Slots, Hangar, Message, Map, Battle, Shop, Cargo, Upgrades, Ending, Options` |
| `Scripts/Debug/Debuger.lua` | Teclado y LCD de la placa de debug (opcional) |
| `grids.json` | Tamaño de celda de cada hoja |
| `tools/` | `rgsync.cmd`, `gadget_info.py`, `build_sprites.py`, `build_ships.py`, `make_sfx.py`, `sim/` |
| `art/`, `mp3/`, `backups/`, `docs/` | No van al gadget |
| `README.md`, `README.es.md` | Portada del repositorio, en inglés y castellano: cambia siempre los dos. Llevan las tablas de armas, sistemas y naves; si cambia `BD.lua`, ponlas al día. Imágenes en `docs/media/` |

## Cómo funciona

**Bucle** (`update()`): `Input:Read` → `Debuger:Update` → `Tick` (× velocidad de debug) → `Clear` → `screen:Draw` → `Board:Update` → `Debuger:Draw` → `Sound`.

**Pantallas.** Cada una es una tabla con `Enter(...)`, `Update(dt)`, `Draw()` y, si quiere, `music`. Se cambia con `Game:Go("map", ...)`, que también descarta las pulsaciones pendientes. Se llaman por nombre para no tener `require` circulares.

**Flujo:** `title → slots → hangar → message → shop → map → (message) → battle → message → shop o map → … → jefe → siguiente estrella → … → ending → title`. Desde `shop` y `map`, C abre `cargo` (bodega) y otra C, `upgrades`; X vuelve. Las opciones (Tab) se abren encima de cualquiera y la paran.

**Botones.** `Input:Take("z")` es verdadero una vez y nadie más ve esa pulsación. En `Draw()`, cada pantalla enciende los botones que sirven con `Board:Light("z")`; los demás se apagan solos.

**Inventario.** La nave lleva 3 armas y 1 sistema montados y 8 huecos de bodega (`ship.cargo`, objetos `{kind, name}`). Lo comprado o encontrado va a un hueco libre o a la bodega: nunca sustituye nada. Se vende solo con un comerciante delante.

**Mejoras.** Cada combate da puntos técnicos (`run.tech`) que se gastan en 5 mejoras (`BD.UPGRADES`). El código las lee con `ship:Level(clave)`.

**Dificultad.** Se elige en el hangar, después de la nave: `BD.DIFFICULTIES` multiplica el casco y la carga de los enemigos y los puntos, además del factor de cada estrella (`hull`, `load`).

**Guardado.** Hay 3 ranuras (`slot1-3`). Un viaje pertenece a la suya (`run.slot`) y `Run:Store()` guarda ahí, solo, al entrar en la tienda y en cada parada. Cada viaje se guarda como un texto (`Run:Pack`), para que los tres quepan en 4.096 bytes. Si cambia la forma de los datos guardados, sube `BD.VERSION`: los guardados de otra versión se ignoran.

## Controles

| Tecla | Función |
|---|---|
| Z | Aceptar; en combate, disparar todo lo cargado (mantenida, sigue disparando) |
| X | Volver, tienda; en el título, seguir el último viaje |
| C | Bodega y mejoras (mapa y tienda); en combate, siguiente objetivo; en el título, idioma; en las ranuras, borrar (dos veces) |
| Flechas | Menús (en el hangar desplazan las naves) y puntería |
| Q W E | Disparar cada arma; en la bodega, montar en ese hueco |
| A S D / G | Encender o apagar armas / sistema |
| Tab / Esc | Opciones / pausa táctica |

## Trampas conocidas

- **`Color()` solo funciona con el motor en marcha.** Los colores se crean en `BD:InitColors()`, en el primer `update()`. Dentro de una función usa `C.on`; no copies un color a una variable al cargar el archivo, porque será `nil`.
- **El lienzo mide 192×226**, pero las tres pantallas grandes son solo los primeros 192×64. Q W E, G y `Screen3` están más abajo, en su `Offset`.
- **Pedir a la ROM un sample que no existe** puede dar error: siempre con `pcall` (`Sound.lua`).
- **FlashMemory convierte en número** los textos que lo parecen. No guardes ninguno.
- **Nada de `sleep`**: para el gadget entero. Usa tiempos con `dt`.
- **Solo ASCII** en el código, menos en `Spanish.lua`. La fuente solo tiene las tildes, la ñ, `¿` y `¡` del castellano. `Lang` convierte cada una en un solo byte, para que `#texto` siga siendo el ancho.
- **Los tiempos son segundos**, multiplicados por `dt`. `dt` está limitado a 0,1.

## Subir al gadget (`rgsync`)

Desde la carpeta del proyecto:

- `tools\rgsync.cmd status` — qué ha cambiado.
- `tools\rgsync.cmd push` — sube código y sprites. Deja una copia del gadget en `.rgsync/backups/` (las 3 últimas).
- `tools\rgsync.cmd audio "mp3\sfx\*.wav" --folder Audio/Sfx` — sube los efectos.
- `tools\rgsync.cmd` (doble clic) — sincroniza solo mientras esté abierto.

**Para cargar los cambios en el juego:** guarda el gadget en el archivo y vuelve a sacarlo. Ojo: guardarlo **escribe** el gadget; si tenías cambios hechos dentro del juego, `status` los marcará.

- Los nombres de archivo no se pueden repetir, aunque estén en carpetas distintas.
- Si mueves un archivo, cambia sus `require` y `Assets.lua`.
- `rgsync` no borra nada del gadget.
- El gadget de antes de la reforma está en `backups/138D5B13-original-before-rework.rgadget`, solo en este equipo.

## Skills

| Skill | Cuándo |
|---|---|
| `rg-luau` | Antes de escribir Lua: API del motor y convenciones |
| `rg-board` | Tocar LEDs, displays, botones o cualquier pantalla |
| `rg-content` | Añadir o equilibrar armas, enemigos, sucesos, planetas o estrellas |
| `rg-sprites` | Hojas, celdas y arte |
| `rg-testing` | Comprobar, sacar capturas y medir el balance |
