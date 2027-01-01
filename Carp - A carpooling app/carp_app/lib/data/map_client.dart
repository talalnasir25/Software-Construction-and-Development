import 'package:http/http.dart';

/// Loads the pictures of the map. One that takes too long counts as lost, so that the map can ask
/// for it again. Otherwise it could wait forever, for example after a change from Wi-Fi to mobile data.
class MapClient extends BaseClient {
  MapClient([Client? client]) : _client = client ?? Client();

  final Client _client;

  @override
  Future<StreamedResponse> send(BaseRequest request) async {
    final answer = await _client.send(request).then(Response.fromStream).timeout(const Duration(seconds: 10));
    return StreamedResponse(
      ByteStream.fromBytes(answer.bodyBytes),
      answer.statusCode,
      contentLength: answer.bodyBytes.length,
      headers: answer.headers,
    );
  }

  @override
  void close() => _client.close();
}
