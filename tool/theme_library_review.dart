// Isolated review of the production picker and compiled scene router; no raffle data.
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/theme_library.dart';
import 'package:ruffle/features/media/presentation/bundled_theme_scene.dart';
import 'package:ruffle/features/media/presentation/theme_library_picker.dart';

void main() => runApp(const MaterialApp(home: ThemeLibraryReview()));

class ThemeLibraryReview extends StatefulWidget {
  const ThemeLibraryReview({super.key});
  @override
  State<ThemeLibraryReview> createState() => _ThemeLibraryReviewState();
}

class _ThemeLibraryReviewState extends State<ThemeLibraryReview> {
  ThemeEntry entry = ThemeLibrary.entries.first;
  bool paused = false, reduced = false;
  int celebration = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        BundledThemeScene(
          entry: entry,
          paused: paused,
          reducedMotion: reduced,
          celebration: celebration,
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      Text(entry.title),
                      OutlinedButton(
                        onPressed: () async {
                          final selected = await showDialog<ThemeEntry>(
                            context: context,
                            builder: (_) => const ThemeLibraryPicker(),
                          );
                          if (mounted && selected != null) {
                            setState(() => entry = selected);
                          }
                        },
                        child: const Text('Browse built-in themes'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => paused = !paused),
                        child: Text(paused ? 'Resume' : 'Pause'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => reduced = !reduced),
                        child: Text(reduced ? 'Allow motion' : 'Static poster'),
                      ),
                      TextButton(
                        onPressed: () => setState(() => celebration++),
                        child: const Text('Preview celebration'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
