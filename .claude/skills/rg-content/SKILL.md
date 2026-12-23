---
name: rg-content
description: How to add or balance content in Space Spice (weapons, ship systems, player ships, enemies, behaviours, planets, stars, events, shop, hints, sounds) through the data in BD.lua, with every field explained, the text limits, how sectors and final bosses work, and the target balance numbers. Use when adding, changing or balancing any game content.
---

# Contenido y balance

**Cada nombre, `info` o texto nuevo necesita su traducción en `Scripts/Core/Spanish.lua`**, con los mismos límites de letras. Los nombres de las naves no se traducen.

Todo está en `Scripts/Core/BD.lua`. Añadir contenido es añadir datos; si hace falta un `if name == ...`, falta un campo.

Después: `node tools/sim/check.js` valida que los nombres existen y que los textos caben, y `node tools/sim/play.js balance` mide (skill `rg-testing`).

## Arma (`BD.WEAPONS`)

| Campo | Qué es |
|---|---|
| `energy` | Energía que gasta encendida: **1 o 2**. Un arma mejor no gasta más: **cuesta más dinero** (270-330 créditos las mejores). Solo Sun Lance, que es de un enemigo, gasta 3 |
| `ammoMax` | Munición máxima (≤ 9, por el display) |
| `load` | Segundos por munición |
| `damage`, `accuracy` | Daño y puntería (0-1) |
| `price` | Precio en la tienda |
| `icon` | Celda en `weaponIcons.png` (18×18). El número de energía va dibujado en el icono: `WEAPONS` en `build_ships.py` y `build_sprites.py`; `check.js rules` lo compara |
| `shot` | Aspecto: `bullet`, `neutron`, `laser`, `rocket`, `debris`, `shock`, `seeker`, `siphon`, `magma`, `rail`, `ion`, `cluster`, `acid`, `plasma`, `sun`. **También es la clave del sonido** en `BD.SFX` |
| `flight` | Segundos de vuelo |
| `info` | Hasta 3 líneas de 21 letras |
| `shots` | Opcional: proyectiles por disparo |
| `pierce` | Opcional: atraviesa el escudo |
| `partBonus` | Opcional: multiplica el daño a las partes |
| `homing` | Opcional: ignora la evasión |
| `leech` | Opcional: casco que recupera quien dispara con cada impacto |
| `burn` | Opcional: puntos de casco que quita después el fuego, uno cada `COMBAT.BURN` segundos |
| `shieldDamage` | Opcional: capas que quita al escudo |
| `jam` | Opcional: parte de la carga (0-1) que pierden las armas del objetivo |
| `stun` | Opcional: segundos en que el objetivo no carga |
| `weaken` | Opcional: segundos en que el objetivo recibe 1 más por golpe |
| `splash` | Opcional: daño a los demás enemigos |
| `windup` | Opcional: segundos de aviso antes de que un enemigo la dispare |
| `enemyOnly` | Opcional: ni se vende ni se encuentra (vale también para sistemas) |

Un aspecto nuevo se añade en `SHOTS` (`Battle.lua`) y con su sonido. La tienda la ofrece sola.

**Referencia:** daño medio por segundo y por energía = `daño total × accuracy / load / energy`, con `daño total = damage × shots + burn`. Magma Mortar 0,39; Turbo Bullet 0,35; Slow Launcher y Plasma Fork 0,31; Rail Needle y Gatling Storm 0,28; Debris Launcher 0,26; Laser Punch 0,23; Twin Seekers 0,22; Shock Coil 0,21; Cluster Bomb 0,19 (más la metralla); Blood Siphon y Acid Sprayer 0,18; Neutron Beam 0,12; Ion Lance 0,09. Las que rinden menos lo compensan con su efecto o porque caben más en las 3 ranuras.

## Sistema (`BD.SYSTEMS`)

