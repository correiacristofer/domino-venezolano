<div align="center">

# 🎲 Domino Venezolano

### *La libreta digital del dominó venezolano*

[![Flutter](https://img.shields.io/badge/Flutter-3.47.9-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.13.7-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20Web-lightgrey)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Made in Venezuela](https://img.shields.io/badge/Made%20in-Venezuela%20🇻🇪-FFCC00?labelColor=003893)]()

*Adiós lápiz, adiós servilleta. La libreta del dominó ahora cabe en tu bolsillo.*

</div>

---

## 🐷 ¿Qué es Domino Venezolano?

Una app minimalista para llevar la cuenta del **dominó criollo** (estilo venezolano, 2 vs 2, primero a 100 puntos). Sin anuncios, sin login, sin complicaciones. Solo tú, tu pana, los rivales y la libreta.

> *"¡Eso es puro talento, mi pana!"*

## ✨ Características

- 🎯 **Marcador automático** — anota la mano y la app calcula puntos del perdedor
- 👉 **Quién sale** — la partida anuncia qué mano toca y quién sale, y cada mano de la libreta dice quién salió
- 🔄 **Mesa visual inteligente** — ubica a cada jugador y la app sienta automáticamente a su compañero al frente
- 📋 **La Libreta** — historial completo de manos con totales acumulados
- 🏆 **Marcador de revanchas** — ¿2-1? ¿3-2? La app te recuerda quién manda
- 💾 **Persistencia** — cierra la app, vuelve mañana, sigues donde quedaste
- 🎉 **Confeti de victoria** — porque ganar se celebra
- 📲 **Compartir resultado** — manda la libreta completa (marcador y todas las manos) como imagen por WhatsApp
- 🌗 **Tema claro / oscuro** — sigue el del teléfono hasta que eliges uno
- 📳 **Vibración háptica** — feedback al anotar puntos
- 🌶️ **Sabor criollo** — frases venezolanas integradas en la experiencia
- 🥚 **Easter egg** — toca el logo "LA LIBRETA" 3 veces seguidas durante una partida

## 📸 Capturas

| Anotar una mano | Quién sale | Victoria |
|:---:|:---:|:---:|
| ![Anotar los puntos de una mano](docs/img/01_libreta.webp) | ![Quién sale ahora y quién salió en cada mano](docs/img/02_salida.webp) | ![Pantalla de victoria con el marcador de revanchas](docs/img/04_victoria.webp) |

## 🚀 Instalación

### Como usuario
Todo desde la página de descarga: **https://correiacristofer.github.io/domino-venezolano/**

- **Android:** descarga el APK (última versión en [Releases](../../releases)) e instálalo.
- **iPhone:** abre la versión web en Safari y usa «Añadir a pantalla de inicio».

### Como desarrollador

```bash
# Requiere Flutter 3.47.9
git clone https://github.com/correiacristofer/domino-venezolano.git
cd domino-venezolano
flutter pub get

# Web preview
flutter run -d chrome --release

# Android
flutter run -d android
flutter build apk --release
```

## 🏗️ Arquitectura

```
lib/
├── main.dart                  # Entry point + theme switching
├── models/
│   ├── game.dart              # Estado de la partida (con JSON serialization)
│   └── round.dart             # Una mano (con timestamp y totales)
├── providers/
│   ├── game_provider.dart     # Lógica de juego + persistencia + revanchas
│   └── theme_provider.dart    # Tema: sistema por defecto, claro/oscuro persistente
├── screens/
│   ├── team_setup_screen.dart # Configurar equipos y jugadores
│   ├── turn_order_screen.dart # Definir orden de juego con validación
│   ├── game_screen.dart       # La libreta + scoreboard
│   └── easter_egg_screen.dart # Sorpresa del autor
├── utils/
│   └── venezuelan_phrases.dart # Frases criollas por categoría
└── widgets/
    └── theme_toggle_button.dart
```

**Stack:**
- **State management**: Provider (`6.1.5+1`)
- **Persistencia**: `shared_preferences` (`2.5.3`)
- **Animaciones**: `confetti` (`^0.7.0`)
- **Compartir**: `share_plus` + `screenshot` + `path_provider`
- **Sonido**: clics del sistema (`SystemSound`), sin assets

## 📐 Reglas implementadas

1. Ganan el primer equipo en llegar a **100 puntos**
2. **Solo se cuentan las fichas del equipo perdedor**. La app acepta de 0 a 112 puntos por mano: es lo máximo que puede quedarle a la pareja perdedora con un doble seis (107 si se tranca), según una búsqueda exhaustiva sobre todos los repartos y jugadas legales que puedes repetir con `node tool/reglas/max_mano.mjs` (unos 6 s el caso de dominar y unos 4 min el de tranca)
3. La **salida** rota un puesto por mano siguiendo el orden de la mesa; una tranca se anota como cualquier mano, a favor de la pareja que la gana
4. El orden de juego no permite **dos jugadores del mismo equipo consecutivos**
5. Al ganar puedes pedir **revancha**, elegir con un toque quién sale (todos siguen en su silla; «Cambiar puestos» si alguien se movió) y conservar el marcador de partidas; una **nueva partida** resetea todo

## 🛣️ Roadmap

- [ ] Estadísticas históricas globales por jugador
- [ ] Modo "campeonato" multi-partida con copa final
- [ ] Sonidos custom (ficha cayendo, fanfarria al ganar)
- [ ] App nativa para iPhone en el App Store (hoy se usa la versión web, que se añade a la pantalla de inicio)
- [ ] Modo offline-first 100% (ya casi)
- [ ] i18n (inglés y otros dialectos hispanos del dominó)

## 👨‍💻 Autor

**Cristofer Correia** — CEO de [GobernAI](https://gobernai.com), y según el easter egg de esta app, *"el mejor jugador de dominó de Venezuela y probablemente del mundo"*.

- [GitHub](https://github.com/correiacristofer)

## 📄 Licencia

MIT © 2025 Cristofer Correia — ver [LICENSE](LICENSE).

---

<div align="center">

**¿Te sirvió? Dale ⭐ al repo y compártelo con tu pana del dominó.**

*Que viva Venezuela, carajo.* 🇻🇪

</div>
