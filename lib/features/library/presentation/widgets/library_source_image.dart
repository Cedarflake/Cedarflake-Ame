import "dart:async";
import "dart:ui" as ui;

import "package:flutter/animation.dart";
import "package:flutter/foundation.dart";
import "package:flutter/painting.dart";

import "../../application/library_source_read_scheduler.dart";
import "../../application/ports/library_source_reader.dart";
import "../../domain/library_models.dart";
import "../coordination/library_viewer_source_state.dart";
import "library_source_image_stream.dart";

typedef LibrarySourceBufferLoader =
    Future<ui.ImmutableBuffer> Function(String path);

class LibrarySourceImage extends ImageProvider<LibrarySourceImage> {
  LibrarySourceImage(
    LibraryAsset asset, {
    this.retryGeneration = 0,
    required this._scheduler,
    Animation<double>? openingPreview,
    LibraryViewerOpening? opening,
    LibrarySourceBufferLoader? bufferLoader,
  }) : _asset = asset,
       _lifetime = _SourceImageReadLifetime(openingPreview, opening),
       _bufferLoader = bufferLoader ?? ui.ImmutableBuffer.fromFilePath,
       sourceVersion = (
         rootId: asset.rootId,
         scanId: asset.activeScanId,
         locationId: asset.locationId,
         path: asset.sourcePath,
         fileSize: asset.fileSize,
         modifiedUnixMs: asset.modifiedUnixMs,
         identityScheme: asset.fileIdentity?.scheme,
         identityValue: asset.fileIdentity?.value,
         revision: asset.sourceRevision,
         generation: asset.sourceGeneration,
       );

  final LibraryAsset _asset;
  final LibrarySourceReadScheduler _scheduler;
  final LibrarySourceBufferLoader _bufferLoader;
  final _SourceImageReadLifetime _lifetime;
  final ({
    String rootId,
    String scanId,
    String locationId,
    String path,
    BigInt fileSize,
    int modifiedUnixMs,
    String? identityScheme,
    String? identityValue,
    LibrarySourceRevisionEvidence? revision,
    BigInt generation,
  })
  sourceVersion;
  final int retryGeneration;

  void cancel() => _lifetime.cancel();

  @override
  Future<LibrarySourceImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    LibrarySourceImage key,
    ImageDecoderCallback decode,
  ) => createLibrarySourceImageStream(
    codec: _load(decode),
    isRetired: () => _lifetime.isCancelled,
    debugLabel: _asset.locationId,
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    try {
      _lifetime.checkCurrent();
      final lease = await _lifetime.acquire(_scheduler.request(_asset));
      ui.ImmutableBuffer? buffer;
      try {
        try {
          _lifetime.checkCurrent();
          buffer = await _bufferLoader(lease.sourcePath);
        } finally {
          // Flutter owns a copy when fromFilePath completes; only then can the
          // native namespace/source guard be released, even after disposal.
          await lease.close();
        }
        _lifetime.checkCurrent();
        if (_lifetime.waitForPreview() case final ready?) {
          await ready;
          _lifetime.checkCurrent();
        }
      } on Object {
        buffer?.dispose();
        rethrow;
      }
      return await decode(buffer);
    } on Object {
      _lifetime.checkCurrent();
      scheduleMicrotask(() {
        if (!_lifetime.isCancelled) {
          PaintingBinding.instance.imageCache.evict(this);
        }
      });
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LibrarySourceImage &&
      identical(_scheduler, other._scheduler) &&
      _bufferLoader == other._bufferLoader &&
      sourceVersion == other.sourceVersion &&
      retryGeneration == other.retryGeneration;

  @override
  int get hashCode =>
      Object.hash(_scheduler, _bufferLoader, sourceVersion, retryGeneration);
}

class _SourceImageReadLifetime {
  _SourceImageReadLifetime(this._openingPreview, this._opening);

  Animation<double>? _openingPreview;
  final LibraryViewerOpening? _opening;
  Completer<void>? _waiting;
  LibrarySourceReadRequest? request;
  bool _cancelled = false;

  bool get isCancelled => _cancelled || (request?.isCancelled ?? false);

  Future<LibrarySourceReadLease> acquire(LibrarySourceReadRequest read) async {
    request = read;
    final recover = _opening?.takeRecovery();
    try {
      return await read.lease;
    } on LibrarySourceReadFailure catch (error) {
      if (!isCancelled && error.code == "viewer_source_superseded") {
        await recover?.call();
      }
      rethrow;
    }
  }

  void cancel() {
    _cancelled = true;
    request?.cancel();
    _resumeDecode();
  }

  void _resumeDecode() {
    _waiting?.complete();
    _waiting = null;
  }

  // Large texture uploads compete with the moving thumbnail. Only the first
  // decode can wait, and a stalled animation must not block the original.
  Future<void>? waitForPreview() {
    final flight = _openingPreview;
    _openingPreview = null;
    if (flight == null) return null;
    bool moving() =>
        flight.status == AnimationStatus.forward && flight.value < 0.99;
    if (!moving()) return null;

    final ready = _waiting = Completer<void>();
    void tick() {
      if (!moving()) _resumeDecode();
    }

    flight.addListener(tick);
    final limit = Timer(const Duration(milliseconds: 200), _resumeDecode);
    return ready.future.whenComplete(() {
      limit.cancel();
      flight.removeListener(tick);
    });
  }

  void checkCurrent() {
    if (isCancelled) {
      throw const LibrarySourceReadFailure(
        "viewer_source_superseded",
        "The selected original-image source is no longer visible",
      );
    }
  }
}
