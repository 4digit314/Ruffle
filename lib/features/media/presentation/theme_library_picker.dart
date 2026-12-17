import 'package:material_ui/material_ui.dart';

import '../application/theme_library.dart';

/// Offline posters only: browsing never starts players or prepares host textures.
class ThemeLibraryPicker extends StatefulWidget {
  const ThemeLibraryPicker({super.key});
  @override
  State<ThemeLibraryPicker> createState() => _ThemeLibraryPickerState();
}

class _ThemeLibraryPickerState extends State<ThemeLibraryPicker> {
  ThemeFamily family = ThemeFamily.winter;
  ThemeLight light = ThemeLight.daylight;
  @override
  Widget build(BuildContext context) {
    final choices = ThemeLibrary.entries
        .where(
          (e) => e.family == family && (e.light == null || e.light == light),
        )
        .toList();
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: SizedBox(
        width: 860,
        height: MediaQuery.sizeOf(context).height * .85,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Built-in themes')),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 16,
                  children: [
                    SizedBox(
                      width: box.maxWidth.clamp(0, 300),
                      child: DropdownButton<ThemeFamily>(
                        isExpanded: true,
                        value: family,
                        items: [
                          for (final f in ThemeFamily.values)
                            DropdownMenuItem(
                              value: f,
                              child: Text(
                                f.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => setState(() {
                          family = value!;
                          light = family == ThemeFamily.christmas
                              ? ThemeLight.lateEvening
                              : family == ThemeFamily.christmasLocations
                              ? ThemeLight.earlyEvening
                              : ThemeLight.daylight;
                        }),
                      ),
                    ),
                    if (family != ThemeFamily.winter)
                      SizedBox(
                        width: box.maxWidth.clamp(0, 240),
                        child: DropdownButton<ThemeLight>(
                          isExpanded: true,
                          value: light,
                          items: [
                            for (final l in ThemeLight.values)
                              DropdownMenuItem(
                                value: l,
                                child: Text(
                                  l.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) => setState(() => light = value!),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: choices.length,
                  itemBuilder: (context, index) {
                    final entry = choices[index];
                    return Card(
                      child: InkWell(
                        onTap: () => Navigator.pop(context, entry),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              ExcludeSemantics(
                                child: Image.asset(
                                  entry.thumbnail,
                                  width: 96,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  cacheWidth: 192,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: Text(entry.title)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