`energy` (**1 a 3**, según lo que aporta), `price`, `icon` (celda en `systemIcons.png`), `info`, y lo que hace: `shield` (capas) con `charge` (segundos por capa), `evasion`, `repair`, `hullRepair` (segundos por punto de casco), `credits`, `accuracy`, `loading` (× tiempo de carga), `intercept` (segundos entre dos disparos que para en el aire), `drone` (un arma que dispara sola cada `every` segundos), `cloak` (cada `every` segundos, `time` sin recibir impactos), `armor` (daño que quita a cada golpe fuerte), `recycle` (probabilidad de no gastar munición), `jammer` (cada `every` segundos retrasa `jam` a todas las armas enemigas).

**La energía va dibujada en el icono.** Si la cambias, cambia también `SYSTEM_ENERGY` en `tools/build_ships.py` y rehaz las hojas; `check.js rules` compara las dos cosas.

Un efecto nuevo se lee con `system:Bonus("campo", valor_si_no)`, que ya tiene en cuenta si está encendido y entero. Hazlo en `Ship.lua` o `Combat.lua`.

## Nave del jugador (`BD.SHIPS` y `BD.PLAYER_SHIPS`)

- `hull` ≤ 50 con las mejoras puestas (`HULL_MAX`; la placa pinta en violeta lo que pasa de 25), `energy` ≤ 8, `evasion`, `repair`, `system`, `weapons` (≤ 3), `info` (≤ 26 letras).
- `index`: celda en `UISides.png` (caben 7: está llena) y número de cabina y de mapa. El hangar se desplaza, así que no limita el número de naves. Una nave nueva necesita dibujo de lado, de frente, cabina y mapa, y su entrada de jefe en `BD.ENEMIES`.
- `readout`: posición y ancho del texto del objetivo en su salpicadero.

## Enemigo (`BD.ENEMIES`)

- `sheet`: clave de `Assets`. `w`, `h`: tamaño del sprite.
- `hull`, `evasion`, `loadFactor` (más alto = carga más lento), `credits`, `points`.
- `core`: centro del casco. `weapons`: `{nombre, x, y}` con la boca del arma dentro del sprite. `system`: `{nombre, x, y}`. Esos puntos son **donde se apunta**: sepáralos unos 8 px.
- `boss = true`: se centra y lleva barra larga. Sus partes tienen × `BOSS_PARTS` de salud y se reparan a × `BOSS_REPAIR`: sin eso, romperle las armas lo dejaba inofensivo. Los normales miden 32 px y caben 3 a la vez.
- `final = true`: jefe final. Puede llevar `rage` (`below` de su casco, `load` más rápido) y `summon` (`name`, `every`, `max`): las naves que lanza caen con él.
- `behaviour`: clave de `BD.BEHAVIOURS`. `hold` es la munición que guarda antes de disparar; `aim`, el peso de cada parte tuya.

Para uno nuevo: hoja en `Img/Ships/`, celda en `grids.json`, línea en `Assets.lua` y entrada aquí.

## Planeta (dentro de `BD.STARS[n].columns`)

- **Siempre 4 columnas** (la placa tiene 4 LEDs) y de 1 a 3 planetas por columna.
- `kind`: `port`, `fight`, `signal` o `boss`. Uno nuevo necesita su letrero en `Planet.LABELS`.
- `name` ≤ 9 letras. `mini`: celda en `planetMiniIcons.png`. `art`: celda en `planets.png` (0-13). `y`: altura en el mapa (19, 32 y 45 si hay tres; 32 si hay uno).
- `threat` 0-3, `fights` (varias listas de enemigos, sale una al azar; hasta 3 enemigos, y deja hueco si un suceso trae `extra`; `"boss"` es el jefe), `events` (sale uno al azar), `trader = true` (tienda después).

## Suceso (`BD.EVENTS`)

- `text` + opciones ≤ 6 líneas de 28 letras. Dos opciones como norma.
- Cada opción tiene `outcomes` con `weight` y `text`, y los efectos: `credits`, `hull` (nunca mata: deja 1), `ammo`, `energy` (puntos de reactor), `tech` (puntos técnicos), `item` (`"weapon"` o `"system"`, uno al azar a la bodega), `extra` (enemigo que se suma; si ya hay 3, ocupa el lugar del último), `noFight`.
- Que ninguna opción sea siempre la mejor. Con `noFight` también se pierden los créditos del combate: eso ya la equilibra.

