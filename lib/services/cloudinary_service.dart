import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';

class CloudinaryService {
  final Dio _dio = Dio();

  static const String _cloudName = 'kyji63hj';
  static const String _uploadPreset = 'waylora_profile';

  Future<String> uploadProfileImage(XFile image) async {
    try {
      final fileSize = await image.length();

      if(fileSize > 5 * 1024 * 1024) {
        throw Exception('Image size must not exceed 5 MB');
      }

      final extension = image.name.split('.').last.toLowerCase();

      const allowedExtensions = ['jpg', 'jpeg', 'png', 'webp'];

      if (!allowedExtensions.contains(extension)) {
        throw Exception('Unsupported image format.');
      }

      final formData = FormData.fromMap({
        'upload_preset': _uploadPreset,
        'folder': 'waylora/profiles',
        'file': await MultipartFile.fromFile(
          image.path,
          filename: image.name
        ),
      });

      final response = await _dio.post(
          'https://api.cloudinary.com/v1_1/$_cloudName/image/upload',
        data: formData
      );

      final imageUrl = response.data['secure_url'];

      if(imageUrl == null || imageUrl.toString().isEmpty) {
        throw Exception('Cloudinary did not return an image url');
      }

      return imageUrl.toString();
    } on DioException catch (e) {
      final message = e.response?.data?['error']?['message'];

      throw Exception(
        message ?? 'Failed to upload image. Please try again.'
      );
    }
  }
}