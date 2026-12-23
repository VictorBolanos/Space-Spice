---
name: rg-sprites
description: Catalogue of every sprite sheet of Space Spice (cell size, what each cell is, who draws it), the rules for sheets in Retro Gadgets, where the original art is, and how to build derived sheets with tools/build_sprites.py. Use whenever a sprite, icon, planet, ship, background or sheet is added or changed.
---

# Sprites

## Reglas de las hojas

- El lienzo de una hoja es siempre de **256×64**, con un máximo de 256 colores y transparencia de sí o no.
- El tamaño de celda está en `grids.json`. **Apunta ahí la hoja nueva antes de subirla.** Si lo cambias, cambian los índices de todo lo que la dibuja.
- El código usa `Assets.nombre`, nunca la ruta. Una hoja nueva es: PNG en `Img/...`, celda en `grids.json` y línea en `Assets.lua`.
- La ruta va sin `/` inicial y con las mayúsculas exactas: `Img/Ships/FrontGC.png`.
- Los nombres de archivo no se repiten, aunque cambie la carpeta.

## Catálogo

Celdas como `columna,fila`, desde 0.

### `Img/GUI/`

| Hoja | Celda | `Assets` | Contenido |
|---|---|---|---|
| `font.png` | 5×8 | `font` | Latin-1: columna `b % 32`, fila `b / 32`. Además del ASCII, solo las letras del castellano |
| `title.png` | 181×28 | `title` | Logotipo |
| `bg0.png` | 192×64 | `space` | Fondo de estrellas; se repite en horizontal |
| `window.png` | 192×64 | `window` | Marco de mensajes, opciones y final |
| `shop.png` | 192×64 | — | Marco original de la tienda; base de los dos siguientes |
| `shopCargo.png` | 192×64 | `shop` | Tienda, con el aviso de la bodega; rejilla desde (20,7), cada 17 px |
| `cargo.png` | 192×64 | `cargo` | Bodega: 4×3 huecos. En las dos ventanas, los botones llevan signos (`>>` salir, `<<` volver, `==` bodega, `++` mejoras) y no palabras: valen para cualquier idioma |
| `shipSelector.png` | 192×64 | `hangar` | Marco del selector de nave |
| `cabin0-6.png` | 192×64 | `cabins[1-7]` | Cabina de cada nave, con la ventana transparente |
| `mapDevice0-6.png` | 192×64 | `maps[1-7]` | Mapa de cada nave, con el hueco x 25-116, y 14-48 transparente |
| `controlsMiniIcons.png` | 16×16 | `buttons` | Iconos de teclas. **Sin usar todavía** |
| `combatSelector.png` | 11×12 | `arrow` | `0,0` flecha del objetivo |
| `equipSelector.png` | 18×18 | `slot` | `0,0` marco de lo elegido en la tienda |
| `ReactorSystemEnergyBars.png` | 16×16 | `reactor` | Fila 3, columnas 0-4: reactor de vacío a lleno (`Screen3`) |
| `planetMiniIcons.png` | 10×10 | `planetMini` | `0,0` selector; desde `1,0`, planetas del mapa (`mini`) |
| `starMiniIcons.png` | 10×10 | `starMini` | Icono de la estrella (`icon`) |
| `itemIcons.png` | 16×16 | `items` | `0,0` reparación, `1,0` reactor, `2,0` vendido |

### `Img/Ships/`

| Hoja | Celda | Contenido |
|---|---|---|
| `UISides.png` | 32×32 | `0,0` marco de selección; `1-7,0` las siete naves de lado (fila llena) |
| `FrontGC, PS, RR, ES, SW, CD, BV, IF, AT.png` | 32×32 | Garbax Col, Poison Slave, Rust Raider, Ember Siege, Slate Warden, Cobalt Dart, Brass Volley, Ion Frigate y Acid Tanker |
| `FrontBM, VS, AP, CT, JP, CL, OW.png` | 96×34 | Las siete naves de frente (jefes) |
| `FrontVC.png` | 96×38 | Void Carrier (jefe final) |
| `FrontIC.png`, `FrontSD.png` | 128×38 | Iron Citadel y Solar Dreadnought (jefes finales) |

