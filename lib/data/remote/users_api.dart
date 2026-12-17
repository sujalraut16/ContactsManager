import 'package:dio/dio.dart';

class UsersApi {
  UsersApi({Dio? dio})
      : dio = dio ??
            Dio(BaseOptions(
              baseUrl: 'https://dummyjson.com',
              connectTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 15),
            ));

  final Dio dio;

  Future<Map<String, dynamic>> getUsers({required int limit, required int skip}) =>
      dio.get('/users', queryParameters: {'limit': limit, 'skip': skip}).then(
            (response) => Map<String, dynamic>.from(response.data as Map),
          );

  Future<List<dynamic>> searchUsers(String query) => dio
      .get('/users/search', queryParameters: {'q': query})
      .then((response) => List<dynamic>.from(response.data['users'] as List));

  Future<Map<String, dynamic>> createUser(Map<String, dynamic> payload) =>
      dio.post('/users/add', data: payload).then(
            (response) => Map<String, dynamic>.from(response.data as Map),
          );

  Future<Map<String, dynamic>> updateUser(
          int remoteId, Map<String, dynamic> payload) =>
      dio.put('/users/$remoteId', data: payload).then(
            (response) => Map<String, dynamic>.from(response.data as Map),
          );

  Future<void> deleteUser(int remoteId) =>
      dio.delete('/users/$remoteId').then((_) {});
}
