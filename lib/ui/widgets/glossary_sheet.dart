// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/localization/app_strings.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';

class _GlossaryEntry {
  const _GlossaryEntry({
    required this.term,
    required this.definition,
  });

  final String term;
  final String definition;
}

/// Opens a clean, localized Musical Glossary sheet explaining the harmonic and
/// voicing terms used throughout Spellchord.
void showMusicalGlossarySheet(
  BuildContext context,
  ExplorerController controller,
) {
  final bool isEs = controller.language == AppLanguage.es;
  final List<_GlossaryEntry> entries = isEs
      ? const <_GlossaryEntry>[
          _GlossaryEntry(
            term: 'Tónica (I / i)',
            definition:
                'El acorde hogar de la tonalidad. Da sensación de reposo y resolución.',
          ),
          _GlossaryEntry(
            term: 'Subdominante (IV / ii)',
            definition:
                'Acorde de movimiento o color que aleja la progresión de la tónica y prepara la tensión.',
          ),
          _GlossaryEntry(
            term: 'Dominante (V / vii°)',
            definition:
                'Acorde de máxima tensión que pide resolver de vuelta hacia la tónica.',
          ),
          _GlossaryEntry(
            term: 'Números romanos',
            definition:
                'Etiquetas (I, ii, IV, V7...) que muestran la función de cada acorde dentro de la tonalidad, sin importar en qué nota empiece.',
          ),
          _GlossaryEntry(
            term: 'Inversión',
            definition:
                'Cambiar qué nota del acorde va en el bajo (por ejemplo, C/E pone Mi como nota más grave para suavizar la línea del bajo).',
          ),
          _GlossaryEntry(
            term: 'Enlace de voces (Voice Leading)',
            definition:
                'Forma de mover las notas de un acorde al siguiente recorriendo la menor distancia posible y manteniendo notas en común.',
          ),
          _GlossaryEntry(
            term: 'Intercambio modal (Acorde prestado)',
            definition:
                'Tomar un acorde de un modo paralelo con la misma tónica (por ejemplo, usar iv menor o bVI en una canción en Do mayor).',
          ),
          _GlossaryEntry(
            term: 'Dominante secundario',
            definition:
                'Un acorde dominante (V7) temporal que apunta a un acorde distinto de la tónica, como V7/ii o V7/V.',
          ),
          _GlossaryEntry(
            term: 'Acorde disminuido de paso',
            definition:
                'Acorde simétrico tenso que conecta dos acordes vecinos por semitono.',
          ),
          _GlossaryEntry(
            term: 'Extensiones y alteraciones',
            definition:
                'Notas añadidas por encima de la tríada básica (7ª, 9ª, 11ª, 13ª) o modificadas (b9, #11, b13) para dar más color armónico.',
          ),
          _GlossaryEntry(
            term: 'Arpegio',
            definition:
                'Tocar las notas del acorde una tras otra en lugar de todas al mismo tiempo.',
          ),
          _GlossaryEntry(
            term: 'Modos de escala (Jónico – Locrio)',
            definition:
                'Las siete escalas diatónicas que cambian el brillo u oscuridad de la tonalidad (Mayor/Jónico, Dórico, Frigio, Lidio, Mixolidio, Menor/Eólico y Locrio).',
          ),
        ]
      : const <_GlossaryEntry>[
          _GlossaryEntry(
            term: 'Tonic (I / i)',
            definition:
                'The home chord of the key. It provides stability, rest, and resolution.',
          ),
          _GlossaryEntry(
            term: 'Subdominant (IV / ii)',
            definition:
                'A chord of motion or color that steps away from home and prepares harmonic tension.',
          ),
          _GlossaryEntry(
            term: 'Dominant (V / vii°)',
            definition:
                'The highest-tension chord function, pulling strongly back toward the tonic.',
          ),
          _GlossaryEntry(
            term: 'Roman Numerals',
            definition:
                'Labels (I, ii, IV, V7...) showing each chord’s harmonic role in the key, independent of transposition.',
          ),
          _GlossaryEntry(
            term: 'Inversion',
            definition:
                'Choosing which chord tone sits in the bass (for example, C/E places E as the lowest note for a smoother bass line).',
          ),
          _GlossaryEntry(
            term: 'Voice Leading',
            definition:
                'Connecting one chord to the next with minimal semitone movement while keeping common tones still.',
          ),
          _GlossaryEntry(
            term: 'Modal Interchange (Borrowed Chord)',
            definition:
                'Borrowing a chord from a parallel mode with the same root (such as using minor iv or bVI inside a C Major progression).',
          ),
          _GlossaryEntry(
            term: 'Secondary Dominant',
            definition:
                'A temporary dominant 7th chord (like V7/ii or V7/V) that resolves to a chord other than the main tonic.',
          ),
          _GlossaryEntry(
            term: 'Diminished Passing Chord',
            definition:
                'A tense, symmetrical chord used to connect two neighboring chords smoothly by half-step.',
          ),
          _GlossaryEntry(
            term: 'Extensions & Alterations',
            definition:
                'Color tones added above the basic triad (7th, 9th, 11th, 13th) or altered (b9, #11, b13) for richer harmony.',
          ),
          _GlossaryEntry(
            term: 'Arpeggio',
            definition:
                'Playing the notes of a chord one after another in a pattern instead of all at once.',
          ),
          _GlossaryEntry(
            term: 'Scale Modes (Ionian – Locrian)',
            definition:
                'The seven diatonic scales that shift the mood from bright to dark (Ionian/Major, Dorian, Phrygian, Lydian, Mixolydian, Aeolian/Minor, Locrian).',
          ),
        ];

  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppDarkTheme.cardSurface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (BuildContext sheetContext) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.9,
        builder: (BuildContext _, ScrollController scrollController) {
          return SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        isEs ? 'Glosario musical' : 'Musical Glossary',
                        style: const TextStyle(
                          color: AppDarkTheme.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppDarkTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, color: AppDarkTheme.borderSubtle),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    itemCount: entries.length,
                    separatorBuilder: (BuildContext _, int __) =>
                        const SizedBox(height: 12),
                    itemBuilder: (BuildContext _, int index) {
                      final _GlossaryEntry entry = entries[index];
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppDarkTheme.bgWorkspace,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppDarkTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              entry.term,
                              style: const TextStyle(
                                color: AppDarkTheme.tonicColor,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entry.definition,
                              style: const TextStyle(
                                color: AppDarkTheme.textSecondary,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
