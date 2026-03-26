# Flutter Platform Features

## Table of Contents
1. [Permissions](#permissions)
2. [Camera & Image Picker](#camera--image-picker)
3. [Location & Maps](#location--maps)
4. [Local Notifications](#local-notifications)
5. [Biometric Authentication](#biometric-authentication)
6. [Platform Channels (Native Code)](#platform-channels-native-code)
7. [Share & Deep Links](#share--deep-links)
8. [In-App Purchases](#in-app-purchases)
9. [App Lifecycle](#app-lifecycle)

---

## Permissions

```yaml
dependencies:
  permission_handler: ^11.3.0
```

```dart
// core/utils/permission_helper.dart
import 'package:permission_handler/permission_handler.dart';

class PermissionHelper {
  static Future<bool> request(Permission permission) async {
    final status = await permission.status;

    if (status.isGranted) return true;
    if (status.isPermanentlyDenied) {
      // Guide user to settings
      await openAppSettings();
      return false;
    }

    final result = await permission.request();
    return result.isGranted;
  }

  static Future<bool> requestMultiple(List<Permission> permissions) async {
    final statuses = await permissions.request();
    return statuses.values.every((s) => s.isGranted);
  }
}

// Usage
Future<void> onCameraButtonPressed() async {
  final granted = await PermissionHelper.request(Permission.camera);
  if (!granted) {
    // Show rationale dialog
    return;
  }
  // Open camera
}
```

### Android — AndroidManifest.xml permissions

```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.RECORD_AUDIO" />
<uses-permission android:name="android.permission.USE_BIOMETRIC" />
<uses-permission android:name="android.permission.VIBRATE" />
<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED" />
```

### iOS — Info.plist keys

```xml
<key>NSCameraUsageDescription</key>
<string>We need camera access to take photos.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>We need photo library access to select images.</string>
<key>NSLocationWhenInUseUsageDescription</key>
<string>We need your location to show nearby content.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>We need background location for geofencing.</string>
<key>NSMicrophoneUsageDescription</key>
<string>We need microphone access to record audio.</string>
<key>NSFaceIDUsageDescription</key>
<string>Use Face ID to authenticate.</string>
```

---

## Camera & Image Picker

```yaml
dependencies:
  image_picker: ^1.1.2
  camera: ^0.10.6       # For custom camera UI
  image: ^4.1.7         # For image processing
  image_cropper: ^5.0.1 # For crop UI
```

```dart
// features/media/image_picker_service.dart
class ImagePickerService {
  final _picker = ImagePicker();

  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int imageQuality = 85,
  }) async {
    final granted = await PermissionHelper.request(
      source == ImageSource.camera ? Permission.camera : Permission.photos,
    );
    if (!granted) return null;

    return _picker.pickImage(
      source: source,
      maxWidth: maxWidth ?? 1920,
      maxHeight: maxHeight ?? 1920,
      imageQuality: imageQuality,
    );
  }

  Future<List<XFile>> pickMultipleImages({int? limit}) async {
    final granted = await PermissionHelper.request(Permission.photos);
    if (!granted) return [];

    return _picker.pickMultiImage(
      maxWidth: 1920,
      imageQuality: 85,
      limit: limit,
    );
  }

  Future<XFile?> pickVideo({
    ImageSource source = ImageSource.gallery,
    Duration? maxDuration,
  }) async {
    final permission = source == ImageSource.camera
        ? Permission.camera
        : Permission.photos;
    final granted = await PermissionHelper.request(permission);
    if (!granted) return null;

    return _picker.pickVideo(source: source, maxDuration: maxDuration);
  }

  Future<XFile?> cropImage(String imagePath) async {
    final cropped = await ImageCropper().cropImage(
      sourcePath: imagePath,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Image',
          initAspectRatio: CropAspectRatioPreset.square,
          lockAspectRatio: true,
        ),
        IOSUiSettings(minimumAspectRatio: 1.0),
      ],
    );
    return cropped != null ? XFile(cropped.path) : null;
  }
}
```

### Custom Camera with Preview

```dart
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key, required this.onCapture});
  final void Function(XFile) onCapture;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCamera = 0;
  bool _isTakingPicture = false;

  @override
  void initState() {
    super.initState();
    _initCamera();
  }

  Future<void> _initCamera() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) return;
    await _setCamera(_cameras[_selectedCamera]);
  }

  Future<void> _setCamera(CameraDescription camera) async {
    await _controller?.dispose();
    _controller = CameraController(
      camera,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    await _controller!.initialize();
    if (mounted) setState(() {});
  }

  Future<void> _takePicture() async {
    if (_isTakingPicture || _controller?.value.isTakingPicture == true) return;
    setState(() => _isTakingPicture = true);
    try {
      final image = await _controller!.takePicture();
      widget.onCapture(image);
    } finally {
      if (mounted) setState(() => _isTakingPicture = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null || !_controller!.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(child: CameraPreview(_controller!)),
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  icon: const Icon(Icons.flip_camera_ios, color: Colors.white, size: 32),
                  onPressed: () {
                    _selectedCamera = (_selectedCamera + 1) % _cameras.length;
                    _setCamera(_cameras[_selectedCamera]);
                  },
                ),
                GestureDetector(
                  onTap: _takePicture,
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    child: _isTakingPicture
                        ? const CircularProgressIndicator(color: Colors.white)
                        : null,
                  ),
                ),
                const SizedBox(width: 64),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## Location & Maps

```yaml
dependencies:
  geolocator: ^11.0.0
  google_maps_flutter: ^2.9.0   # or flutter_map for OpenStreetMap
  geocoding: ^3.0.0
```

```dart
// features/location/location_service.dart
class LocationService {
  Future<Position?> getCurrentLocation() async {
    final granted = await PermissionHelper.request(Permission.locationWhenInUse);
    if (!granted) return null;

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return null;
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
      timeLimit: const Duration(seconds: 10),
    );
  }

  Stream<Position> watchPosition({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int distanceFilter = 10,  // meters
  }) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
      ),
    );
  }

  Future<double> distanceBetween(
    double lat1, double lon1,
    double lat2, double lon2,
  ) async {
    return Geolocator.distanceBetween(lat1, lon1, lat2, lon2);
  }

  Future<List<Placemark>> getAddressFromCoordinates(
    double latitude,
    double longitude,
  ) async {
    return geocoding.placemarkFromCoordinates(latitude, longitude);
  }
}
```

---

## Local Notifications

```yaml
dependencies:
  flutter_local_notifications: ^17.2.2
  timezone: ^0.9.4
```

```dart
// core/notifications/local_notification_service.dart
class LocalNotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();

  Future<void> initialize({
    void Function(NotificationResponse)? onTap,
  }) async {
    await _plugin.initialize(
      InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false, // Request separately
          requestBadgePermission: false,
          requestSoundPermission: false,
          onDidReceiveLocalNotification: (id, title, body, payload) async {},
        ),
      ),
      onDidReceiveNotificationResponse: onTap,
    );
    await _initTimezones();
  }

  Future<void> _initTimezones() async {
    tz.initializeTimeZones();
    final timeZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZone));
  }

  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    String channelId = 'default',
  }) async {
    await _plugin.show(
      id,
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Default',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: payload,
    );
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(scheduledDate, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails('scheduled', 'Scheduled'),
      ),
      payload: payload,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelNotification(int id) => _plugin.cancel(id);
  Future<void> cancelAllNotifications() => _plugin.cancelAll();
}
```

---

## Biometric Authentication

```yaml
dependencies:
  local_auth: ^2.3.0
