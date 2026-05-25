part of '../../audio.dart';

extension SurahUi on AudioCtrl {
  Future<bool> changeAudioSource() {
    final token = ++state.audioOperationToken;
    final previousOperation = state.audioOperationQueue.catchError((_) {});

    final operation = previousOperation.then((_) async {
      if (state.isDisposed || token != state.audioOperationToken) return false;

      try {
        await safeAudioStop('changeAudioSource pre-stop');
        if (state.isDisposed || token != state.audioOperationToken) {
          return false;
        }

        final source = state
                .isSurahDownloadedByNumber(state.currentAudioListSurahNum.value)
                .value
            ? AudioSource.file(
                localSurahFilePath,
                tag: mediaItem,
              )
            : AudioSource.uri(
                Uri.parse(urlSurahFilePath),
                tag: mediaItem,
              );

        await state.audioPlayer.setAudioSource(source);
        return !state.isDisposed && token == state.audioOperationToken;
      } on PlayerInterruptedException catch (e, s) {
        _handleAudioOperationFailure('changeAudioSource interrupted', e, s);
        return false;
      } on PlatformException catch (e, s) {
        _handleAudioOperationFailure('changeAudioSource platform error', e, s);
        return false;
      } catch (e, s) {
        _handleAudioOperationFailure('changeAudioSource failed', e, s);
        return false;
      }
    });

    state.audioOperationQueue = operation.then((_) {}).catchError((_) {});
    return operation;
  }

  Future<void> playCurrentSurahIfCurrent(int token) async {
    if (state.isDisposed || token != state.audioOperationToken) return;
    try {
      await safeAudioPlay('current surah play');
    } on PlayerInterruptedException catch (e, s) {
      _handleAudioOperationFailure('play interrupted', e, s);
    } on PlatformException catch (e, s) {
      _handleAudioOperationFailure('play platform error', e, s);
    } catch (e, s) {
      _handleAudioOperationFailure('play failed', e, s);
    }
  }

  void _handleAudioOperationFailure(
      String message, Object error, StackTrace s) {
    state.isPlaying.value = false;
    log('$message: $error', name: 'SurahUi', stackTrace: s);
  }

  Future<void> selectSurahFromList(
    BuildContext context,
    int index, {
    bool autoPlay = false,
    SurahAudioStyle? style,
  }) async {
    final isConnected = InternetConnectionController.instance.isConnected;
    if (isConnected || state.isSurahDownloadedByNumber(index + 1).value) {
      state.isPlayingSurahsMode = true;
      disableSurahAutoNextListener();
      state.cancelAllSubscriptions();

      state.selectedSurahIndex.value = index;

      final sourceChanged = await changeAudioSource();
      update(['CollSurahName']);

      if (autoPlay) {
        enableSurahAutoNextListener();
        enableSurahPositionSaving();
        state.isPlaying.value = true;
        if (sourceChanged) {
          await playCurrentSurahIfCurrent(state.audioOperationToken);
        } else {
          state.isPlaying.value = false;
        }
      }
    } else {
      ToastUtils().showToast(
        context,
        style?.noInternetConnectionText ?? 'لا يوجد اتصال بالإنترنت',
      );
    }
  }

  Future<void> changeSurahReadersOnTap(BuildContext context, int index) async {
    await state.stopAllAudio();

    state.box.write(StorageConstants.surahReaderIndex, index);
    state.surahReaderIndex.value = index;

    await initializeSurahDownloadStatus();
    await changeAudioSource();

    update(['change_surah_reader']);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> changeAyahReadersOnTap(BuildContext context, int index) async {
    state.box.write(
      StorageConstants.ayahAudioPlayerSound,
      ReadersConstants.activeAyahReaders[index].readerNamePath,
    );
    state.box.write(StorageConstants.ayahReaderIndex, index);
    state.ayahReaderIndex.value = index;
    Navigator.of(context).pop();
    update(['change_ayah_reader']);
    await _updateDownloadedAyahsMap();
    if (context.mounted) {
      state.isPlaying.value
          ? playAyah(
              context,
              state.currentAyahUniqueNumber.value,
              playSingleAyah: state.playSingleAyahOnly,
            )
          : null;
    }
  }

  void lastListenSurahOnTap({
    required BuildContext context,
    SurahAudioStyle? style,
  }) {
    final isConnected = InternetConnectionController.instance.isConnected;
    if (isConnected ||
        state
            .isSurahDownloadedByNumber(state.currentAudioListSurahNum.value)
            .value) {
      state.isPlayingSurahsMode = true;
      enableSurahAutoNextListener();
      enableSurahPositionSaving();
      loadLastSurahAndPosition();
      unawaited(playCurrentSurahIfCurrent(state.audioOperationToken));
      state.isSheetOpen.value = true;
    } else {
      ToastUtils().showToast(
        context,
        style?.noInternetConnectionText ?? 'لا يوجد اتصال بالإنترنت',
      );
    }
  }
}
