// Increment streak days once per day when the daily goal is reached, and persist it.

import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

//load the saved stats from shared prefs on startup:
const String kStatsPrefKey = 'user_stats_v1';

class UserStats {
  double totalPracticeMinutes;
  int sessionsCompleted;
  DateTime? lastUpdated;
  int accountPoints;

  UserStats({
    //sets the default value for a fresh install
    this.totalPracticeMinutes = 0.0,
    this.sessionsCompleted = 0,
    this.lastUpdated,
    this.accountPoints = 0,
    
  }) ;

  factory UserStats.fromJson(Map<String, dynamic> json) {
    // convert seconds to minutes from end_session to display as "xM" in the stat box
    double minutes = 0.0;
    if (json.containsKey('totalPracticeMinutes')) {
      minutes = (json['totalPracticeMinutes'] as num?)?.toDouble() ?? 0.0;
    } else if (json.containsKey('totalPracticeSeconds')) {
      final secs = (json['totalPracticeSeconds'] as num?)?.toInt() ?? 0;
      minutes = secs / 60.0;
    }
    return UserStats(
      totalPracticeMinutes: minutes,
      sessionsCompleted: json['sessionsCompleted'] ?? 0,
      
      lastUpdated: json['lastUpdated'] != null
          ? DateTime.tryParse(json['lastUpdated'] as String)
          : null,
      accountPoints: (json['accountPoints'] as num?)?.toInt() ?? 0, // NEW
      
      
    );
  }

  Map<String, dynamic> toJson() => {
        'totalPracticeMinutes': totalPracticeMinutes,
        'sessionsCompleted': sessionsCompleted,
        
        'lastUpdated': lastUpdated?.toIso8601String(),
        'accountPoints': accountPoints,
        
      };
}

class StatsService extends ChangeNotifier {
  StatsService._();
  static final StatsService instance = StatsService._();

  late SharedPreferences _prefs;
  UserStats _stats = UserStats();
  bool _initialized = false;
  UserStats get stats => _stats;
  bool get isReady => _initialized;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final raw = _prefs.getString(kStatsPrefKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        _stats = UserStats.fromJson(json.decode(raw) as Map<String, dynamic>);
      } catch (_) {
        _stats = UserStats();
      }
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _save() async {
    _stats.lastUpdated = DateTime.now();
    await _prefs.setString(kStatsPrefKey, json.encode(_stats.toJson()));
  }

  // Generic updater to refresh stats
  Future<void> update(void Function(UserStats s) mutate) async {
    mutate(_stats);
    await _save();
    notifyListeners();
  }

  // add mins to practice stat after a session
  Future<void> addPractice(Duration d) async {
    _stats.totalPracticeMinutes += d.inSeconds / 60.0;
    await _save();
    notifyListeners();
  }


  // Add account points to the stats and persist
  Future<void> addAccountPoints(int points) async {
    if (points == 0) return;
    _stats.accountPoints += points;
    await _save();
    notifyListeners();
  }

  // Reset account points
  Future<void> resetAccountPoints() async {
    _stats.accountPoints = 0;
    await _save();
    notifyListeners();
  }
}