```

```dart
class BiometricAuthService {
  final _auth = LocalAuthentication();

  Future<bool> get isAvailable async {
    final canCheck = await _auth.canCheckBiometrics;
    final isDeviceSupported = await _auth.isDeviceSupported();
    return canCheck && isDeviceSupported;
  }

  Future<List<BiometricType>> get availableBiometrics =>
      _auth.getAvailableBiometrics();

  Future<bool> authenticate({
    String reason = 'Authenticate to continue',
    bool useSticky = false,
  }) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: AuthenticationOptions(
          stickyAuth: useSticky,
          biometricOnly: false, // Allow PIN fallback
        ),
      );
    } on PlatformException catch (e) {
      if (e.code == auth_error.notEnrolled) {
        // No biometrics enrolled
      } else if (e.code == auth_error.lockedOut) {
        // Too many attempts
      }
      return false;
    }
  }
}
```

---

## Platform Channels (Native Code)

When Flutter packages don't cover your native need, use Platform Channels.

```dart
// Dart side
class BatteryPlugin {
  static const _channel = MethodChannel('com.example.app/battery');
  static const _eventChannel = EventChannel('com.example.app/battery_stream');

  static Future<int> getBatteryLevel() async {
    try {
      final level = await _channel.invokeMethod<int>('getBatteryLevel');
      return level ?? -1;
    } on PlatformException catch (e) {
      throw BatteryException(e.message ?? 'Failed to get battery level');
    }
  }

