// Isolated visual review entry point; no database or raffle commands.
import 'package:material_ui/material_ui.dart';
import 'package:ruffle/features/media/application/estonia_theme.dart';
import 'package:ruffle/features/media/presentation/estonia_scene.dart';

void main() => runApp(const MaterialApp(home: EstoniaReview()));

class EstoniaReview extends StatefulWidget {
  const EstoniaReview({super.key});
  @override
  State<EstoniaReview> createState() => _EstoniaReviewState();
}

class _EstoniaReviewState extends State<EstoniaReview> {
  EstoniaPreset preset = EstoniaPreset.oldTown;
  EstoniaTimeOfDay timeOfDay = EstoniaTimeOfDay.daylight;
  bool paused = false, reduced = false;
  int celebration = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        EstoniaScene(
          preset: preset,
          timeOfDay: timeOfDay,
          paused: paused,
          reducedMotion: reduced,
          celebration: celebration,
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              child: Container(
                color: const Color(0xdd182d3e),
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                      width:
                          MediaQuery.sizeOf(context).width.clamp(0, 320) - 24,
                      child: DropdownButton<EstoniaPreset>(
                        isExpanded: true,
                        value: preset,
                        dropdownColor: const Color(0xff263c50),
                        style: const TextStyle(color: Colors.white),
                        items: [
                          for (final p in EstoniaPreset.values)
                            DropdownMenuItem(
                              value: p,
                              child: Text(
                                p.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (p) {
                          if (p != null) setState(() => preset = p);
                        },
                      ),
                    ),
                    SizedBox(
                      width:
                          MediaQuery.sizeOf(context).width.clamp(0, 320) - 24,
                      child: DropdownButton<EstoniaTimeOfDay>(
                        isExpanded: true,
                        value: timeOfDay,
                        dropdownColor: const Color(0xff263c50),
                        style: const TextStyle(color: Colors.white),
                        items: [
                          for (final light in EstoniaTimeOfDay.values)
                            DropdownMenuItem(
                              value: light,
                              child: Text(
                                light.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (light) {
                          if (light != null) setState(() => timeOfDay = light);
                        },
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => setState(() => paused = !paused),
                      child: Text(paused ? 'Resume' : 'Pause'),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => setState(() => reduced = !reduced),
                      child: Text(reduced ? 'Allow motion' : 'Static poster'),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => setState(() => celebration++),
                      child: const Text('Preview celebration'),
                    ),
                    const Text(
                      'Artwork review · no raffle data',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
