import 'package:dio/dio.dart';

import 'package:groo_damda_app/core/async/deleted_rows.dart';
import 'package:groo_damda_app/core/async/running_by_id.dart';
import 'package:groo_damda_app/core/network/silent_error_toast.dart';

import 'package:groo_damda_app/core/network/api_exception.dart';
import 'package:groo_damda_app/core/network/api_response.dart';
import 'package:groo_damda_app/features/calendar/domain/user_calendar.dart';

/// 사용자 다중 캘린더 — front `userCalendarApi` 미러.
class UserCalendarRepository {
  UserCalendarRepository(this._dio);

  static final Options _silent = Options(extra: {kSilentErrorToast: true});
  final Dio _dio;

  final _sharing = RunningById();

  /// 이 캘린더의 초대 코드를 만들거나 끄는 요청 [run] 을 한다 — 끝날 때까지 [sharingSettled] 가 기다린다.
  Future<void> whileSharing(int id, Future<void> Function() run) =>
      _sharing.run(id, run);

  /// 도는 코드 만들기 · 끄기가 끝날 때까지 기다린다 — [다시 시도] 가 방금 만든 코드를 못 보고 무효로 만들지 않게 먼저 부른다.
  Future<void> sharingSettled(int id) => _sharing.settled(id);

  Future<List<UserCalendar>> list() async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/calendar/calendars');
      return _unwrapList(res, 'calendars', UserCalendar.fromJson);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// [silent] — 실패는 폼이 맨 위 Callout 으로 알린다(요청에 kSilentErrorToast 표식을 싣는다).
  Future<UserCalendar> create({
    required String calendarName,
    String? color,
    bool silent = false,
  }) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/calendar/calendars',
        data: {'calendarName': calendarName, 'color': ?color},
        options: silent ? _silent : null,
      );
      return _unwrap(res, UserCalendar.fromJson);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 보낸 칸만 바꾼다(서버 `UpdateRequest`) — 이름만 · 색만 보낼 수 있다. [silent] 는 호출한 자리가 실패를 직접 알릴 때(폼 Callout · 스낵바).
  Future<UserCalendar> update({
    required int id,
    String? calendarName,
    String? color,
    bool silent = false,
  }) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/calendar/calendars/$id',
        data: {'calendarName': ?calendarName, 'color': ?color},
        options: silent ? _silent : null,
      );
      return _unwrap(res, UserCalendar.fromJson);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<UserCalendar> toggleVisibility(int id) async {
    try {
      final res = await _dio.patch<Map<String, dynamic>>(
        '/calendar/calendars/$id/visibility',
        options: _silent,
      );
      return _unwrap(res, UserCalendar.fromJson);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<void> delete(int id) =>
      DeletedRows.whileDeleting(RowKind.calendar, id, () async {
        try {
          await _dio.delete<void>('/calendar/calendars/$id', options: _silent);
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  /// 소유자 넘기고 나가기 — [memberId] 는 멤버 목록의 멤버 줄 id(내보내기 · 권한 바꾸기와 같은 id).
  /// 성공하면 나는 이 캘린더에서 빠진다. 받을 수 없는 멤버면 400 `CAL_020`.
  Future<void> transferOwnership(int id, int memberId) =>
      DeletedRows.whileDeleting(RowKind.calendar, id, () async {
        try {
          await _dio.post<dynamic>(
            '/calendar/calendars/$id/transfer-ownership',
            data: {'memberId': memberId},
            options: _silent,
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  /// 공유받은 캘린더에서 나가기 — 소유자는 400 `CAL_013`(넘기고 나가기를 쓴다).
  Future<void> leave(int id) =>
      DeletedRows.whileDeleting(RowKind.calendar, id, () async {
        try {
          await _dio.post<dynamic>(
            '/calendar/calendars/$id/leave',
            options: _silent,
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  // ── 공유 ──

  Future<List<CalendarMember>> members(int id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/calendar/calendars/$id/members',
      );
      return _unwrapList(res, 'members', CalendarMember.fromJson);
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<void> regenerateInviteCode(int id) async {
    try {
      await _dio.patch<dynamic>(
        '/calendar/calendars/$id/regenerate-invite-code',
        options: _silent,
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 공유 끄기 — 초대 코드를 지워 새로 참여할 수 없게 한다. 이미 참여한 멤버는 그대로다.
  Future<void> stopSharing(int id) async {
    try {
      await _dio.delete<dynamic>(
        '/calendar/calendars/$id/invite-code',
        options: _silent,
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  /// 틀린 코드 · 이미 참여는 칸 아래 오류로 알린다 — 요청에 kSilentErrorToast 표식을 싣는다(실패는 화면이 말한다).
  Future<UserCalendar> joinByCode(String inviteCode) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/calendar/calendars/join',
        data: {'inviteCode': inviteCode},
        options: _silent,
      );
      final joined = _unwrap(res, UserCalendar.fromJson);
      DeletedRows.restored(RowKind.calendar, joined.rowId);
      return joined;
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  Future<void> removeMember(int id, int memberId) =>
      DeletedRows.whileDeleting(RowKind.calendarMember, memberId, () async {
        try {
          await _dio.delete<void>(
            '/calendar/calendars/$id/member/$memberId',
            options: _silent,
          );
        } catch (e, s) {
          throwAsApiException(e, s);
        }
      });

  Future<void> changeMemberRole(int id, int memberId, String permission) async {
    try {
      await _dio.patch<dynamic>(
        '/calendar/calendars/$id/member/$memberId/role',
        data: {'permission': permission},
        options: _silent,
      );
    } catch (e, s) {
      throwAsApiException(e, s);
    }
  }

  T _unwrap<T>(
    Response<Map<String, dynamic>> res,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final body = ApiResponse<T>.fromJson(
      res.data ?? const {},
      (raw) => fromJson(raw! as Map<String, dynamic>),
    );
    if (!body.success || body.data == null) {
      throw ApiException(code: body.code, message: body.message);
    }
    return body.data!;
  }

  List<T> _unwrapList<T>(
    Response<Map<String, dynamic>> res,
    String listKey,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final body = ApiResponse<Map<String, dynamic>>.fromJson(
      res.data ?? const {},
      (raw) => raw! as Map<String, dynamic>,
    );
    if (!body.success || body.data == null) {
      throw ApiException(code: body.code, message: body.message);
    }
    final list = (body.data![listKey] as List<dynamic>?) ?? const [];
    return list
        .map((e) => fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
  }
}
