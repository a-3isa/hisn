import 'package:flutter/material.dart';
import 'package:hisn/services/storage_service.dart';
import 'package:quran_library/quran_library.dart';

class FullQuran extends StatefulWidget {
  final int pageNumber;
  final int ayahUQNum;
  const FullQuran({
    super.key,
    required this.pageNumber,
    required this.ayahUQNum,
  });

  @override
  State<FullQuran> createState() => _FullQuranState();
}

class _FullQuranState extends State<FullQuran> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 50), () {
      QuranLibrary().jumpToAyah(widget.pageNumber, widget.ayahUQNum);
    });
    QuranCtrl.instance.onSaveLastRead =
        ({required int surah, required int ayah, required int page}) async {
          await StorageService.saveLastReadPosition(
            surah: surah,
            ayah: ayah,
            page: page,
          );
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Marked as last read')),
            );
          }
        };
  }

  @override
  Widget build(BuildContext context) {
    return QuranLibraryScreen(
      parentContext: context,
      isDark: true,
      showAyahBookmarkedIcon: true,
      appLanguageCode: 'en',
      // ayahIconColor: Colors.teal,
      // backgroundColor: Colors.white,
      // textColor: Colors.black,
      isFontsLocal: false,
      // tafsirStyle:
      //     TafsirStyle.defaults(isDark: false, context: context).copyWith(
      //   widthOfBottomSheet: 500,
      //   heightOfBottomSheet: MediaQuery.sizeOf(context).height * 0.9,
      //   changeTafsirDialogHeight: MediaQuery.sizeOf(context).height * 0.9,
      //   changeTafsirDialogWidth: 400,
      // ),
      // anotherMenuChild:
      //     const Icon(Icons.play_arrow_outlined, size: 28, color: Colors.teal),
      // anotherMenuChildOnTap: (ayah) {
      //   // SurahAudioController.instance.state.currentAyahUnequeNumber =
      //   //     ayah.ayahUQNumber;
      //   AudioCtrl.instance
      //       .playAyah(context, ayah.ayahUQNumber, playSingleAyah: true);
      //   log('Another Menu Child Tapped: ${ayah.ayahUQNumber}');
      // },
      // secondMenuChild:
      //     const Icon(Icons.playlist_play, size: 28, color: Colors.teal),
      // secondMenuChildOnTap: (ayah) {
      //   // SurahAudioController.instance.state.currentAyahUnequeNumber =
      //   //     ayah.ayahUQNumber;
      //   AudioCtrl.instance
      //       .playAyah(context, ayah.ayahUQNumber, playSingleAyah: false);
      //   log('Second Menu Child Tapped: ${ayah.ayahUQNumber}');
      // },
    );
  }
}
