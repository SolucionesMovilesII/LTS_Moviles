import '../utils/api_service.dart';
import '../utils/environment_config.dart';

class ProgressService {
  final ApiService _api = ApiService();
  String get _base => '${EnvironmentConfig.apiBaseUrl}/progress';

  Future<ApiResponse> upsertProgress({
    required int chapterId,
    required int episodeId,
    required double progress,
    required String token,
  }) {
    return _api.post(
      _base,
      token: token,
      body: {
        'chapterId': chapterId,
        'episodeId': episodeId,
        'progress': progress,
      },
    );
  }
}
