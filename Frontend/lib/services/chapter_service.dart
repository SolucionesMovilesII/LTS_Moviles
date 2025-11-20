import '../utils/api_service.dart';
import '../utils/environment_config.dart';

class ChaptersService {
  final ApiService _api = ApiService();
  String get _base => '${EnvironmentConfig.apiBaseUrl}/vocab';

  Future<ApiResponse> getChapters({required String token}) {
    return _api.get('$_base/chapters', token: token);
  }

  Future<ApiResponse> getChapterVocabulary({
    required int chapterId,
    required String token,
  }) {
    return _api.get('$_base/chapters/$chapterId/vocabulary', token: token);
  }
}
