import 'package:dio/dio.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/career.dart';
import '../models/daily_batch.dart';
import '../models/decision.dart';
import '../models/me_stats.dart';
import '../models/reveal.dart';

/// A non-2xx answer from the M.O.A.T. API, mapped to the 05 §6 error envelope.
///
/// The body is `{ "error": { "code", "message", "detail" } }` per the spec;
/// the FastAPI default `{ "detail": "…" }` (what the backend emits for its
/// HTTPExceptions today) is accepted too, so the message is always readable.
class KapApiException implements Exception {
  const KapApiException({required this.statusCode, this.code, required this.message});

  final int? statusCode;
  final String? code; // maskinlesbar kode, f.eks. DAILY_ALREADY_PLAYED
  final String message;

  @override
  String toString() => message;
}

/// `GET /v1/daily` → 404: no live daily batch right now (backend:
/// «Ingen aktiv daglig runde»). An expected state, not an error.
///
/// `code` defaults to `NO_DAILY` (docs/i18n.md's error table) but takes
/// whatever code the 05 §6 envelope actually sent, so a future rename on the
/// backend doesn't silently stop matching the localized message lookup.
class NoDailyRoundException extends KapApiException {
  const NoDailyRoundException({required super.message, super.code = 'NO_DAILY'})
    : super(statusCode: 404);
}

/// Submit → `409 DAILY_ALREADY_PLAYED` (05 §4.3: «for daily: ingen tidligere
/// submittet sesjon (ellers `409` + eksisterende resultat)»). Carries the
/// stored [reveal] when the body includes it; the UI shows it instead of an
/// error (06 §5).
class AlreadyPlayedException extends KapApiException {
  const AlreadyPlayedException({required super.message, this.reveal})
    : super(statusCode: 409, code: 'DAILY_ALREADY_PLAYED');

  final Reveal? reveal;
}