## Estrella (`BD.STARS`)

Son 9, en orden, en sectores de `BD.SECTOR` (3).

- `hull` y `load`: multiplican el casco y el tiempo de carga de sus enemigos. Es la curva de dificultad del viaje.
- `intro` y `outro`: textos al llegar y al ganar a su jefe. `icon`: celda en `starMiniIcons.png`.
- `final = true` en la última de cada sector: su jefe es uno de `BD.FINAL_BOSSES`, sin repetir en el viaje. En las demás, una de las naves que el jugador no eligió.
- `Run` reparte los jefes al empezar y hace el salto (`JUMP_REPAIR` de casco). No hay código por estrella.

Cambiar el número de estrellas afecta a la tira de LEDs (4) y al texto "1/9" del mapa: mira `Board.lua` y `Map.lua`.

## Mejoras (`BD.UPGRADES`)

`key`, `name`, `step` (lo que suma cada nivel), `unit` (`%` o puntos) e `info`. Hasta `UPGRADE_MAX` (5) niveles; el nivel *k* cuesta *k* puntos. Un viaje da unos 36 puntos y subirlo todo cuesta 75: hay que elegir. Una clave nueva se lee en `Ship.lua` con `Level(clave)`. En la pantalla caben 5.

## Tienda y bodega

`BD.SHOP.SELL` es la parte del precio que paga el comerciante; `BD.RUN.CARGO`, los huecos de bodega (8, los que caben en la pantalla).

## Sonidos

`BD.SFX.nombre = {"archivo.wav", volumen}`. Los efectos se sintetizan en `tools/make_sfx.py` y se suben con `tools\rgsync.cmd audio "mp3\sfx\*.wav" --folder Audio/Sfx`. Cada sample ocupa 4 bytes: por eso van en mono y a 11.025 Hz.

## Dificultad (`BD.DIFFICULTIES`)

Multiplica el casco de los enemigos (`hull`), su tiempo de carga (`load`, más bajo = más rápido) y los puntos. Easy 0,65 / 1,8; Normal 1 / 1; Hard 1,1 / 0,9. Se multiplican con los de la estrella.

## Objetivos de balance

**Manda el bot `normal`** (0,8 s de reacción, apunta con sentido): es el que mejor predijo lo que notó el usuario jugando. Con `beginner` como referencia, el juego salió demasiado fácil. Medido el 2026-12-23, viajes enteros de 9 estrellas:

| Jugador | Dificultad | Viajes ganados |
|---|---|---|
| `normal` | Normal | 74 % (por nave: 67, 67, 67, 67, 67, 100 y 83 %; 6 viajes cada una) |
| `expert` | Normal | 86 % |
| `novice` | Normal | 11 % |
| `novice` | Easy | 100 % (21 viajes) |
| `normal` | Hard | 39 % (28 viajes) |

La fila de `expert` es de antes de bajar la energía de las armas buenas.

Casco que pierde `normal` en Normal: 3 en un combate de la primera estrella (19 s), 9 con el primer jefe (37 s), 14 con el jefe 3, 15 con el 6 y 18 con el 9.

- **`normal` en Normal:** entre 60 y 75 %. **`novice` en Easy:** más del 90 %.
- **El primer combate** es de un solo enemigo y tiene que doler algo, sin matar.
- **El primer jefe** quita más o menos un tercio del casco.
- Cambia **un número cada vez** y vuelve a medir.
- Las palancas con más efecto: `hull` y `load` de la estrella, `loadFactor` y `hull` del enemigo, `BOSS_PARTS`, `ENEMY_REPAIR` y los créditos.
- Con 6 viajes por nave, 20 puntos de diferencia pueden ser azar. Compara el total, no una nave suelta.
