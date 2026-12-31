import 'package:clutterx/models/device_status.dart';
import 'package:clutterx/providers/device_provider.dart';
import 'package:clutterx/screens/camera/camera_capture_screen.dart';
import 'package:clutterx/services/device_platform_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _NoCameraPlatformService extends DevicePlatformService {
  @override
  Future<DevicePermissionsStatus> getPermissionsStatus() async {
    return const DevicePermissionsStatus(
      sdkInt: 34,
      hasCamera: true,
      cameraState: PermissionAccessState.denied,
      mediaState: PermissionAccessState.granted,
      mediaImagesGranted: true,
      mediaVideoGranted: true,
    );
  }
}

void main() {
  testWidgets('CameraCaptureScreen prompts when camera permission is denied', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          devicePlatformServiceProvider.overrideWithValue(
            _NoCameraPlatformService(),
          ),
        ],
        child: const MaterialApp(home: CameraCaptureScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Camera permission needed'), findsOneWidget);
    expect(find.text('Enable Camera'), findsOneWidget);
  });
}
