import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Klien untuk origin HTTPS milik kampus. Sertifikat primer dan cadangan
/// berasal dari operator backend, melalui saluran rilis yang tepercaya.
Dio buildPinnedApiClient(Uri origin, List<List<int>> trustedCertificates) {
  if (origin.scheme != 'https' ||
      origin.host.isEmpty ||
      origin.userInfo.isNotEmpty ||
      origin.hasQuery ||
      origin.hasFragment ||
      (origin.path.isNotEmpty && origin.path != '/')) {
    throw ArgumentError('Origin API harus HTTPS');
  }
  if (trustedCertificates.length < 2) {
    throw ArgumentError('Sertifikat primer dan cadangan diperlukan');
  }

  final context = SecurityContext(withTrustedRoots: false);
  for (final certificate in trustedCertificates) {
    context.setTrustedCertificatesBytes(certificate);
  }

  return Dio(
      BaseOptions(
        baseUrl: origin.origin,
        followRedirects: false,
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
      ),
    )
    ..httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => HttpClient(context: context),
    )
    ..interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final target = options.uri;
          if (target.scheme != 'https' ||
              target.userInfo.isNotEmpty ||
              target.origin != origin.origin) {
            return handler.reject(DioException(requestOptions: options));
          }
          options.followRedirects = false;
          handler.next(options);
        },
      ),
    );
}
