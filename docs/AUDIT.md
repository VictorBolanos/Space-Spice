# Auditoría de Space Spice

Fecha: 2026-12-23. Gadget `138D5B13` ("Space Spice (DEV)").

Cubre qué tiene el gadget, cómo estaba el código, qué se ha hecho hasta tener el viaje completo, qué se ha comprobado y qué falta. Para trabajar en el proyecto, empieza por `CLAUDE.md`; esto es el informe.

## 1. Resumen

- **La máquina estaba casi terminada y el juego casi sin empezar.** La placa, los sprites y la música eran de un juego acabado. El código solo llegaba a elegir nave y leer un mensaje: mapa, combate y tienda eran bloques `if` vacíos.
- **Ahora se juega un viaje entero de 9 estrellas**: título, selección de nave, tienda, mapa con rutas, sucesos con decisiones, combate en tiempo real, jefe, final, puntuación, guardado y opciones.
- **Todos los controles y todas las salidas de la placa principal tienen función**, salvo el puerto serie y el wifi.
- **Segunda ronda (mismo día), tras probarlo en el juego:** era demasiado difícil y las luces en movimiento molestaban. Se ha reequilibrado, las luces son fijas y hay 2 naves, 5 armas, 4 sistemas y 2 enemigos más ([sección 5.5](#55-segunda-ronda)).
- **Tercera ronda, tras volver a probarlo:** era demasiado fácil y corto. Hay 9 estrellas, 3 jefes finales, 7 naves, bodega, venta, mejoras y más armas y sistemas ([sección 5.6](#56-tercera-ronda)).
- **La tercera ronda está probada en un simulador, no en el juego real.** Lo que solo se puede ver en Retro Gadgets está en la [sección 7](#7-qué-falta-por-comprobar-en-el-juego).

## 2. Hardware

La lista completa, con posiciones, sale de `python tools/gadget_info.py`.

### 2.1 Entradas

| Módulo | Tecla | Antes | Ahora |
|---|---|---|---|
| `LedButton0` | Z | Aceptar | Aceptar; en combate, disparar todo lo cargado |
| `LedButton1` | X | Sin uso | Volver, continuar partida, ir a la tienda o salir de ella |
| `LedButton2` | C | Sin uso | Siguiente objetivo; en el mapa y la tienda, bodega y mejoras |
| `LedButton3` | Tab | Sin uso | Opciones (paran el juego) |
| `LedButton4` | Esc | Sin uso | Pausa táctica: se puede apuntar y repartir energía |
| `LedButton5/6/7` | A S D | Armas ON/OFF | Igual, con límite de energía |
| `LedButton8/9/10/11` | Flechas | Solo elegir nave | Menús, mapa, tienda y puntería |
| `ScreenButton0/1/2` | Q W E | Mostraban el icono | Disparar cada arma; en la bodega, montar el arma en ese hueco |
| `ScreenButton4` | G | Sistema ON/OFF | Igual, con límite de energía |
| `Knob0` | — | Sin uso | Volumen general |
| `Keypad0` 4×4 | placa de debug | 8 teclas de daño y reparación | 16 teclas (sección 5.4) |

### 2.2 Salidas

| Módulo | Qué muestra ahora | Antes |
|---|---|---|
| `Screen0/1/2` | Un lienzo de 192×64 | Igual |
| `Screen3` 16×16 | Celda del reactor | Sin uso |
| `LedStrip0` (8) | Energía: azul usada, amarilla libre, roja dañada | Se calculaba y no se pintaba |
| `LedStrip1` (4) | Salud y estado del sistema | Se calculaba y no se pintaba |
| `LedStrip2/5/6/7/8` (5×5) | Casco, 25 puntos y una segunda capa violeta hasta 50; parpadea en alarma | Casco |
| `LedStrip3`, `LedStrip4` (4 y 4) | Planeta y estrella dentro del sector; el último LED, rojo si hay jefe final | Se encendían y no se apagaban |
| `LedStrip9/10/11` (5) | Carga de cada arma, o su reparación | Salud del arma |
| `SegmentDisplay0` | Tiempo del viaje | Reloj |
| `SegmentDisplay1/2/3` | Munición de cada arma | Munición |
| `SegmentDisplay4` (4 dígitos) | Créditos | Créditos |
| `Led0`, `Led1` | Resumen de la energía y del sistema | Sin uso |
| LEDs decorativos | Fijos: todos encendidos o todos apagados (opciones) | Fijos |
| Luces de los botones | Solo se encienden los que sirven en ese momento | Solo A S D |
| `Lcd0-3` (debug) | Pantalla y fps, nave, objetivo, última tecla | Sin uso |
| `Speaker0/1`, `AudioChip0` | Música con fundidos y 29 efectos | Intro y música |
| `FlashMemory0` | Partida, récord y opciones | Sin uso |

El `VideoChip0` es único: su lienzo mide 192×226 y **incluye también** los botones-pantalla y `Screen3`, cada uno en su `Offset`.

**Sin uso todavía:** `Serial0`, `Wifi0` y los chips que no son del juego (`MultitoolChip`, `RealityChip`, `SecurityChip`).

## 3. Recursos gráficos y sonido

- **28 hojas originales.** El código usaba una parte pequeña: solo la primera cabina y ninguna nave enemiga. Ahora se usan todas menos tres: `controlsMiniIcons` (iconos de teclas, disponible para ayudas) y las dos de pegatinas (`Img/Stickers`), que se ponen a mano en la placa.
- **5 hojas nuevas**, montadas con tu propio arte por `tools/build_sprites.py`: `planets`, `ringed`, `impacts`, `starMiniIcons`, `itemIcons`.
- **4 hojas retocadas:** `mapDevice0-2` (se quita el dibujo de relleno para pintar el mapa encima) y `weaponIcons` (icono del Debris Launcher, que no existía). Los originales están en `art/gadget/`.
- **Celda mal puesta:** `FrontAP.png` estaba a 16×16 en el gadget; la nave mide 96×34.
- **Música:** 8 samples, 131 MB de los 135 MB del gadget. `gameTheme.mp3` son 85 MB y `theme.mp3` 42 MB, en estéreo. **No los he tocado** (sección 8).
- **8 hojas dibujadas** por `tools/build_ships.py` para las naves y enemigos nuevos, y los iconos que faltaban. Son provisionales en el sentido de que se pueden cambiar por arte tuyo.
- **24 efectos nuevos**, sintetizados por `tools/make_sfx.py`: 0,3 MB en total.

## 4. Fallos del código original

El código está intacto en `docs/original-code/`.

### 4.1 Rompían el juego

1. **Sin combate, mapa ni tienda.** Las fases 2, 3 y 4 de `update()` estaban vacías. Tras el mensaje de introducción no pasaba nada más.
2. **Los enemigos no se podían crear.** En `Ship:GenerateShip`, `elseif(isPlayer ~= false)` está al revés: con `isPlayer = false` no entra nunca.
3. **Y si se crearan, saldrían mal.** `Ship:new("Garbax Col", 5, 3, weapons)` pasa las armas en el sitio del sistema.
4. **Avil Predator salía sin arma.** Pide "Debris Launcher", que no está en `Weapon:GenerateWeapon`, y recibe `nil`.
5. **G sin nave da error.** Se lee `playerShip["system"]` fuera de la comprobación `playerShip ~= nil`.
6. **El teclado de debug se salía de rango.** Restaba o sumaba sin límites y acababa escribiendo en un LED que no existe.

### 4.2 Daban datos falsos

7. **La energía de las armas solo contaba con el sistema encendido** (`usedShipEnergy` se asigna dentro de ese `if`).
8. **No había límite de energía:** se podía encender todo siempre, y con eso desaparecía la decisión central del juego.
9. **Las tiras de energía y del sistema nunca se pintaban.** El cálculo acababa en un comentario.
10. **LEDs que no se apagaban** al bajar el planeta, la estrella o la carga.
11. **El rojo del sistema roto no se alcanzaba** por el orden de las condiciones.
12. **`DrawDigits` escribía 4 dígitos en displays de 1** y solo coloreaba el primero.
13. **`Star:GeneratePlanets` llenaba siempre `planets[1]`**, así que solo había un planeta. Además era una función global.
14. **Las teclas de debug de las armas llamaban a las funciones de la nave.**
15. **Los minutos del reloj no volvían a cero.**

### 4.3 Estructura

16. **Una Z hacía dos cosas:** elegir la nave también cerraba la introducción.
17. **Funciones globales definidas dentro de otras** (`ButtonEventController`), que se creaban en cada tick.
18. **`sleep` al arrancar**, que congela la CPU.
19. **El selector tenía 5 huecos y 3 naves:** los otros 2 se podían elegir y no había nada.
20. **Lógica por nombre** (`if name == "Blue Marbel"`) en vez de datos.

## 5. Qué hay ahora

### 5.1 Código

27 archivos y unas 4.100 líneas. Tres reglas lo sostienen:

- **El balance y los textos del juego están solo en `BD.lua`.** Añadir un arma, un enemigo o un planeta es añadir datos.
- **Reglas y dibujo separados.** `Combat` calcula y deja sucesos; `Battle` los convierte en imagen y sonido.
- **La placa se escribe entera en cada tick** a partir del estado (`Board.lua`), así que no quedan luces viejas.

### 5.2 La primera estrella: Rust Belt

| Columna | Opciones (se elige una) |
|---|---|
| 1 | **Old Port**: tienda, sin combate |
| 2 | **Bloodmoon** (un Garbax), **Scrapyard** o **Ice Relay** (suceso y un enemigo) |
| 3 | **Toxica** (dos enemigos), **Mecha-9** (suceso) o **Emberfall** (Ember Siege, o un Garbax y un Raider) |
| 4 | **Jump Gate**: el jefe, una de las naves que no elegiste |

Los enemigos y el suceso de cada planeta salen al azar entre varios. Después de las columnas 2 y 3 siempre hay tienda.

Respeta el diseño que se intuía: 4 planetas por estrella, el primero de cada una para reparar y comprar, y combate tipo FTL.

### 5.3 Combate

- **Energía.** El reactor da puntos y cada arma o sistema encendido gasta los suyos. No llega para todo.
- **Puntería por partes.** Casco, armas o sistema del enemigo. Romper una parte la deja fuera de servicio un rato y quita 2 de casco.
- **Todo se repara solo**, también al enemigo, algo más despacio; los jefes, algo más deprisa.
- **El reactor dañado apaga aparatos** hasta que lo que queda encendido cabe.
- **Estados:** fuego (quita casco poco a poco) e interferencias (retrasan la carga).
- **Tres conductas enemigas:** pirata (al casco), saboteador (a las armas) y andanada (guarda munición y la suelta de golpe).

### 5.4 Placa de debug

| | 1 | 2 | 3 | 4 |
|---|---|---|---|---|
| **Fila 1** | `1` −1 casco | `2` −1 reactor | `3` −1 sistema | `4` −1 arma 1 |
| **Fila 2** | `A` +1 casco | `B` reactor | `C` sistema | `D` arma 1 |
| **Fila 3** | `◄` mata enemigos | `▲` +100 créditos y 1 punto técnico | `►` siguiente columna o estrella (en el mapa) | `▼` rompe las armas enemigas |
| **Fila 4** | `■` modo dios | `○` munición llena | `✱` **borra el guardado y el récord** | `#` velocidad ×4 |

El juego funciona igual si quitas esta placa.

### 5.5 Segunda ronda

**Por qué era tan difícil.** El balance se midió con bots que reaccionan más deprisa que una persona. Ahora hay un bot torpe (2,6 s de reacción, un arma cada vez) y el juego se ajusta con él.

| Antes | Ahora |
|---|---|
| Primer combate: dos Garbax | Un solo enemigo |
| Las armas y el sistema empezaban apagados y sin munición | Empiezan encendidos y con 2 de munición |
| Había que pulsar para cada disparo | Con Z mantenida se dispara solo |
| Una sola dificultad | Easy, Normal y Hard |
| Tienda en dos momentos | También después del primer combate |

**Contenido nuevo**

- **Naves:** Copper Titan (lenta, con mortero de fuego y un dron que para disparos) y Jade Phantom (casco fino, misiles que no se esquivan y carga rápida).
- **Armas:** Shock Coil, Twin Seekers, Blood Siphon, Magma Mortar y Rail Needle.
- **Sistemas:** Overclocker, Flak Drone, Targeting Array y Attack Drone.
- **Enemigos:** Rust Raider y Ember Siege. **Sucesos:** 4 más.

**Fallos encontrados y arreglados**

- La tienda descartaba armas caras al buscar una barata para el primer hueco; a veces faltaban artículos y podía dar error.
- El texto de puntería ("Garbax hull 81%") parecía la vida del enemigo; ahora dice "81% to hit hull".
- En las opciones, "Back" se salía de la ventana.

### 5.6 Tercera ronda

**Por qué era tan fácil.** El balance seguía a un bot más torpe que el usuario. Además, romper las armas de un jefe lo dejaba sin hacer nada. Ahora la referencia es el bot `normal`, y las partes de los jefes aguantan más y se reparan antes.

| Antes | Ahora |
|---|---|
| Comprar un sistema borraba el viejo | Bodega de 8 huecos: cambiar, guardar y vender |
| No se podía vender | Los comerciantes pagan la mitad del precio |
| Todos los sistemas gastaban 1 de energía | De 1 a 3, dibujado en el icono |
| No se sabía cuánto tardaba una reparación | El icono se rellena de abajo arriba, con los segundos encima |
| Una estrella | 9 estrellas en 3 sectores |
| Un tipo de jefe | 6 jefes normales y 3 jefes finales por viaje, los finales en orden al azar |
| 5 naves | 7, con desplazamiento lateral en el hangar |
| — | 5 mejoras de 5 niveles, con puntos técnicos |

**Contenido nuevo**

- **Naves:** Cobalt Lancer (francotiradora, atraviesa escudos) y Onyx Warden (ácido, ráfagas y un dron).
- **Armas:** Gatling Storm, Ion Lance, Cluster Bomb, Acid Sprayer y Plasma Fork. Hay 15.
- **Sistemas:** Cloak Field, Nano Plating, Ammo Recycler y Signal Jammer. Hay 12.
- **Enemigos:** Slate Warden, Cobalt Dart, Brass Volley, Ion Frigate y Acid Tanker. Hay 9, y 12 sucesos.
- **Jefes finales:** Iron Citadel (escudo de 4 capas), Void Carrier (lanza cazas) y Solar Dreadnought (un cañón que avisa 3 s antes de disparar).

**Fallo encontrado y arreglado:** un suceso que sumaba un cuarto enemigo paraba el juego.

### 5.7 Cuarta ronda

| Antes | Ahora |
|---|---|
| Solo en inglés | Inglés y castellano: C en el título o la primera línea de las opciones. Unos 400 textos |
| Una partida guardada | 3 ranuras, con pantalla propia: nave, estrella, dificultad, tiempo, créditos y casco |
| 5 armas gastaban 3 de energía | Gastan 2 y cuestan más: Slow Launcher 290, Magma Mortar 270, Rail Needle 320, Cluster Bomb 280 y Plasma Fork 330 |

**¿Bastan 8 de energía?** Sí, con ese cambio. Antes, 3 armas buenas y un sistema pedían hasta 12 y la tira solo tiene 8 LEDs. Ahora 3 armas de 2 y un sistema de 2 suman justo 8; un sistema de 3 obliga a elegir.

**Consecuencia:** Hard es bastante más asequible que antes (del 5 % al 39 % con el bot `normal`).

## 6. Pruebas hechas

No hay forma de ejecutar Retro Gadgets sin abrirlo, así que hay un simulador en `tools/sim/` que ejecuta el Lua real contra una imitación estricta del hardware: un color, celda, canal o LED incorrecto es un error.

**`node tools/sim/check.js`** (unos 40 s): todo correcto. Comprueba las reglas, los datos, la traducción entera, las 3 ranuras de guardado, que los textos quepan, las hojas y los sonidos, la placa, la tienda, la bodega, las mejoras, el guardado, un viaje completo de 9 estrellas con cada una de las 7 naves y 36.000 ticks de botones al azar. Máximo: unas 180 llamadas de dibujo por tick. El guardado cabe en los 4.096 bytes con todo lleno.

**`node tools/sim/play.js balance`**: viajes enteros con bots.

| Jugador | Dificultad | Viajes ganados |
|---|---|---|
| `normal` | Normal | 74 % (42 viajes) |
| `expert` | Normal | 86 % |
| `novice` | Normal | 11 % (28 viajes) |
| `novice` | Easy | 100 % (21 viajes) |
| `normal` | Hard | 39 % (28 viajes) |

- La cifra de `expert` es de la tercera ronda, antes de bajar la energía de las armas buenas.
- Casco que pierde `normal`: 3 en un combate de la primera estrella, 9 en el primer jefe, 14 en el jefe 3, 15 en el 6 y 18 en el 9.
- Un viaje de bot dura de 11 a 22 minutos de juego; una persona tardará más.
- Son bots: sirven para comparar, no para clavar un porcentaje.

## 7. Qué falta por comprobar en el juego

1. **Posición del dibujo en `Screen3` y en Q W E G.** Se usa el `Offset` de cada una; si algún icono sale movido, es esto.
2. **Sonido:** que suenen los 32 efectos y que el volumen sea agradable. Los 8 últimos son Ion, Cluster, Acid, Plasma, Sun, Charge, Jam y Cloak.
3. **LEDs decorativos:** que se queden fijos y que la opción "Board lights" los apague.
4. **Fps reales** (los da `Lcd0`).
5. **Guardado** de las 3 ranuras y del idioma al apagar y encender.
6. **Dificultad con manos humanas**, sobre todo la primera estrella y los jefes finales.
7. **Letras con tilde y ñ** en la pantalla real.
8. **Relleno de reparación** de los iconos: usa `DrawCustomSprite`, que solo se ha probado en el simulador.

## 8. Decisión pendiente: la música

La música ocupa 131 MB. Son 378 segundos. En mono y a 22.050 Hz ocuparía unos 33 MB; a 11.025 Hz, unos 17 MB. El gadget guardaría y cargaría antes, a cambio de algo de calidad. Los archivos originales no están en el proyecto (`mp3/` solo tiene los efectos), así que harían falta para reconvertirlos. Es tu música: no la toco sin que lo digas.

## 9. Hoja de ruta

- **Ajustar con partidas reales.** Lo primero: los números vienen de bots.
- **Segundo sistema a la vez.** Necesita hardware: un `ScreenButton` como G y otra tira de 4 LEDs.
- **Tira de 9 LEDs de estrella.** Hoy se usan 3 + 1 y el color del sector.
- **Más sucesos.** Hay 12 para 9 estrellas: en un viaje se repiten.
- **Iconos de estrella propios.** Se repiten 3.
- **`Wifi0` o `Serial0`:** tabla de récords o combate entre dos gadgets.
- **Otro idioma:** haría falta un diccionario como `Spanish.lua`, su código en `Lang.lua` y sus letras en la fuente.
