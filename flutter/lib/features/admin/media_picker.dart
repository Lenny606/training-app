import 'package:image_picker/image_picker.dart';

/// The one place that touches the `image_picker` plugin, so widget tests can
/// run without platform channels.
abstract interface class MediaPicker {
  /// Whether this platform can open a camera. Browsers without one hide the
  /// camera buttons.
  bool get supportsCamera;

  /// Empty when the user cancels.
  Future<List<XFile>> pickFiles();

  Future<XFile?> takePhoto();

  Future<XFile?> recordVideo();
}

class ImagePickerMediaPicker implements MediaPicker {
  ImagePickerMediaPicker([ImagePicker? picker])
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  bool get supportsCamera => _picker.supportsImageSource(ImageSource.camera);

  @override
  Future<List<XFile>> pickFiles() => _picker.pickMultipleMedia();

  @override
  Future<XFile?> takePhoto() => _picker.pickImage(source: ImageSource.camera);

  @override
  Future<XFile?> recordVideo() => _picker.pickVideo(source: ImageSource.camera);
}