  static Stream<int> get batteryLevelStream {
    return _eventChannel
        .receiveBroadcastStream()
        .map((event) => event as int);
  }
}
```

```kotlin
// Android — MainActivity.kt
class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.app/battery"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getBatteryLevel") {
                val batteryLevel = getBatteryLevel()
                if (batteryLevel != -1) {
                    result.success(batteryLevel)
                } else {
                    result.error("UNAVAILABLE", "Battery level not available.", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun getBatteryLevel(): Int {
        val batteryManager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
        return batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
    }
}
```

```swift
// iOS — AppDelegate.swift
@UIApplicationMain
@objc class AppDelegate: FlutterAppDelegate {
  override func application(_ application: UIApplication,
      didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {

    let controller = window?.rootViewController as! FlutterViewController
    let batteryChannel = FlutterMethodChannel(
        name: "com.example.app/battery",
        binaryMessenger: controller.binaryMessenger)

    batteryChannel.setMethodCallHandler { [weak self] (call, result) in
      guard call.method == "getBatteryLevel" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.receiveBatteryLevel(result: result)
    }

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func receiveBatteryLevel(result: FlutterResult) {
    UIDevice.current.isBatteryMonitoringEnabled = true
    let batteryLevel = Int(UIDevice.current.batteryLevel * 100)
    result(batteryLevel)
  }
}
```

---

## Share & Deep Links

```yaml
dependencies:
  share_plus: ^9.0.0
  url_launcher: ^6.3.0
```

```dart
// Sharing
await Share.share(
  'Check out this post: https://example.com/post/123',
  subject: 'Interesting Post',
);

// Share files
await Share.shareXFiles(
  [XFile(imagePath)],
  text: 'Check out this image',
);

// Open URL
Future<void> openUrl(String url) async {
  final uri = Uri.parse(url);
  if (await canLaunchUrl(uri)) {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

// Open email
Future<void> openEmail({
  required String to,
  String? subject,
  String? body,
}) async {
  final uri = Uri(
    scheme: 'mailto',
    path: to,
    queryParameters: {
      if (subject != null) 'subject': subject,
      if (body != null) 'body': body,
    },
  );
  await launchUrl(uri);
}
```

---

## App Lifecycle

```dart
class AppLifecycleObserver extends StatefulWidget {
  const AppLifecycleObserver({super.key, required this.child});
  final Widget child;

  @override
  State<AppLifecycleObserver> createState() => _AppLifecycleObserverState();
}

class _AppLifecycleObserverState extends State<AppLifecycleObserver>
    with WidgetsBindingObserver {

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        // App came to foreground — refresh data, restart timers
        break;
      case AppLifecycleState.paused:
        // App went to background — save state, pause timers
        break;
      case AppLifecycleState.inactive:
        // App inactive (phone call overlay, etc.)
        break;
      case AppLifecycleState.detached:
        // App about to be terminated
        break;
      case AppLifecycleState.hidden:
        // App hidden (Flutter 3.13+)
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
```