/// Thin HTTP client for the M.O.A.T. backend.
///
/// CP 2.2: every request carries the Supabase JWT (05 §3); a 401 triggers one
/// silent re-auth + retry before surfacing the error. CP 4.2: non-2xx answers
/// become typed [KapApiException]s so screens can branch on the expected
/// states (no daily round, already played) instead of showing raw errors.
class ApiClient {
  ApiClient({Dio? dio, String baseUrl = defaultBaseUrl, this.tokenProvider})
    : _dio = dio ?? Dio(BaseOptions(baseUrl: baseUrl)) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _token();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          // Utløpt/ugyldig sesjon: forny én gang og prøv kallet på nytt.
          if (error.response?.statusCode == 401 && tokenProvider == null) {
            try {
              await _reauthenticate();
              handler.resolve(await _dio.fetch(error.requestOptions));
              return;
            } catch (_) {
              /* fall gjennom til feilen */
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  /// Test seam: overrides the Supabase session lookup.
  final Future<String?> Function()? tokenProvider;

  /// The player's current UI language, sent as `?lang=` on every request the
  /// 05 §6 contract localizes (docs/i18n.md). Screens keep this in sync with
  /// [Localizations.localeOf] before calling [getDaily]/[submitBatch];
  /// `en` is the default when nothing has set it.
  String lang = 'en';

  Future<String?> _token() async {
    if (tokenProvider != null) return tokenProvider!();
    try {
      return Supabase.instance.client.auth.currentSession?.accessToken;
    } catch (_) {
      return null; // Supabase ikke initialisert (tester) -> uautentisert
    }
  }

  Future<void> _reauthenticate() async {
    final auth = Supabase.instance.client.auth;
    if (auth.currentSession != null) {
      await auth.refreshSession();
    } else {
      await auth.signInAnonymously();
    }
  }

  /// Dev default. The iOS simulator and the macOS desktop build both reach the
  /// host machine at `127.0.0.1`. An Android emulator would use `10.0.2.2`, and
  /// a physical device would need the Mac's LAN IP — handled when we get there.
  static const String defaultBaseUrl = kApiBaseUrl;

  final Dio _dio;

  /// The base URL all requests resolve against (exposed for sanity tests).
  String get baseUrl => _dio.options.baseUrl;

  /// Calls `GET /health` and returns the `status` field (e.g. "ok").
  Future<String> health() async {
    final response = await _dio.get<Map<String, dynamic>>('/health');
    return response.data?['status'] as String? ?? 'unknown';
  }

  /// Fetches today's anonymized daily round (05 §4.1), or — if the user has
  /// already submitted today — the stored result with `already_played: true`.
  ///
  /// Throws [NoDailyRoundException] on 404, [KapApiException] otherwise.
  Future<DailyBatch> getDaily() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/v1/daily',
        queryParameters: {'lang': lang},
      );
      return DailyBatch.fromJson(response.data!);
    } on DioException catch (e) {
      final err = _mapError(e);
      if (err.statusCode == 404) {
        throw NoDailyRoundException(message: err.message, code: err.code ?? 'NO_DAILY');
      }
      throw err;
    }
  }

  /// Fetches streak, history and today's played-state (05 §4.5).
  Future<MeStats> getStats() async {
    try {
      final response = await _dio.get<Map<String, dynamic>>('/v1/me/stats');
      return MeStats.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Career> getCareer() => _career(() => _dio.get('/v1/career'));

  /// Buys an item for the office and returns the career as it is afterwards.
  Future<Career> buy(String item) =>
      _career(() => _dio.post('/v1/office/buy', data: {'item': item}));

  Future<Career> _career(Future<Response<Map<String, dynamic>>> Function() call) async {
    try {
      return Career.fromJson((await call()).data!);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// The next unplayed round on an open career level.
  Future<DailyBatch> getLevelRound(int level) => _round('/v1/levels/$level/next');

  /// A finished round with its files and answers.
  Future<DailyBatch> getResult(int batchId) => _round('/v1/batches/$batchId/result');

  Future<DailyBatch> _round(String path) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(path, queryParameters: {'lang': lang});
      return DailyBatch.fromJson(response.data!);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// Submits the round's choices and returns the reveal — the only way the
  /// client ever obtains names/tickers/alpha (05 §4.3, §5).
  ///
  /// Throws [AlreadyPlayedException] on `409 DAILY_ALREADY_PLAYED` (with the
  /// stored reveal when the body carries one), [KapApiException] otherwise.
  Future<Reveal> submitBatch(int batchId, List<Decision> decisions) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/v1/batches/$batchId/submit',
        queryParameters: {'lang': lang},
        data: {
          'choices': [for (final d in decisions) d.toJson()],
        },
      );
      return Reveal.fromJson(response.data!);
    } on DioException catch (e) {
      final err = _mapError(e);
      if (err.statusCode == 409) {
        final reveal = _revealFrom(e.response?.data);
        if (err.code == 'DAILY_ALREADY_PLAYED' || reveal != null) {
          throw AlreadyPlayedException(message: err.message, reveal: reveal);
        }
      }
      throw err;
    }
  }

  /// Maps a Dio failure to [KapApiException], reading both the 05 §6 envelope
  /// (`error.code` / `error.message`) and FastAPI's default `detail` string.
  static KapApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    String? code;
    String? message;
    if (data is Map) {
      final error = data['error'];
      if (error is Map) {
        code = error['code'] as String?;
        message = error['message'] as String?;
      }
      final detail = data['detail'];
      if (message == null && detail is String) message = detail;
    }
    message ??= status == null
        ? 'Fikk ikke kontakt med serveren.'
        : 'Serveren svarte med feil ($status).';
    return KapApiException(statusCode: status, code: code, message: message);
  }

  /// The stored reveal on a 409 body. 05 §4.3 says «409 + eksisterende
  /// resultat» and §6 puts structured data under `error.detail`, so the reveal
  /// is looked for there first (assumption: `detail` *is* the reveal object).
  /// A reveal at the top level of the body is accepted as a fallback. Returns
  /// null when neither parses — the caller then re-fetches `/v1/daily`.
  static Reveal? _revealFrom(Object? data) {
    if (data is! Map) return null;
    final candidates = <Object?>[
      if (data['error'] is Map) (data['error'] as Map)['detail'],
      if (data['detail'] is Map) data['detail'],
      data,
    ];
    for (final c in candidates) {
      if (c is Map && c.containsKey('session_id') && c.containsKey('cards')) {
        try {
          return Reveal.fromJson(Map<String, dynamic>.from(c));
        } catch (_) {
          // malformed -> try next candidate
        }
      }
    }
    return null;
  }
}
