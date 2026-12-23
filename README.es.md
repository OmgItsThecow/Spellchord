[English](README.md) | [Español](README.es.md)

# CowChord (Spellchord)

[![Release](https://img.shields.io/github/v/release/OmgItsThecow/Spellchord?style=flat-square)](https://github.com/OmgItsThecow/Spellchord/releases/latest)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg?style=flat-square)](LICENSE)

**Explorador multiplataforma de progresiones de acordes, conducción de voces e intercambio modal** para **Windows**, **Linux**, **Android** e **iOS**, construido con Flutter y algoritmos deterministas de teoría musical basados en enteros MIDI (`0..127`).

> Nota: La aplicación pasó a llamarse **CowChord**; el repositorio y los nombres de los artefactos de lanzamiento usan actualmente `Spellchord`.

## Descarga

Obtén los últimos binarios precompilados desde [GitHub Releases](https://github.com/OmgItsThecow/Spellchord/releases/latest):

- **Windows**: `Spellchord-Setup-x64.exe` (instalador Inno Setup; también se sube una compilación portátil como artefacto de CI)
- **Linux**: `Spellchord-Linux-x64.tar.gz` (paquete con `install.sh`)
- **Android**: `Spellchord-Android.apk` (APK de lanzamiento con minificación R8 y reducción de recursos)
- **iOS**: `Spellchord-iOS-unsigned.ipa` (IPA sin firmar)

## Características principales

- **Interfaz en modo oscuro estricto**: Superficies carbón/pizarra (`#121212`, `#18181B`, `#1E1E24`) con tipografía blanco hueso de alto contraste y acentos sobrios para las funciones armónicas.
- **Motor determinista de teoría musical MIDI**:
  - **Constructor de progresiones**: Tríadas, acordes de séptima, extensiones (`add9`, `9`, `11`, `13`) y alteraciones cromáticas (`b5`, `#5`, `b9`, `#9`, `#11`, `b13`).
  - **Análisis armónico**: Detección automática del centro tonal y centro tonal bloqueable que asigna funciones en números romanos (acordes diatónicos, dominantes secundarios, acordes disminuidos de paso y acordes prestados).
  - **Solucionador de inversiones y conducción de voces**: Calcula inversiones óptimas minimizando el movimiento por semitonos mientras prioriza notas comunes y movimiento por grado conjunto, con ajuste manual de inversiones y variantes de espaciado.
  - **Explorador de intercambio modal**: Compara el centro tonal activo con modos paralelos (`Dorian`, `Phrygian`, `Lydian`, `Mixolydian`, `Aeolian`, `Locrian` e `Ionian`) y sugiere sustituciones de acordes prestados con 1 clic.
- **Visualizadores interactivos de instrumentos**:
  - **Modo piano**: Teclado MIDI interactivo escalable de 2 octavas que distingue notas de bajo/fundamental de las voces superiores del acorde, con marcadores de notas comunes y vectores de movimiento de conducción de voces.
  - **Modo guitarra**: Matriz de diapasón dinámica controlada por afinaciones MIDI configurables al aire y una máscara booleana por cuerda (p. ej., las 4 cuerdas agudas `D-G-B-E`), además de preajustes de afinación (`Standard`, `Drop D`, `DADGAD`, `Open G`, `All Fourths`) y controles de afinación por semitono en cada cuerda.
- **Reproducción de audio y preajustes de groove de CowDrums**: Sintetiza el audio de la progresión mediante `audioplayers` con muestras de guitarra incluidas (`assets/audio/guitar/`) y preajustes de groove de CowDrums (`assets/presets.json`).
- **Interfaz bilingüe y modos de experiencia**:
  - Selector de idioma al iniciar compatible con **English** y **Español**.
  - **Modo básico** (diseño guiado para principiantes sin enteros MIDI sin procesar ni alteraciones complejas) y **Modo avanzado** (telemetría MIDI completa, tabla de movimiento SATB y afinaciones personalizadas).
- **Preajustes personalizados**: Guarda, carga y gestiona progresiones de acordes personalizadas localmente (`user_presets.json`), junto con las plantillas de progresión integradas.

## Ejecución y pruebas

```bash
flutter pub get
flutter analyze
flutter test

# Ejecutar en Linux, Windows, Android o iOS:
flutter run -d linux
flutter run -d windows
flutter run -d android
flutter run -d ios
```

### Compilaciones de lanzamiento

Las versiones se compilan y publican automáticamente al hacer *push* a `main` mediante [`.github/workflows/build_release.yml`](.github/workflows/build_release.yml):

```bash
flutter build windows --release
flutter build linux --release
flutter build apk --release
flutter build ios --release --no-codesign
```

## Parte de Cow Music Suite

Explora todas las aplicaciones y descargas directas en la [página principal de Cow Music Suite](https://omgitsthecow.github.io).

## Licencia

Copyright (C) 2026 **SniffingWizard** y **OMGitstheCow**.

Este proyecto está licenciado bajo la **GNU General Public License v3.0 (GPL-3.0)** — consulta el archivo [LICENSE](LICENSE) para más detalles.
