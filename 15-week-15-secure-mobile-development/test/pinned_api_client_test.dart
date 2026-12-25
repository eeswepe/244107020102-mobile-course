import 'dart:io';

import 'package:campus_notify/app/data/pinned_api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory fixtures;
  const labels = ['primary', 'backup', 'other'];
  late List<List<int>> pins;
  late List<HttpServer> servers;
  late List<int> requests;

  setUpAll(() async {
    fixtures = await Directory.systemTemp.createTemp('campus-tls-');
    pins = [];
    servers = [];
    requests = List.filled(labels.length, 0);

    Future<void> openssl(List<String> args) async {
      final result = await Process.run(
        'openssl',
        args,
        workingDirectory: fixtures.path,
      );
      expect(result.exitCode, 0, reason: 'Pembuatan sertifikat uji gagal');
    }

    await File('${fixtures.path}/server.ext').writeAsString(
      'basicConstraints=critical,CA:FALSE\n'
      'keyUsage=critical,digitalSignature,keyEncipherment\n'
      'extendedKeyUsage=serverAuth\n'
      'subjectAltName=DNS:localhost\n',
    );
    for (final (index, label) in labels.indexed) {
      await openssl([
        'req',
        '-x509',
        '-newkey',
        'rsa:2048',
        '-nodes',
        '-days',
        '2',
        '-keyout',
        '$label-ca.key',
        '-out',
        '$label-ca.crt',
        '-subj',
        '/CN=$label',
        '-addext',
        'basicConstraints=critical,CA:TRUE',
        '-addext',
        'keyUsage=critical,keyCertSign,cRLSign',
      ]);
      await openssl([
        'req',
        '-new',
        '-newkey',
        'rsa:2048',
        '-nodes',
        '-keyout',
        '$label.key',
        '-out',
        '$label.csr',
        '-subj',
        '/CN=localhost',
      ]);
      await openssl([
        'x509',
        '-req',
        '-in',
        '$label.csr',
        '-CA',
        '$label-ca.crt',
        '-CAkey',
        '$label-ca.key',
        '-CAcreateserial',
        '-out',
        '$label.crt',
        '-days',
        '2',
        '-extfile',
        'server.ext',
      ]);
      final certificate = '${fixtures.path}/$label.crt';
      final key = '${fixtures.path}/$label.key';
      final ca = File('${fixtures.path}/$label-ca.crt');
      await File(certificate)
          .writeAsString(await ca.readAsString(), mode: FileMode.append);
      final server = await HttpServer.bindSecure(
        InternetAddress.loopbackIPv4,
        0,
        SecurityContext()
          ..useCertificateChain(certificate)
          ..usePrivateKey(key),
      );
      server.listen((request) async {
        requests[index]++;
        if (request.uri.path == '/redirect') {
          request.response
            ..statusCode = HttpStatus.temporaryRedirect
            ..headers.set(HttpHeaders.locationHeader, '/target');
        } else {
          request.response.write('ok');
        }
        await request.response.close();
      });
      servers.add(server);
      if (index < 2) pins.add(await ca.readAsBytes());
    }
  });

  tearDownAll(() async {
    for (final server in servers) {
      await server.close(force: true);
    }
    await fixtures.delete(recursive: true);
  });

  Uri origin(int index, {String host = 'localhost'}) =>
      Uri(scheme: 'https', host: host, port: servers[index].port);

  Dio client(Uri uri) {
    final dio = buildPinnedApiClient(uri, pins);
    addTearDown(() => dio.close(force: true));
    return dio;
  }

  test(
    'menerima sertifikat utama dan cadangan pada hostname yang cocok',
    () async {
      expect((await client(origin(0)).get<String>('/')).data, 'ok');
      expect((await client(origin(1)).get<String>('/')).data, 'ok');
    },
  );

  test(
    'menolak sertifikat yang tidak dipercaya dan hostname yang salah',
    () async {
      final before = [...requests];
      await expectLater(
        client(origin(2)).get<String>('/'),
        throwsA(isA<DioException>()),
      );
      await expectLater(
        client(origin(0, host: '127.0.0.1')).get<String>('/'),
        throwsA(isA<DioException>()),
      );
      expect(requests, before);
    },
  );

  test(
    'menolak HTTP, origin lain dan redirect sebelum request lanjutan',
    () async {
      expect(
        () => buildPinnedApiClient(origin(0).replace(scheme: 'http'), pins),
        throwsArgumentError,
      );
      expect(
        () => buildPinnedApiClient(origin(0), pins.take(1).toList()),
        throwsArgumentError,
      );
      final before = [...requests];
      final dio = client(origin(0));
      await expectLater(
        dio.get<String>(origin(1).toString()),
        throwsA(isA<DioException>()),
      );
      final response = await dio.get<String>(
        '/redirect',
        options: Options(followRedirects: true, validateStatus: (_) => true),
      );
      expect(response.statusCode, 307);
      expect(requests, [before[0] + 1, before[1], before[2]]);
    },
  );
}