### `Img/Equipment/`

| Hoja | Celda | Contenido |
|---|---|---|
| `weaponIcons.png` | 18×18 | Fila 0: Turbo, Neutron, Laser, Slow, Debris, Shock, Seekers, Siphon, Magma, Rail; siguen Gatling, Ion, Cluster, Acid y Plasma (`icon` 10-14) |
| `systemIcons.png` | 16×16 | Fila 0: Shield, Nozzle, Repair Arm, Magnet, Overclocker, Flak, Targeting, Attack Drone; siguen Cloak, Nano Plating, Recycler y Jammer (`icon` 8-11). Todos llevan dibujada su energía |
| `weaponDisable.png` | 16×16 | `0,3`: tachado de aparato roto |

### `Img/Space/`

| Hoja | Celda | Contenido |
|---|---|---|
| `planets.png` | 32×32 | 14 planetas, 8 por fila (`art`): columna `art % 8`, fila `art / 8` |
| `ringed.png` | 70×34 | Dos planetas con anillo; el `0,0` sale en el título |
| `impacts.png` | 32×32 | Animaciones de 4 celdas: chispa `0,0`, explosión `4,0`, restos `0,1`, destello `4,1` |

Orden de `planets.png`: 0 bloodmoon, 1 machine, 2 toxic, 3 shattered, 4 moon, 5 dry hot, 6 lava, 7 dry venus, 8 exoplanet, 9 ice, 10 neptune, 11 ice (org), 12 purple venus, 13 strange.

`Img/Stickers/` son las pegatinas de la placa. El código no las usa.

## Arte original

- `art/gadget/`: las hojas tal como estaban en el gadget. **No se tocan.**
- `art/original/`: arte suelto (`backgrounds`, `equipment`, `planets`, `ships`, `tutorial`, `ui`). Mira aquí **antes de dibujar nada nuevo**: hay material sin usar.
- `art/concept/`: bocetos de naves.

`art/` no se sube al gadget.

## Hojas derivadas

`python tools/build_sprites.py` rehace, siempre desde `art/`: `planets`, `ringed`, `impacts`, `starMiniIcons`, `itemIcons`, `mapDevice0-2`, `weaponIcons` y las letras del castellano de `font`. **Un cambio a mano en esas hojas se pierde al ejecutarlo:** cambia el script.

- **Otro planeta:** añade el nombre a `PLANETS`, al final (caben 16).
- **Otro icono de tienda:** 16 líneas de 16 letras en `ICONS`, con los colores de `ICON_COLORS`.

`python tools/build_ships.py`, **siempre después del anterior**, dibuja lo que no existía en `art/`: Copper Titan, Jade Phantom, Cobalt Lancer y Onyx Warden (lado, frente, cabina y mapa), siete enemigos, los tres jefes finales, los iconos nuevos, el número de energía de los sistemas (`SYSTEM_ENERGY`) y las ventanas `shopCargo` y `cargo`. Para sustituir algo por arte hecho a mano, quita su llamada al final del archivo.

## Comprobar

1. `node tools/sim/check.js rules`: ninguna hoja falta.
2. Capturas con `play.js shots` y **míralas** (skill `rg-testing`).
3. `tools\rgsync.cmd status` y `push`.
4. En el juego, guardar el gadget en el archivo y volver a sacarlo.

## Estilo

- **Máquinas serias, nunca animales.** El usuario rechazó unas naves que parecían bichos. Placas planas, cortes rectos, cañones, toberas y cristales oscuros. Evita dos luces simétricas (parecen ojos), patas, pinzas, aletas y siluetas redondas con "cara". Mira siempre el resultado ampliado, junto a las naves originales.
- Pantalla muy pequeña: prueba a tamaño real, no ampliado.
- Contorno oscuro y pocos colores; sin suavizado ni semitransparencias.
- Los enemigos vuelan sobre un planeta y estrellas: necesitan un borde que contraste.
- Un aparato apagado se pinta con el mismo sprite y el tinte `C.dim`; no hace falta otra celda.
