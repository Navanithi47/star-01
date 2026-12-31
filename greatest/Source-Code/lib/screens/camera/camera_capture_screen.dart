import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../models/app_settings.dart';
import '../../models/device_status.dart';
import '../../models/processing_record.dart';
import '../../providers/app_settings_provider.dart';
import '../../providers/device_provider.dart';
import '../../providers/processing_provider.dart';
import '../../services/adaptive_compression_engine.dart';
import '../../utils/formatters.dart';
import '../../widgets/empty_state.dart';

/// Built-in ClutterX camera with preview, front/rear switching, flash,
/// photo capture, and verified adaptive compression.
class CameraCaptureScreen extends ConsumerStatefulWidget {
  const CameraCaptureScreen({super.key});

  @override
  ConsumerState<CameraCaptureScreen> createState() =>
      _CameraCaptureScreenState();
}

class _CameraCaptureScreenState extends ConsumerState<CameraCaptureScreen> {
  List<CameraDescription> _cameras = const <CameraDescription>[];
  CameraController? _controller;
  int _cameraIndex = 0;
  FlashMode _flashMode = FlashMode.auto;
  bool _isInitializing = false;
  bool _isCapturing = false;
  String? _cameraError;
  String? _lastCaptureSummary;

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_initCameraIfGranted);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCameraIfGranted() async {
    final DevicePermissionsStatus permissions = ref
        .read(deviceStatusProvider)
        .permissions;
    if (!permissions.hasCamera || !permissions.isCameraGranted) return;

    setState(() {
      _isInitializing = true;
      _cameraError = null;
    });

    try {
      final List<CameraDescription> cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() {
          _cameras = const <CameraDescription>[];
          _isInitializing = false;
          _cameraError = 'No camera sensors reported by this device.';
        });
        return;
      }

      _cameras = cameras;
      await _startController(_cameras[_cameraIndex % _cameras.length]);
    } on MissingPluginException {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = 'Camera preview requires an Android or iOS device.';
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializing = false;
        _cameraError = e.description ?? 'Unable to open camera.';
      });
    }
  }

  Future<void> _startController(CameraDescription description) async {
    final CameraController? previous = _controller;
    _controller = null;
    await previous?.dispose();

    final bool limitHeavyMedia = ref
        .read(deviceStatusProvider)
        .adaptation
        .limitHeavyMedia;
    final CameraController next = CameraController(
      description,
      limitHeavyMedia ? ResolutionPreset.high : ResolutionPreset.veryHigh,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );

    await next.initialize();
    try {
      await next.setFlashMode(_flashMode);
    } catch (_) {
      // Front cameras or devices without flash may not support all modes.
    }

    if (!mounted) {
      await next.dispose();
      return;
    }

    setState(() {
      _controller = next;
      _isInitializing = false;
    });
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing) return;
    _cameraIndex = (_cameraIndex + 1) % _cameras.length;
    setState(() => _isInitializing = true);
    await _startController(_cameras[_cameraIndex]);
  }

  Future<void> _cycleFlash() async {
    final CameraController? controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final FlashMode next = switch (_flashMode) {
      FlashMode.auto => FlashMode.always,
      FlashMode.always => FlashMode.off,
      FlashMode.off => FlashMode.torch,
      FlashMode.torch => FlashMode.auto,
    };

    try {
      await controller.setFlashMode(next);
      if (mounted) {
        setState(() => _flashMode = next);
      }
    } catch (_) {
      // Ignore unsupported flash modes on front lenses.
    }
  }

  Future<void> _captureAndCompress() async {
    final CameraController? controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);

    try {
      final XFile captured = await controller.takePicture();
      final int originalBytes = await File(captured.path).length();
      final bool limitHeavyMedia = ref
          .read(deviceStatusProvider)
          .adaptation
          .limitHeavyMedia;
      final AppSettings settings = ref.read(appSettingsProvider);

      final AdaptiveCompressionResult result = await ref
          .read(devicePlatformServiceProvider)
          .compressCapturedFile(
            filePath: captured.path,
            originalBytes: originalBytes,
            quality: settings.compressionQuality,
            maxDimension: limitHeavyMedia ? 4096 : null,
          );

      final String summary;
      if (settings.clutterxCameraEnabled &&
          !result.skipped &&
          result.verified &&
          result.savedBytes > 0) {
        await ref.read(processingHistoryProvider.notifier).addRecord(
              ProcessingRecord(
                id: const Uuid().v4(),
                title: captured.name,
                operationType: 'Camera Capture (${result.outputFormat})',
                originalBytes: result.originalBytes,
                processedBytes: result.compressedBytes,
                isRecoverable: true,
                createdAt: DateTime.now(),
              ),
            );
        summary =
            'Captured & optimized ${captured.name}: saved '
            '${AppFormatters.bytes(result.savedBytes)}';
      } else {
        summary =
            'Captured ${captured.name} (${AppFormatters.bytes(originalBytes)}) '
            '• original kept';
      }

      if (mounted) {
        setState(() => _lastCaptureSummary = summary);
        messenger.showSnackBar(SnackBar(content: Text(summary)));
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Capture failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  IconData _flashIcon() {
    return switch (_flashMode) {
      FlashMode.auto => Icons.flash_auto,
      FlashMode.always => Icons.flash_on,
      FlashMode.off => Icons.flash_off,
      FlashMode.torch => Icons.highlight,
    };
  }

  @override
  Widget build(BuildContext context) {
    final DeviceStatusState deviceStatus = ref.watch(deviceStatusProvider);
    final DevicePermissionsStatus permissions = deviceStatus.permissions;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Camera'),
        actions: <Widget>[
          if (_controller != null && _controller!.value.isInitialized) ...<Widget>[
            if (deviceStatus.conditions.hasFlash)
              IconButton(
                tooltip: 'Flash: ${_flashMode.name}',
                icon: Icon(_flashIcon()),
                onPressed: _cycleFlash,
              ),
            if (_cameras.length > 1)
              IconButton(
                tooltip: 'Switch camera',
                icon: const Icon(Icons.cameraswitch_outlined),
                onPressed: _switchCamera,
              ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (!permissions.hasCamera)
            const EmptyState(
              icon: Icons.no_photography_outlined,
              title: 'No camera detected',
              message:
                  'This device does not report camera hardware. You can still '
                  'optimize existing media in Gallery Optimizer.',
            )
          else if (!permissions.isCameraGranted)
            EmptyState(
              icon: Icons.photo_camera_outlined,
              title: deviceStatus.cameraRevoked
                  ? 'Camera permission revoked'
                  : 'Camera permission needed',
              message:
                  'Allow camera access to capture items or compress photos '
                  'directly from ClutterX.',
              action: FilledButton.icon(
                onPressed: () async {
                  final DevicePermissionsStatus updated = await ref
                      .read(deviceStatusProvider.notifier)
                      .requestCamera();
                  if (updated.isCameraGranted) {
                    await _initCameraIfGranted();
                  } else if (updated.cameraState ==
                      PermissionAccessState.permanentlyDeniedOrUnrequested) {
                    await ref
                        .read(deviceStatusProvider.notifier)
                        .openAppSettings();
                  }
                },
                icon: const Icon(Icons.lock_open_outlined),
                label: const Text('Enable Camera'),
              ),
            )
          else if (_isInitializing)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 64),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_cameraError != null ||
              _controller == null ||
              !_controller!.value.isInitialized)
            EmptyState(
              icon: Icons.camera_alt_outlined,
              title: 'Camera preview unavailable',
              message:
                  _cameraError ??
                  'Tap below to initialize the ClutterX camera.',
              action: FilledButton.icon(
                onPressed: _initCameraIfGranted,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry camera'),
              ),
            )
          else ...<Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: _controller!.value.aspectRatio > 0
                    ? 1 / _controller!.value.aspectRatio
                    : 3 / 4,
                child: CameraPreview(_controller!),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _isCapturing ? null : _captureAndCompress,
              icon: _isCapturing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.camera),
              label: Text(
                _isCapturing ? 'Optimizing capture...' : 'Capture & Optimize',
              ),
            ),
            if (_lastCaptureSummary != null) ...<Widget>[
              const SizedBox(height: 12),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(_lastCaptureSummary!),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
