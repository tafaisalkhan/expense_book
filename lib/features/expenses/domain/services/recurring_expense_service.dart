import 'dart:convert';

import 'package:myexpence/core/database/app_database.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/expenses/domain/models/recurring_expense.dart';
import 'package:uuid/uuid.dart';
import 'package:sqflite/sqflite.dart';

class RecurringExpenseService {
  final AppDatabase appDatabase;
  const RecurringExpenseService(this.appDatabase);

  Future<void> saveSchedule({
    required Expense template,
    required RecurrenceFrequency frequency,
    required int intervalDays,
    String? existingScheduleId,
  }) async {
    final db = await appDatabase.database;
    final now = DateTime.now();
    final scheduleId = existingScheduleId ?? const Uuid().v4();
    final firstDue =
        _firstDueDate(template.expenseDate, frequency, intervalDays);
    final schedule = RecurringExpense(
      uuid: scheduleId,
      templateJson:
          jsonEncode(template.copyWith(id: null).toMap()..remove('id')),
      frequency: frequency,
      intervalDays: intervalDays.clamp(1, 365),
      dayOfMonth: frequency == RecurrenceFrequency.monthly
          ? DateTime.parse(template.expenseDate).day
          : null,
      nextDueDate: _isoDate(firstDue),
      createdAt: now.toIso8601String(),
      updatedAt: now.toIso8601String(),
    );
    await db.insert('recurring_expenses', schedule.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> disableSchedule(String scheduleId) async {
    await setScheduleActive(scheduleId, false);
  }

  Future<void> setScheduleActive(String scheduleId, bool isActive) async {
    final db = await appDatabase.database;
    await db.update(
      'recurring_expenses',
      {
        'isActive': isActive ? 1 : 0,
        'updatedAt': DateTime.now().toIso8601String(),
      },
      where: 'uuid = ?',
      whereArgs: [scheduleId],
    );
  }

  /// Updates the amount of a pending recurring expense AND updates the
  /// recurring schedule's templateJson so future months use the new rate,
  /// without touching any previously approved/saved expenses.
  Future<void> updatePendingAmountAndTemplate({
    required String expenseUuid,
    String? scheduleId,
    required double newAmount,
  }) async {
    final db = await appDatabase.database;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'expenses',
      {'amount': newAmount, 'updatedAt': now},
      where: 'uuid = ?',
      whereArgs: [expenseUuid],
    );
    if (scheduleId != null && scheduleId.isNotEmpty) {
      final rows = await db.query(
        'recurring_expenses',
        columns: ['templateJson'],
        where: 'uuid = ?',
        whereArgs: [scheduleId],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final map = Map<String, dynamic>.from(
            jsonDecode(rows.first['templateJson'] as String) as Map);
        map['amount'] = newAmount;
        await db.update(
          'recurring_expenses',
          {'templateJson': jsonEncode(map), 'updatedAt': now},
          where: 'uuid = ?',
          whereArgs: [scheduleId],
        );
      }
    }
  }

  /// When a user skips/rejects a recurring expense, reschedule its nextDueDate
  /// to tomorrow so it appears again the next day instead of waiting for the
  /// full recurrence interval (unless the schedule is disabled).
  Future<void> scheduleNextDayRetry(String scheduleId) async {
    final db = await appDatabase.database;
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    await db.update(
      'recurring_expenses',
      {
        'nextDueDate': _isoDate(tomorrow),
        'updatedAt': now.toIso8601String(),
      },
      where: 'uuid = ? AND isActive = 1',
      whereArgs: [scheduleId],
    );
  }

  /// Ensures at most one PENDING occurrence exists per active recurring schedule.
  /// If the user has not approved/skipped the previous pending occurrence, the
  /// same single pending expense stays shown (no duplicates stacked across days)
  /// until the user approves, skips, or disables the recurring schedule.
  Future<int> generateDueExpenses({DateTime? through}) async {
    final db = await appDatabase.database;
    final end = DateTime(
        through?.year ?? DateTime.now().year,
        through?.month ?? DateTime.now().month,
        through?.day ?? DateTime.now().day);
    final rows = await db.query('recurring_expenses', where: 'isActive = 1');
    var created = 0;

    for (final row in rows) {
      final schedule = RecurringExpense.fromMap(row);
      var due = DateTime.parse(schedule.nextDueDate);
      DateTime? latestDue;
      while (!due.isAfter(end)) {
        latestDue = due;
        due = _nextDate(due, schedule);
      }

      if (latestDue == null) continue;

      final latestIso = _isoDate(latestDue);
      final existingPending = await db.query(
        'expenses',
        columns: ['id', 'uuid'],
        where:
            "recurringOccurrenceId LIKE ? AND status = 'PENDING' AND isDeleted = 0",
        whereArgs: ['${schedule.uuid}:%'],
        limit: 1,
      );

      if (existingPending.isNotEmpty) {
        // Keep the single existing pending expense (no duplicate) and refresh its date.
        await db.update(
          'expenses',
          {
            'expenseDate': latestIso,
            'updatedAt': DateTime.now().toIso8601String(),
          },
          where: 'id = ?',
          whereArgs: [existingPending.first['id']],
        );
      } else {
        final templateMap =
            Map<String, dynamic>.from(jsonDecode(schedule.templateJson) as Map);
        templateMap.remove('id');
        templateMap['uuid'] = const Uuid().v4();
        templateMap['expenseDate'] = latestIso;
        templateMap['createdAt'] = DateTime.now().toIso8601String();
        templateMap['updatedAt'] = DateTime.now().toIso8601String();
        templateMap['status'] = 'PENDING';
        templateMap['isDeleted'] = 0;
        templateMap['recurringOccurrenceId'] = '${schedule.uuid}:$latestIso';
        try {
          final insertedId = await db.insert('expenses', templateMap,
              conflictAlgorithm: ConflictAlgorithm.ignore);
          if (insertedId != 0) created++;
        } catch (_) {}
      }

      await db.update(
        'recurring_expenses',
        {
          'nextDueDate': _isoDate(due),
          'updatedAt': DateTime.now().toIso8601String()
        },
        where: 'uuid = ?',
        whereArgs: [schedule.uuid],
      );
    }
    return created;
  }

  static DateTime _firstDueDate(
      String selectedDate, RecurrenceFrequency frequency, int interval) {
    final date = DateTime.parse(selectedDate);
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    if (date.isAfter(normalizedToday)) return date;
    if (frequency == RecurrenceFrequency.monthly) {
      return _safeMonthDate(
          normalizedToday.year, normalizedToday.month + 1, date.day);
    }
    return date.add(Duration(
        days: frequency == RecurrenceFrequency.daily
            ? 1
            : interval.clamp(1, 365)));
  }

  static DateTime _nextDate(DateTime date, RecurringExpense schedule) {
    if (schedule.frequency == RecurrenceFrequency.monthly) {
      return _safeMonthDate(
          date.year, date.month + 1, schedule.dayOfMonth ?? date.day);
    }
    return date.add(Duration(
        days: schedule.frequency == RecurrenceFrequency.daily
            ? 1
            : schedule.intervalDays));
  }

  static DateTime _safeMonthDate(int year, int month, int day) {
    final first = DateTime(year, month, 1);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(first.year, first.month, day.clamp(1, lastDay));
  }

  static String _isoDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
