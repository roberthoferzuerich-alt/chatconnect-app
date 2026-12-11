import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';
import 'chats_settings_provider.dart';
import '../../auth/presentation/auth_provider.dart';

class ChatsSettingsScreen extends ConsumerWidget {
  const ChatsSettingsScreen({super.key});

  Future<void> _pickAndCropWallpaper(BuildContext context, WidgetRef ref) async {
    final theme = Theme.of(context);
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (pickedFile == null) return;

    final cropper = ImageCropper();
    final croppedFile = await cropper.cropImage(
      sourcePath: pickedFile.path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Hintergrund zuschneiden',
          toolbarColor: theme.primaryColor,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.ratio16x9,
          lockAspectRatio: false,
          aspectRatioPresets: [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.ratio16x9,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.square,
          ],
        ),
        IOSUiSettings(
          title: 'Hintergrund zuschneiden',
          aspectRatioPresets: [
            CropAspectRatioPreset.original,
            CropAspectRatioPreset.ratio16x9,
            CropAspectRatioPreset.ratio4x3,
            CropAspectRatioPreset.square,
          ],
        ),
      ],
    );

    if (croppedFile != null && context.mounted) {
      await ref.read(chatsSettingsProvider.notifier).setWallpaper(croppedFile.path);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chat-Hintergrundbild erfolgreich aktualisiert!'),
            backgroundColor: Colors.teal,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(chatsSettingsProvider);
    final notifier = ref.read(chatsSettingsProvider.notifier);
    final currentUser = ref.watch(authStateProvider).value;

    final hasCustomWallpaper = (settings.wallpaperPath != null &&
            File(settings.wallpaperPath!).existsSync()) ||
        (currentUser?.fullWallpaperUrl != null);

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: ListView(
        children: [
          // Chat Wallpaper Card
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 140,
                    width: double.infinity,
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    child: (settings.wallpaperPath != null &&
                            File(settings.wallpaperPath!).existsSync())
                        ? Image.file(
                            File(settings.wallpaperPath!),
                            fit: BoxFit.cover,
                            width: double.infinity,
                          )
                        : (currentUser?.fullWallpaperUrl != null)
                            ? CachedNetworkImage(
                                imageUrl: currentUser!.fullWallpaperUrl!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                placeholder: (context, url) => const Center(
                                  child: CircularProgressIndicator(),
                                ),
                                errorWidget: (context, url, error) =>
                                    const Center(
                                  child: Icon(Icons.broken_image, size: 40),
                                ),
                              )
                            : Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      Icons.wallpaper_outlined,
                                      size: 40,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Standard Chat-Hintergrund',
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Chat-Hintergrundbild',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Wähle ein eigenes Foto und schneide den perfekten Ausschnitt für deine Chats zurecht.',
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () =>
                                    _pickAndCropWallpaper(context, ref),
                                icon: const Icon(Icons.crop_outlined, size: 18),
                                label: const Text('Bild wählen & zuschneiden'),
                              ),
                            ),
                            if (hasCustomWallpaper) ...[
                              const SizedBox(width: 8),
                              IconButton.outlined(
                                tooltip: 'Standard wiederherstellen',
                                onPressed: () async {
                                  await notifier.resetWallpaper();
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Hintergrundbild auf Standard zurückgesetzt',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.restore,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF00A884),
                              side: const BorderSide(color: Color(0xFF00A884), width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => context.push('/assistant'),
                            icon: const Icon(Icons.auto_awesome, size: 18),
                            label: const Text(
                              '✨ Mit KI-Assistent Hintergrund generieren',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const Divider(),

          SwitchListTile(
            title: const Text('Link-Vorschauen erzeugen'),
            subtitle: const Text(
              'Für zu versendende Nachrichten Link-Vorschauen direkt von den verlinkten Webseiten abrufen.',
            ),
            value: settings.generateLinkPreviews,
            onChanged: (val) =>
                notifier.updateSetting('generateLinkPreviews', val),
          ),
          SwitchListTile(
            title: const Text('Fotos aus Adressbuch verwenden'),
            subtitle: const Text(
              'Kontaktfotos aus deinem Adressbuch anzeigen, falls verfügbar',
            ),
            value: settings.useAddressBookPhotos,
            onChanged: (val) =>
                notifier.updateSetting('useAddressBookPhotos', val),
          ),
          SwitchListTile(
            title: const Text('Stummgeschaltete Chats archiviert lassen'),
            subtitle: const Text(
              'Stummgeschaltete Chats, die archiviert sind, bleiben beim Eintreffen einer neuen Nachricht archiviert.',
            ),
            value: settings.keepMutedChatsArchived,
            onChanged: (val) =>
                notifier.updateSetting('keepMutedChatsArchived', val),
          ),
          const Divider(),
          ListTile(title: const Text('Chat-Ordner'), onTap: () {}),
          ListTile(title: const Text('Chat-Ordner hinzufügen'), onTap: () {}),
          const Divider(),
          ListTile(
            title: const Text('Chat-Verlauf exportieren'),
            subtitle: const Text(
              'Exportiere eine maschinenlesbare JSON-Kopie all deiner Chats. Verschwindende Nachrichten werden nicht exportiert.',
            ),
            onTap: () {},
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Chat-Schriftgröße',
              style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            title: const Text('Textgröße in Chats'),
            subtitle: Text(
              '${settings.chatFontSize.toInt()} pt '
              '(${settings.chatFontSize <= 13 ? "Klein" : settings.chatFontSize <= 16 ? "Standard" : settings.chatFontSize <= 20 ? "Groß" : "Sehr groß"})',
            ),
            trailing: IconButton(
              tooltip: 'Standard (16 pt) wiederherstellen',
              icon: const Icon(Icons.refresh),
              onPressed: () => notifier.updateDoubleSetting('chatFontSize', 16.0),
            ),
          ),
          // Live Preview
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceVariant.withOpacity(0.5),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF005C4B)
                        : const Color(0xFFD9FDD3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Hallo! Hier siehst du die Chat-Schriftgröße in Echtzeit.',
                    style: TextStyle(
                      fontSize: settings.chatFontSize,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : Colors.black87,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Slider(
            value: settings.chatFontSize,
            min: 12.0,
            max: 26.0,
            divisions: 7,
            label: '${settings.chatFontSize.toInt()} pt',
            onChanged: (val) =>
                notifier.updateDoubleSetting('chatFontSize', val),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('A (12 pt)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Text('Standard (16 pt)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Text('A (26 pt)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Drucker-Schriftgröße 🖨️',
              style: TextStyle(
                color: Color(0xFF00A884),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ListTile(
            title: const Text('Schriftgröße beim Ausdrucken'),
            subtitle: Text(
              '${settings.printFontSize.toInt()} pt '
              '(${settings.printFontSize <= 11 ? "Kompakt" : settings.printFontSize <= 13 ? "Standard" : settings.printFontSize <= 17 ? "Vorlese-Schrift 📖" : "Sehr groß"})',
            ),
            trailing: IconButton(
              tooltip: 'Standard (12 pt) wiederherstellen',
              icon: const Icon(Icons.refresh),
              onPressed: () =>
                  notifier.updateDoubleSetting('printFontSize', 12.0),
            ),
          ),
          // Live-Papiervorschau für den Ausdruck
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4.0),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.only(left: 8),
                    decoration: const BoxDecoration(
                      border: Border(
                        left: BorderSide(color: Color(0xFF00A884), width: 3),
                      ),
                    ),
                    child: Text(
                      'Die freche Karotte 🥕',
                      style: TextStyle(
                        fontSize: settings.printFontSize * 1.25,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF0F766E),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Es war einmal eine kleine, mutige Karotte im Garten – ideal zum gemütlichen Vorlesen!',
                    style: TextStyle(
                      fontSize: settings.printFontSize,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Slider(
            value: settings.printFontSize,
            min: 10.0,
            max: 22.0,
            divisions: 12,
            activeColor: const Color(0xFF00A884),
            label: '${settings.printFontSize.toInt()} pt',
            onChanged: (val) =>
                notifier.updateDoubleSetting('printFontSize', val),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('10 pt', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Text('Standard (12 pt)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                Text('Vorlesen (16+)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF00A884))),
                Text('22 pt', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.grey)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          CheckboxListTile(
            activeColor: const Color(0xFF00A884),
            title: const Text('Schönes Deckblatt mitdrucken 📖'),
            subtitle: const Text(
              'Druckt eine gestaltete Titelseite mit Überschrift, Titelbild & Datum vor der Geschichte.',
            ),
            value: settings.printCoverPage,
            onChanged: (val) =>
                notifier.updateSetting('printCoverPage', val ?? false),
          ),
          const SizedBox(height: 8),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Malvorlagen (Beifahrer) 🎨',
              style: TextStyle(
                color: Color(0xFF00A884),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 2.0),
            child: Text(
              'Wenn du den Beifahrer um eine Malvorlage bittest (z. B. „Erstelle eine Malvorlage von einer frechen Karotte“), nutzt er diese Vorgaben:',
              style: TextStyle(fontSize: 12.5, color: Colors.grey),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Seitenformat der Malvorlage',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Hochformat (A4 / 3:4)'),
                      selected: settings.coloringPageFormat == '3:4',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageFormat',
                        '3:4',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Querformat (4:3)'),
                      selected: settings.coloringPageFormat == '4:3',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageFormat',
                        '4:3',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Quadrat (1:1)'),
                      selected: settings.coloringPageFormat == '1:1',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageFormat',
                        '1:1',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Zeichenstil & Detailgrad',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Einfach (dicke Linien) 🖍️'),
                      selected: settings.coloringPageStyle == 'einfach',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageStyle',
                        'einfach',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Standard 🎨'),
                      selected: settings.coloringPageStyle == 'standard',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageStyle',
                        'standard',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Detailreich ✨'),
                      selected: settings.coloringPageStyle == 'detailliert',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPageStyle',
                        'detailliert',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Druckgröße auf dem Papier (A4)',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text('Klein (Postkarte)'),
                      selected: settings.coloringPagePrintSize == 'klein',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPagePrintSize',
                        'klein',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Mittel (Halbe Seite)'),
                      selected: settings.coloringPagePrintSize == 'mittel',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPagePrintSize',
                        'mittel',
                      ),
                    ),
                    ChoiceChip(
                      label: const Text('Groß (Ganze Seite A4) 📄'),
                      selected: settings.coloringPagePrintSize == 'gross',
                      selectedColor: const Color(0xFF00A884).withValues(alpha: 0.2),
                      onSelected: (_) => notifier.updateStringSetting(
                        'coloringPagePrintSize',
                        'gross',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Medien & Upload',
              style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
            ),
          ),
          ListTile(
            title: const Text('Maximale Bildgröße beim Upload'),
            subtitle: Text('${settings.imageUploadSize.toInt()} Pixel'),
          ),
          Slider(
            value: settings.imageUploadSize,
            min: 250,
            max: 2000,
            divisions: 7,
            label: '${settings.imageUploadSize.toInt()} px',
            onChanged: (val) =>
                notifier.updateDoubleSetting('imageUploadSize', val),
          ),
          ListTile(
            title: const Text('Thumbnail-Größe im Chat'),
            subtitle: Text('${settings.thumbnailSize.toInt()} Pixel'),
          ),
          Slider(
            value: settings.thumbnailSize,
            min: 50,
            max: 300,
            divisions: 5,
            label: '${settings.thumbnailSize.toInt()} px',
            onChanged: (val) =>
                notifier.updateDoubleSetting('thumbnailSize', val),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              'Tastatur',
              style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold),
            ),
          ),
          SwitchListTile(
            title: const Text('System-Emojis verwenden'),
            value: settings.useSystemEmojis,
            onChanged: (val) => notifier.updateSetting('useSystemEmojis', val),
          ),
          SwitchListTile(
            title: const Text('Mit Enter-Taste versenden'),
            value: settings.sendWithEnter,
            onChanged: (val) => notifier.updateSetting('sendWithEnter', val),
          ),
        ],
      ),
    );
  }
}
