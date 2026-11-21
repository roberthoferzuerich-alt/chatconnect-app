import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/auth_provider.dart';

class StatusPreset {
  final String emoji;
  final String title;
  final String subtitle;
  final String statusValue;

  const StatusPreset({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.statusValue,
  });
}

const List<StatusPreset> statusPresets = [
  StatusPreset(
    emoji: '🟢',
    title: 'Online / Verfügbar',
    subtitle: 'Ich bin online und normal erreichbar',
    statusValue: '🟢 Verfügbar',
  ),
  StatusPreset(
    emoji: '⚪',
    title: 'Als Offline anzeigen',
    subtitle: 'Du wirst für alle als offline angezeigt (Ruhe vor Anrufen)',
    statusValue: '⚪ Offline (Nicht erreichbar)',
  ),
  StatusPreset(
    emoji: '🎮',
    title: 'Am Gamen (Minecraft / Roblox)',
    subtitle: 'Bin im Spiel – Anrufe bitte nur bei Wichtigem',
    statusValue: '🎮 Am Gamen (Minecraft / Roblox)',
  ),
  StatusPreset(
    emoji: '🎨',
    title: 'Am Zeichnen & Basteln',
    subtitle: 'Kreativ beschäftigt – melde mich gleich',
    statusValue: '🎨 Am Zeichnen & Basteln',
  ),
  StatusPreset(
    emoji: '📚',
    title: 'Hausaufgaben & Lernen',
    subtitle: 'Muss mich konzentrieren – bitte nicht anrufen',
    statusValue: '📚 Hausaufgaben & Lernen',
  ),
  StatusPreset(
    emoji: '🏃',
    title: 'Bin gerade nicht da / Unterwegs',
    subtitle: 'Handy liegt gerade nicht bei mir',
    statusValue: '🏃 Bin gerade nicht da / Unterwegs',
  ),
  StatusPreset(
    emoji: '🌙',
    title: 'Bitte nicht stören / Pause',
    subtitle: 'Keine Anrufe erwünscht',
    statusValue: '🌙 Bitte nicht stören / Pause',
  ),
];

Future<void> showStatusPickerBottomSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const StatusPickerBottomSheet(),
  );
}

class StatusPickerBottomSheet extends ConsumerStatefulWidget {
  const StatusPickerBottomSheet({super.key});

  @override
  ConsumerState<StatusPickerBottomSheet> createState() =>
      _StatusPickerBottomSheetState();
}

class _StatusPickerBottomSheetState
    extends ConsumerState<StatusPickerBottomSheet> {
  late final TextEditingController _customController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final currentStatus = ref.read(authStateProvider).value?.about ?? '';
    _customController = TextEditingController(text: currentStatus);
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _saveStatus(String statusText) async {
    final trimmed = statusText.trim();
    if (trimmed.isEmpty) return;

    setState(() => _isSaving = true);
    try {
      await ref
          .read(authStateProvider.notifier)
          .updateProfile(about: trimmed);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Status geändert: $trimmed',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Fehler beim Speichern: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currentUser = ref.watch(authStateProvider).value;
    final activeStatus = (currentUser?.about != null && currentUser!.about!.isNotEmpty)
        ? currentUser.about!
        : '🟢 Verfügbar';

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E262C) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag Handle
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF00A884).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.edit_note_rounded,
                    color: Color(0xFF00A884),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status & Ruhemodus',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Wähle deinen aktuellen Status',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
          ),
          const Divider(height: 24),

          // Content
          Flexible(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              shrinkWrap: true,
              children: [
                // Eigener Status
                Text(
                  'EIGENER STATUSTEXT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _customController,
                        maxLength: 100,
                        decoration: InputDecoration(
                          hintText: 'z. B. Beim Essen 🍕 oder Fahrrad fahren 🚲',
                          hintStyle: TextStyle(
                            fontSize: 13,
                            color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                          ),
                          counterText: '',
                          filled: true,
                          fillColor: isDark
                              ? Colors.grey.shade900
                              : Colors.grey.shade100,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFF00A884),
                              width: 1.5,
                            ),
                          ),
                        ),
                        onSubmitted: (val) => _saveStatus(val),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _isSaving
                          ? null
                          : () => _saveStatus(_customController.text),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00A884),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Speichern',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Schnell-Auswahl
                Text(
                  'SCHNELL-STATUS WÄHLEN',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),

                ...statusPresets.map((preset) {
                  final isSelected = activeStatus == preset.statusValue;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: InkWell(
                      onTap: _isSaving ? null : () => _saveStatus(preset.statusValue),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? (isDark
                                  ? const Color(0xFF00A884).withValues(alpha: 0.18)
                                  : const Color(0xFF00A884).withValues(alpha: 0.10))
                              : (isDark
                                  ? Colors.grey.shade900
                                  : Colors.grey.shade50),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF00A884)
                                : (isDark
                                    ? Colors.grey.shade800
                                    : Colors.grey.shade200),
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(
                              preset.emoji,
                              style: const TextStyle(fontSize: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    preset.title,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: isSelected
                                          ? const Color(0xFF00A884)
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    preset.subtitle,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.grey.shade400
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle,
                                color: Color(0xFF00A884),
                                size: 20,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
