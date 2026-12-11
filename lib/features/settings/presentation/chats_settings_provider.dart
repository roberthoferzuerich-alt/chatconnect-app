import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_client.dart';
import '../../auth/presentation/auth_provider.dart';

class ChatsSettingsState {
  final bool generateLinkPreviews;
  final bool useAddressBookPhotos;
  final bool keepMutedChatsArchived;
  final bool useSystemEmojis;
  final bool sendWithEnter;
  final double imageUploadSize;
  final double thumbnailSize;
  final double chatFontSize;
  final double printFontSize;
  final bool printCoverPage;
  final String coloringPageFormat;
  final String coloringPageStyle;
  final String coloringPagePrintSize;
  final String? wallpaperPath;

  ChatsSettingsState({
    this.generateLinkPreviews = true,
    this.useAddressBookPhotos = false,
    this.keepMutedChatsArchived = false,
    this.useSystemEmojis = false,
    this.sendWithEnter = false,
    this.imageUploadSize = 1024.0,
    this.thumbnailSize = 100.0,
    this.chatFontSize = 16.0,
    this.printFontSize = 12.0,
    this.printCoverPage = true,
    this.coloringPageFormat = '3:4',
    this.coloringPageStyle = 'einfach',
    this.coloringPagePrintSize = 'gross',
    this.wallpaperPath,
  });

  ChatsSettingsState copyWith({
    bool? generateLinkPreviews,
    bool? useAddressBookPhotos,
    bool? keepMutedChatsArchived,
    bool? useSystemEmojis,
    bool? sendWithEnter,
    double? imageUploadSize,
    double? thumbnailSize,
    double? chatFontSize,
    double? printFontSize,
    bool? printCoverPage,
    String? coloringPageFormat,
    String? coloringPageStyle,
    String? coloringPagePrintSize,
    String? wallpaperPath,
    bool clearWallpaper = false,
  }) {
    return ChatsSettingsState(
      generateLinkPreviews: generateLinkPreviews ?? this.generateLinkPreviews,
      useAddressBookPhotos: useAddressBookPhotos ?? this.useAddressBookPhotos,
      keepMutedChatsArchived:
          keepMutedChatsArchived ?? this.keepMutedChatsArchived,
      useSystemEmojis: useSystemEmojis ?? this.useSystemEmojis,
      sendWithEnter: sendWithEnter ?? this.sendWithEnter,
      imageUploadSize: imageUploadSize ?? this.imageUploadSize,
      thumbnailSize: thumbnailSize ?? this.thumbnailSize,
      chatFontSize: chatFontSize ?? this.chatFontSize,
      printFontSize: printFontSize ?? this.printFontSize,
      printCoverPage: printCoverPage ?? this.printCoverPage,
      coloringPageFormat: coloringPageFormat ?? this.coloringPageFormat,
      coloringPageStyle: coloringPageStyle ?? this.coloringPageStyle,
      coloringPagePrintSize:
          coloringPagePrintSize ?? this.coloringPagePrintSize,
      wallpaperPath: clearWallpaper ? null : (wallpaperPath ?? this.wallpaperPath),
    );
  }
}

class ChatsSettingsNotifier extends Notifier<ChatsSettingsState> {
  @override
  ChatsSettingsState build() {
    _loadSettings();
    return ChatsSettingsState();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    state = ChatsSettingsState(
      generateLinkPreviews: prefs.getBool('generateLinkPreviews') ?? true,
      useAddressBookPhotos: prefs.getBool('useAddressBookPhotos') ?? false,
      keepMutedChatsArchived: prefs.getBool('keepMutedChatsArchived') ?? false,
      useSystemEmojis: prefs.getBool('useSystemEmojis') ?? false,
      sendWithEnter: prefs.getBool('sendWithEnter') ?? false,
      imageUploadSize: prefs.getDouble('imageUploadSize') ?? 1024.0,
      thumbnailSize: prefs.getDouble('thumbnailSize') ?? 100.0,
      chatFontSize: prefs.getDouble('chatFontSize') ?? 16.0,
      printFontSize: (prefs.getDouble('printFontSize') ?? 12.0).clamp(10.0, 22.0),
      printCoverPage: prefs.getBool('printCoverPage') ?? true,
      coloringPageFormat: prefs.getString('coloringPageFormat') ?? '3:4',
      coloringPageStyle: prefs.getString('coloringPageStyle') ?? 'einfach',
      coloringPagePrintSize:
          prefs.getString('coloringPagePrintSize') ?? 'gross',
      wallpaperPath: prefs.getString('chat_wallpaper_path'),
    );
  }

  Future<void> setWallpaper(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('chat_wallpaper_path', path);
    state = state.copyWith(wallpaperPath: path);

    // Sync to backend asynchronously
    try {
      final dio = ref.read(apiClientProvider);
      final formData = FormData.fromMap({
        'wallpaper': await MultipartFile.fromFile(path),
      });
      await dio.post('auth/profile/wallpaper', data: formData);
      ref.invalidate(authStateProvider);
    } catch (_) {
      // Local wallpaper is always preserved offline
    }
  }

  Future<void> resetWallpaper() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('chat_wallpaper_path');
    state = state.copyWith(clearWallpaper: true);

    try {
      final dio = ref.read(apiClientProvider);
      await dio.delete('auth/profile/wallpaper');
      ref.invalidate(authStateProvider);
    } catch (_) {}
  }

  Future<void> updateSetting(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);

    switch (key) {
      case 'generateLinkPreviews':
        state = state.copyWith(generateLinkPreviews: value);
        break;
      case 'useAddressBookPhotos':
        state = state.copyWith(useAddressBookPhotos: value);
        break;
      case 'keepMutedChatsArchived':
        state = state.copyWith(keepMutedChatsArchived: value);
        break;
      case 'useSystemEmojis':
        state = state.copyWith(useSystemEmojis: value);
        break;
      case 'sendWithEnter':
        state = state.copyWith(sendWithEnter: value);
        break;
      case 'printCoverPage':
        state = state.copyWith(printCoverPage: value);
        break;
    }
  }

  Future<void> updateDoubleSetting(String key, double value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(key, value);
    if (key == 'imageUploadSize') {
      state = state.copyWith(imageUploadSize: value);
    } else if (key == 'thumbnailSize') {
      state = state.copyWith(thumbnailSize: value);
    } else if (key == 'chatFontSize') {
      state = state.copyWith(chatFontSize: value);
    } else if (key == 'printFontSize') {
      state = state.copyWith(printFontSize: value.clamp(10.0, 22.0));
    }
  }

  Future<void> updateStringSetting(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, value);
    if (key == 'coloringPageFormat') {
      state = state.copyWith(coloringPageFormat: value);
    } else if (key == 'coloringPageStyle') {
      state = state.copyWith(coloringPageStyle: value);
    } else if (key == 'coloringPagePrintSize') {
      state = state.copyWith(coloringPagePrintSize: value);
    }
  }
}

final chatsSettingsProvider =
    NotifierProvider<ChatsSettingsNotifier, ChatsSettingsState>(() {
      return ChatsSettingsNotifier();
    });
