import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import '../core/models.dart';
import '../core/phone.dart';

/// Device notifications for bid alerts. `PushService` (Firebase) implements it
/// in the app; it is absent in tests and in builds without Firebase setup.
abstract class PushBridge {
  /// Whether this build and platform can receive app notifications.
  bool get supported;

  /// Asks for notification permission if needed and registers this device
  /// for the signed-in user. Returns whether notifications are allowed.
  Future<bool> enable();

  /// Re-registers this device when permission was already given (after
  /// sign-in or a language change, so alerts arrive in the right language).
  Future<void> refresh();

  /// Stops alerts for the signed-in user on this device (before sign-out).
  Future<void> detach();

  /// The screen to open for the notification that launched the app, once.
  String? takeLaunchRoute();
}

/// Cloud-sync outcome for one bid's saved financial data.
/// [local]: saved on this device only (not signed in) — never shown as
/// a plain "Saved" success. [failed]: signed in, but the write to
/// Supabase did not go through; the in-memory data is kept and the UI
/// should offer a retry, never silently treat this as saved.
enum AnalyticsSyncStatus { local, syncing, synced, failed }

/// One message in a Saathi conversation: 'user' or 'model'.
class SaathiTurn {
  final String role;
  final String text;
  const SaathiTurn(this.role, this.text);
  Map<String, String> toJson() => {'role': role, 'text': text};
}

/// Why Saathi could not answer: sign_in_required, daily_limit,
/// not_configured, model_unavailable, no_answer or unavailable.
class SaathiException implements Exception {
  final String code;
  const SaathiException(this.code);
  @override
  String toString() => 'SaathiException($code)';
}

class AppStore extends ChangeNotifier {
  final SharedPreferences prefs;
  final SupabaseClient? client;
  PushBridge? push;
  Map<String, dynamic> data = {};
  List<Map<String, dynamic>> queue = [];
  List<Map<String, dynamic>> benchmarks = [];
  List<Map<String, dynamic>> outcomes = [];
  Map<String, dynamic> alertPreferences = {};
  List<Map<String, dynamic>> bidNotifications = [];
  String? alertsError;

  // ─────────────────── Bid Comparison Selection ───────────────────────────
  /// Up to 3 bids the user has toggled into the comparison tray.
  final List<Map<String, dynamic>> compareSelection = [];

  bool inCompare(Map<String, dynamic> bid) {
    final id = bid['source_id'] as String? ?? bid['id'] as String? ?? '';
    return compareSelection.any(
      (b) => (b['source_id'] ?? b['id'] ?? '') == id,
    );
  }

  /// Returns true if the bid was added, false if removed or tray is full.
  bool toggleCompare(Map<String, dynamic> bid) {
    if (inCompare(bid)) {
      final id = bid['source_id'] as String? ?? bid['id'] as String? ?? '';
      compareSelection.removeWhere(
        (b) => (b['source_id'] ?? b['id'] ?? '') == id,
      );
      notifyListeners();
      return false;
    }
    if (compareSelection.length >= 3) return false;
    compareSelection.add(bid);
    notifyListeners();
    return true;
  }

  void clearCompare() {
    compareSelection.clear();
    notifyListeners();
  }

  /// Official GeM YouTube videos saved by the server (scripts/gem_videos.py),
  /// newest first: weekly bulletins for Home and News, and the other uploads
  /// (kind `tip`, `learning` or `story`) for Trainings and News.
  List<Map<String, dynamic>> bulletins = [];
  List<Map<String, dynamic>> gemVideos = [];
  bool gemVideosLoading = false;
  bool gemVideosFailed = false;

  /// Platform-wide active bids on GeM (fetched on init; null while loading or failed).
  int? gemActiveBids;

  /// Bids closing within the next 2 days on GeM (fetched on init; null while loading or failed).
  int? gemDeadlinesCount;

  /// Live GeM bids that match this user's alert keywords (null until loaded).
  int? matchingBidsCount;

  /// Matching bids closing within the next 7 days (null until loaded).
  int? closingSoonCount;

  // ── Saved Bids ────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> savedBids = [];
  Set<String> _savedBidIds = {};
  bool _togglingBid = false;

  int get savedBidsCount => savedBids.length;

  bool isSaved(Map<String, dynamic> bid) {
    final id = bid['source_id'] as String? ?? bid['id'] as String? ?? '';
    return _savedBidIds.contains(id);
  }

  Future<void> loadSavedBids() async {
    if (client == null || !signedIn) return;
    try {
      final rows = await client!
          .from('saved_bids')
          .select()
          .eq('user_id', currentUser!.id)
          .order('saved_at', ascending: false) as List<dynamic>;
      savedBids = List<Map<String, dynamic>>.from(rows);
      _savedBidIds = {
        for (final r in savedBids)
          (r['source_id'] as String? ?? ''),
      }..remove('');
      notifyListeners();
    } catch (_) {}
    await purgeExpiredAnalytics();
  }

  /// Deletes saved bids (and their analytics rows) whose closing deadline
  /// passed more than 5 days ago. Called automatically by [loadSavedBids].
  Future<void> purgeExpiredAnalytics() async {
    final cutoff = DateTime.now().subtract(const Duration(days: 5));
    final expired =
        savedBids.where((r) {
          final b = Map<String, dynamic>.from(r['bid_data'] as Map? ?? r);
          final c = DateTime.tryParse(b['closes_at'] as String? ?? '');
          return c != null && c.isBefore(cutoff);
        }).toList();

    if (expired.isEmpty) return;
    for (final r in expired) {
      final sid = (r['source_id'] as String? ?? '').trim();
      if (sid.isEmpty) continue;
      savedBids.removeWhere((x) => x['source_id'] == sid);
      _savedBidIds.remove(sid);
      analyticsData.removeWhere((x) => x['source_id'] == sid);
      if (client != null && signedIn) {
        final uid = currentUser!.id;
        try {
          await client!
              .from('saved_bids')
              .delete()
              .eq('user_id', uid)
              .eq('source_id', sid);
        } catch (_) {}
        try {
          await client!
              .from('tender_analytics_data')
              .delete()
              .eq('user_id', uid)
              .eq('source_id', sid);
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  Future<bool> toggleSavedBid(Map<String, dynamic> bid) async {
    if (client == null || !signedIn) return false;
    if (_togglingBid) return isSaved(bid);
    final sourceId = bid['source_id'] as String? ?? bid['id'] as String? ?? '';
    if (sourceId.isEmpty) return false;
    _togglingBid = true;
    try {
    if (_savedBidIds.contains(sourceId)) {
      // Remove
      _savedBidIds.remove(sourceId);
      savedBids.removeWhere((r) => r['source_id'] == sourceId);
      notifyListeners();
      try {
        await client!
            .from('saved_bids')
            .delete()
            .eq('user_id', currentUser!.id)
            .eq('source_id', sourceId);
      } catch (_) {
        // Revert on error
        await loadSavedBids();
      }
      return false;
    } else {
      // Add (optimistic)
      _savedBidIds.add(sourceId);
      final row = {
        'user_id': currentUser!.id,
        'source_id': sourceId,
        'bid_data': bid,
        'saved_at': DateTime.now().toIso8601String(),
      };
      savedBids.insert(0, row);
      notifyListeners();
      try {
        await client!.from('saved_bids').upsert(row, onConflict: 'user_id,source_id');
        await loadSavedBids(); // sync server timestamp
      } catch (_) {
        // Revert on error
        await loadSavedBids();
      }
      return true;
    }
    } finally {
      _togglingBid = false;
    }
  }

  // ── Tender Analytics Data ──────────────────────────────────────────────────
  List<Map<String, dynamic>> analyticsData = [];

  /// Cloud-sync state per `source_id`, surfaced by the Financial tab so a
  /// signed-in user can see — and retry — a save that reached this device
  /// but never reached Supabase. Never conflated with "saved": [local]
  /// means durable only on this device, not synced.
  final Map<String, AnalyticsSyncStatus> analyticsSyncStatus = {};

  Future<void> loadAnalyticsData() async {
    if (client == null || !signedIn) return;
    try {
      final rows = await client!
          .from('tender_analytics_data')
          .select()
          .eq('user_id', currentUser!.id) as List<dynamic>;
      analyticsData = List<Map<String, dynamic>>.from(rows);
      notifyListeners();
    } catch (_) {}
  }

  /// Saves a bid's financial data. Always updates [analyticsData]
  /// immediately so the UI never loses what the user typed. Returns
  /// `true` only when the write is durably confirmed in Supabase —
  /// `false` covers both "not signed in" (saved on this device only,
  /// [AnalyticsSyncStatus.local]) and a genuine write failure while
  /// signed in ([AnalyticsSyncStatus.failed]), which callers should
  /// surface with a retry, never as a silent success.
  Future<bool> saveAnalyticsDatum(
    String sourceId,
    Map<String, dynamic> data,
  ) async {
    final row = {
      'user_id': currentUser?.id ?? '',
      'source_id': sourceId,
      ...data,
      'updated_at': DateTime.now().toIso8601String(),
    };
    final idx = analyticsData.indexWhere((r) => r['source_id'] == sourceId);
    if (idx >= 0) {
      analyticsData[idx] = {...analyticsData[idx], ...row};
    } else {
      analyticsData.add(row);
    }
    if (client == null || !signedIn) {
      analyticsSyncStatus[sourceId] = AnalyticsSyncStatus.local;
      notifyListeners();
      return false;
    }
    analyticsSyncStatus[sourceId] = AnalyticsSyncStatus.syncing;
    notifyListeners();
    try {
      await client!
          .from('tender_analytics_data')
          .upsert(row, onConflict: 'user_id,source_id');
      analyticsSyncStatus[sourceId] = AnalyticsSyncStatus.synced;
      notifyListeners();
      return true;
    } catch (_) {
      // In-memory data is kept exactly as entered — never reverted just
      // because the cloud write failed.
      analyticsSyncStatus[sourceId] = AnalyticsSyncStatus.failed;
      notifyListeners();
      return false;
    }
  }

  Map<String, dynamic> getAnalyticsDatum(String sourceId) {
    return analyticsData.firstWhere(
      (r) => r['source_id'] == sourceId,
      orElse: () => <String, dynamic>{},
    );
  }

  /// Estimated contract value of the user's open matched bids closing in the
  /// next 10 days (IST), from `my_open_bids_value`. Null until loaded.
  /// [completeValue] sums only bids with every item priced; [partialValue]
  /// is the priced part of the rest and is never added to it.
  /// [pending], [failed] and [noPrice] split the not-complete bids so a
  /// bid that was never valued is never shown as ₹0.
  ({
    int open,
    int complete,
    int incomplete,
    int pending,
    int failed,
    int noPrice,
    double completeValue,
    double partialValue,
  })?
  openBidsValue;

  Timer? _gemStatsTimer;

  List<Map<String, dynamic>> gemVideosOf(Set<String> kinds) => [
    for (final video in gemVideos)
      if (kinds.contains(video['kind'])) video,
  ];
  bool? googleAvailable;
  bool? emailAvailable;
  String? authError;
  String status = '';

  /// Date range (7, 30 or 90 days) shared by every Insights screen. Not
  /// persisted — a fresh session starts on 30 days.
  int insightsDays = 30;
  bool syncing = false;
  bool _loadedCloud = false;
  bool _syncAgain = false;
  bool _deleting = false;
  Completer<void>? _syncDone;
  StreamSubscription<AuthState>? _authSubscription;
  bool _handlingAuth = false;
  Future<void>? _authReady;
  final sessionId = const Uuid().v4();
  AppStore(this.prefs, {this.client}) {
    _read();
  }
  String get storageKey =>
      'saathi.v1.${client?.auth.currentUser?.id ?? 'guest'}';
  bool get hi => data['language'] == 'hi';
  String get language => data['language'] as String? ?? 'en';
  bool get consent => data['researchConsent'] == true;

  /// Whether this device has ever completed the welcome/language
  /// onboarding flow. Device-scoped (not per-account) so a returning
  /// user never sees the "Get started" welcome screen again.
  bool get hasOnboarded => prefs.getBool('saathi.v1.onboarded') ?? false;

  /// Whether this device has already played the language screen's
  /// multilingual greeting tour (see LanguagePage). Device-scoped, like
  /// [hasOnboarded]: a fresh "Start onboarding again" plays it once more,
  /// but simply navigating back and forth within one run does not.
  bool get hasSeenGreetingIntro =>
      prefs.getBool('saathi.v1.seenGreetingIntro') ?? false;

  Future<void> markGreetingIntroSeen() async {
    if (hasSeenGreetingIntro) return;
    await prefs.setBool('saathi.v1.seenGreetingIntro', true);
  }

  bool get signedIn => client?.auth.currentUser != null;
  bool get configured => client != null;
  User? get currentUser => client?.auth.currentUser;
  bool get hasContactDetails =>
      normalizeWhatsapp(alertPreferences['whatsapp_number'] as String? ?? '') !=
      null;
  int get unreadAlerts =>
      bidNotifications.where((n) => n['read_at'] == null).length;
  bool get pushSupported => push?.supported ?? false;

  /// What the business sells, as bid-matching keywords. The saved alert
  /// preferences win; the onboarding copy covers a save still pending.
  List<String> get bidKeywords => List<String>.from(
    alertPreferences.containsKey('keywords')
        ? alertPreferences['keywords'] ?? const []
        : profile['bidKeywords'] ?? const [],
  );

  // ── GeM category (Level 1 / Level 2 from onboarding) ───────────────────────
  String? get gemIndustry => profile['gemIndustry'] as String?;
  String? get gemCategoryName => profile['gemCategoryName'] as String?;
  String? get gemCategoryLink => profile['gemCategoryLink'] as String?;
  String? get gemCategoryQuadrant => profile['gemCategoryQuadrant'] as String?;

  bool get seenQuadrantPopup =>
      prefs.getBool('saathi.v1.seenQuadrantPopup') ?? false;
  Future<void> markQuadrantPopupSeen() =>
      prefs.setBool('saathi.v1.seenQuadrantPopup', true);

  // ── Financial quick-input popup ──────────────────────────────────────────
  bool get seenFinancialQuickInput =>
      prefs.getBool('saathi.v1.seenFinancialQuickInput') ?? false;
  Future<void> markFinancialQuickInputSeen() =>
      prefs.setBool('saathi.v1.seenFinancialQuickInput', true);

  double get defaultQuickSP =>
      prefs.getDouble('saathi.v1.defaultQuickSP') ?? 0.0;
  double get defaultQuickCP =>
      prefs.getDouble('saathi.v1.defaultQuickCP') ?? 0.0;
  Future<void> setQuickDefaults(double sp, double cp) async {
    await prefs.setDouble('saathi.v1.defaultQuickSP', sp);
    await prefs.setDouble('saathi.v1.defaultQuickCP', cp);
  }
  Map<String, dynamic> section(String key) =>
      Map<String, dynamic>.from(data[key] as Map? ?? {});
  List<String> get completed => List<String>.from(data['completed'] ?? []);
  List<bool> get checklist =>
      List<bool>.from(data['checklist'] ?? List.filled(steps.length, false));
  String t(String en, String hindi, {Map<String, String>? vars}) {
    var out = tr(language, en, hindi);
    if (vars != null) {
      for (final entry in vars.entries) {
        out = out.replaceAll('{${entry.key}}', entry.value);
      }
    }
    return out;
  }

  void _read() {
    try {
      data = Map<String, dynamic>.from(
        jsonDecode(prefs.getString(storageKey) ?? '{}'),
      );
      queue = List<Map<String, dynamic>>.from(
        (jsonDecode(prefs.getString('$storageKey.events') ?? '[]') as List).map(
          (e) => Map<String, dynamic>.from(e),
        ),
      );
    } catch (_) {
      data = {};
      queue = [];
      status = 'local_recovery';
    }
  }

  Future<void> initialize() async {
    if (client != null) {
      _authSubscription ??= client!.auth.onAuthStateChange.listen(
        (change) {
          if (change.event == AuthChangeEvent.signedIn &&
              change.session != null) {
            unawaited(_adoptAuthenticatedSession());
          } else if (change.event == AuthChangeEvent.signedOut) {
            _loadedCloud = false;
            outcomes = [];
            alertPreferences = {};
            bidNotifications = [];
            openBidsValue = null;
            _read();
            notifyListeners();
          }
        },
        onError: (Object error) {
          authError = 'Sign-in could not be completed. Please try again.';
          notifyListeners();
        },
      );
      unawaited(checkAuthProviders());
    }
    final ref = Uri.base.queryParameters['ref'];
    if (ref != null && RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(ref)) {
      data['referral'] ??= ref;
    }
    if (signedIn) {
      await restoreCloud();
      await loadAlerts();
    }
    unawaited(loadGemStats());
    _gemStatsTimer = Timer.periodic(
      const Duration(hours: 2),
      (_) => unawaited(loadGemStats()),
    );
    event('page_view', page: 'home');
    await persist();
    if (client != null) {
      try {
        benchmarks = List<Map<String, dynamic>>.from(
          await client!.from('benchmarks').select().eq('published', true),
        );
        notifyListeners();
      } catch (_) {
        /* No invented fallback benchmarks. */
      }
    }
  }

  Future<void> persist() async {
    await prefs.setString(storageKey, jsonEncode(data));
    await prefs.setString('$storageKey.events', jsonEncode(queue));
  }

  void setInsightsDays(int days) {
    if (insightsDays == days) return;
    insightsDays = days;
    notifyListeners();
  }

  void setLanguage(String value) {
    data['language'] = value;
    unawaited(persist());
    notifyListeners();
    // Notifications are written in the device's registered language.
    if (signedIn) unawaited(push?.refresh());
  }

  /// Whether the seller says their business is already listed on GeM —
  /// asked once during onboarding, right after language. Informational
  /// only for now; nothing downstream branches on it yet.
  bool get alreadyOnGem => data['alreadyOnGem'] == true;

  void setAlreadyOnGem(bool value) {
    data['alreadyOnGem'] = value;
    unawaited(persist());
    notifyListeners();
  }

  /// Free-form answers collected across the "not yet on GeM" onboarding
  /// walkthrough (name, business details, readiness checks). One bag
  /// rather than a field per screen — this is preparation input, not
  /// verified identity data (no PAN/Aadhaar numbers are ever asked for).
  ///
  /// Onboarding step 13 (FlowExperienceDetailPage) stores
  ///   profile['pastOrderCount']      — raw String, e.g. "5"
  ///   profile['pastOrderValueRange'] — turnover-band key, e.g. 'under10L'
  ///                                    (a TOTAL-value band, not per-order ₹)
  // TODO(prefill-revenue-prior-orders): Wire the Revenue form's
  // priorOrdersCount/priorOrdersValue prefill once onboarding stores
  // pastOrderCount as an int and pastOrderValueRange as a per-order rupee
  // amount.  The current band-key format is incompatible with RevenueResult's
  // int/double fields and must not be mapped by guessing a midpoint.
  Map<String, dynamic> get profile =>
      Map<String, dynamic>.from(data['profile'] as Map? ?? {});

  void setProfile(String key, dynamic value) {
    data['profile'] = {...profile, key: value};
    save();
  }

  // ─────────────────────── Module Trainings ────────────────────────
  // Video-learning state for the Module Trainings section (6 modules of
  // official GeM videos). Lives under profile['videoTraining'] so it
  // round-trips through persist()/sync() alongside the rest of the
  // profile — no new table, no new sync path.
  //
  // Shape:
  //   {
  //     'watched':         ['videoId', ...],        // unique list
  //     'saved':           ['videoId', ...],
  //     'lastVideoId':     'XCRwD-sqELE',
  //     'lastWatchedAt':   ISO 8601 UTC timestamp,
  //     'streakDays':      3,                       // consecutive-day run
  //     'streakLastDate':  'YYYY-MM-DD',            // last day watched
  //     'quizPassed':      ['trn-m1', 'trn-m3'],
  //     'dismissedNudges': {'welcome': ISO ts, ...}, // auto-expires at 24h
  //   }
  //
  // All reads defensively copy — callers mutate copies, never the backing
  // map (the pattern used by `profile` above).

  Map<String, dynamic> get trainingState =>
      Map<String, dynamic>.from(profile['videoTraining'] as Map? ?? {});

  void _setTrainingState(Map<String, dynamic> next) {
    setProfile('videoTraining', next);
  }

  /// Videos the user has marked watched. Preserves insertion order so a
  /// "recently watched" view stays stable.
  List<String> get trainingWatched =>
      List<String>.from(trainingState['watched'] as List? ?? const []);

  /// Videos the user has bookmarked.
  List<String> get trainingSaved =>
      List<String>.from(trainingState['saved'] as List? ?? const []);

  /// Modules whose quiz the user has passed.
  List<String> get trainingQuizPassed =>
      List<String>.from(trainingState['quizPassed'] as List? ?? const []);

  int get trainingStreakDays => (trainingState['streakDays'] as int?) ?? 0;

  String? get trainingLastVideoId => trainingState['lastVideoId'] as String?;

  /// Record that the user tapped the "Watched" tick for [videoId]. Updates
  /// the streak if today extends it, resets to 1 if there is a gap, keeps
  /// the counter still if the user already watched something today.
  void markVideoWatched(String videoId) {
    final state = trainingState;
    final watched = List<String>.from(state['watched'] as List? ?? const []);
    if (!watched.contains(videoId)) watched.add(videoId);

    final todayLocal = _todayLocalIsoDate();
    final lastDate = state['streakLastDate'] as String?;
    var streak = (state['streakDays'] as int?) ?? 0;
    if (lastDate == null) {
      streak = 1;
    } else if (lastDate == todayLocal) {
      // Same day — streak unchanged.
      if (streak == 0) streak = 1;
    } else if (lastDate == _yesterdayLocalIsoDate()) {
      streak += 1;
    } else {
      streak = 1;
    }

    _setTrainingState({
      ...state,
      'watched': watched,
      'lastVideoId': videoId,
      'lastWatchedAt': DateTime.now().toUtc().toIso8601String(),
      'streakDays': streak,
      'streakLastDate': todayLocal,
    });
    event('video_watched', page: 'trainings', props: {'videoId': videoId});
  }

  /// Un-tick a video. The streak and lastVideoId are kept untouched; the
  /// user hasn't lost a watch, they've only revised the tick.
  void unmarkVideoWatched(String videoId) {
    final state = trainingState;
    final watched = List<String>.from(state['watched'] as List? ?? const [])
      ..remove(videoId);
    _setTrainingState({...state, 'watched': watched});
    event('video_unwatched', page: 'trainings', props: {'videoId': videoId});
  }

  /// Flip the bookmark state for [videoId]. Returns the new saved flag.
  bool toggleVideoSaved(String videoId) {
    final state = trainingState;
    final saved = List<String>.from(state['saved'] as List? ?? const []);
    final nowSaved = !saved.contains(videoId);
    if (nowSaved) {
      saved.add(videoId);
    } else {
      saved.remove(videoId);
    }
    _setTrainingState({...state, 'saved': saved});
    event(
      nowSaved ? 'video_saved' : 'video_unsaved',
      page: 'trainings',
      props: {'videoId': videoId},
    );
    return nowSaved;
  }

  /// Mark a module's post-video quiz as passed. Idempotent.
  void markQuizPassed(String moduleId, {int? score, int? total}) {
    final state = trainingState;
    final passed = List<String>.from(state['quizPassed'] as List? ?? const []);
    if (!passed.contains(moduleId)) passed.add(moduleId);
    _setTrainingState({...state, 'quizPassed': passed});
    event(
      'module_quiz_passed',
      page: moduleId,
      props: {'score': score, 'total': total},
    );
  }

  /// Dismiss an in-app nudge. The nudge stays hidden for 24h, then is
  /// recomputed and shown again if its condition still holds.
  void dismissTrainingNudge(String nudgeId) {
    final state = trainingState;
    final dismissed = Map<String, dynamic>.from(
      state['dismissedNudges'] as Map? ?? const {},
    );
    dismissed[nudgeId] = DateTime.now().toUtc().toIso8601String();
    _setTrainingState({...state, 'dismissedNudges': dismissed});
    event(
      'training_nudge_dismissed',
      page: 'trainings',
      props: {'id': nudgeId},
    );
  }

  /// Timestamp (UTC ISO) that [nudgeId] was last dismissed, or null if
  /// never dismissed.
  DateTime? trainingNudgeDismissedAt(String nudgeId) {
    final dismissed = trainingState['dismissedNudges'] as Map? ?? const {};
    final raw = dismissed[nudgeId];
    if (raw is! String) return null;
    return DateTime.tryParse(raw);
  }

  // Helpers kept private so callers never do local-vs-UTC date math by hand.
  static String _todayLocalIsoDate() {
    final d = DateTime.now().toUtc();
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  static String _yesterdayLocalIsoDate() {
    final d = DateTime.now().toUtc().subtract(const Duration(days: 1));
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  Future<void> completeOnboarding() async {
    await prefs.setBool('saathi.v1.onboarded', true);
    notifyListeners();
  }

  /// Lets a returning user step back through the welcome/language
  /// screens again (e.g. to review them, or switch language from
  /// scratch) without reinstalling the app.
  Future<void> resetOnboarding() async {
    await prefs.setBool('saathi.v1.onboarded', false);
    await prefs.setBool('saathi.v1.seenGreetingIntro', false);
    notifyListeners();
  }

  void setConsent(bool value) {
    data['researchConsent'] = value;
    data['consentVersion'] = '2026-09-09';
    if (!value) queue.clear();
    event('consent_granted');
    save();
  }

  void event(
    String name, {
    String? page,
    Map<String, dynamic> props = const {},
  }) {
    if (!consent) return;
    queue.add({
      'id': const Uuid().v4(),
      'session_id': sessionId,
      'event_name': name,
      'page': page,
      'referral_code': data['referral'],
      'occurred_at': DateTime.now().toUtc().toIso8601String(),
      'properties': props,
      'rule_version': ruleVersion,
    });
    if (queue.length > 1000) queue.removeAt(0);
    unawaited(persist());
  }

  void save() {
    data['updatedAt'] = DateTime.now().toUtc().toIso8601String();
    unawaited(persist());
    notifyListeners();
    unawaited(sync());
  }

  void complete(String key, Map<String, dynamic> values) {
    data[key] = {
      ...values,
      'calculatedAt': DateTime.now().toUtc().toIso8601String(),
      'ruleVersion': ruleVersion,
    };
    data['completed'] = {...completed, key}.toList();
    if (key == 'eligibility') {
      final c = checklist;
      c[0] = values['pan'] == true && values['bank'] == true;
      c[1] = values['gst'] == 'yes';
      c[2] = values['udyam'] == true;
      data['checklist'] = c;
    }
    // Dependent projections must be recalculated after an upstream edit.
    if (['eligibility', 'revenue', 'pricing'].contains(key)) {
      data.remove('roi');
      data['completed'] = completed.where((e) => e != 'roi').toList();
    }
    event('tool_completed', page: key);
    if (key == 'eligibility' && values['interested'] == false) {
      event('disqualified_by_choice', page: key);
    }
    save();
  }

  void check(int index, bool value) {
    final c = checklist;
    c[index] = value;
    data['checklist'] = c;
    event(
      'tracker_updated',
      page: 'tracker',
      props: {'step': index, 'done': value},
    );
    save();
  }

  String get nextTool {
    for (final key in ['eligibility', 'revenue', 'pricing', 'roi']) {
      if (!completed.contains(key)) return key;
    }
    return 'tracker';
  }

  Future<void> checkAuthProviders() async {
    if (client == null) return;
    const url = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_ANON_KEY');
    if (url.isEmpty || key.isEmpty) return;
    try {
      final response = await http
          .get(Uri.parse('$url/auth/v1/settings'), headers: {'apikey': key})
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final settings = jsonDecode(response.body) as Map;
        final providers = settings['external'] as Map? ?? {};
        googleAvailable = providers['google'] == true;
        emailAvailable = providers['email'] == true;
        notifyListeners();
      }
    } catch (_) {
      // An unavailable preflight never implies that a provider is disabled.
    }
  }

  Future<void> sendOtp(String email, {bool shouldCreateUser = true}) async {
    if (client == null) throw StateError('Supabase is not configured');
    await _stashGuestState();
    await client!.auth.signInWithOtp(
      email: email.trim(),
      shouldCreateUser: shouldCreateUser,
    );
  }

  Future<void> verifyOtp(String email, String token) async {
    if (client == null) throw StateError('Supabase is not configured');
    await client!.auth.verifyOTP(
      email: email.trim(),
      token: token.trim(),
      type: OtpType.email,
    );
    await _adoptAuthenticatedSession();
  }

  Future<void> signInWithPassword(String email, String password) async {
    if (client == null) throw StateError('Supabase is not configured');
    await _stashGuestState();
    await client!.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    await _adoptAuthenticatedSession();
  }

  /// Returns true when email confirmation is required before signing in.
  Future<bool> signUpWithPassword(String email, String password) async {
    if (client == null) throw StateError('Supabase is not configured');
    await _stashGuestState();
    final response = await client!.auth.signUp(
      email: email.trim(),
      password: password,
    );
    if (response.session == null) return true;
    await _adoptAuthenticatedSession();
    return false;
  }

  Future<void> resendSignupCode(String email) async {
    if (client == null) throw StateError('Supabase is not configured');
    await client!.auth.resend(type: OtpType.signup, email: email.trim());
  }

  Future<void> sendPasswordReset(String email) async {
    // Reuse the in-app email-code flow so recovery needs no browser callback
    // or separate recovery template. Only an existing account may receive it.
    await sendOtp(email, shouldCreateUser: false);
  }

  Future<void> verifyPasswordReset(String email, String token) async {
    await verifyOtp(email, token);
  }

  Future<void> updatePassword(String password) async {
    if (client == null) throw StateError('Supabase is not configured');
    await client!.auth.updateUser(UserAttributes(password: password));
  }

  /// Starts Supabase's Google OAuth flow. Web returns to the current origin;
  /// Android returns through the app-owned custom scheme declared in the
  /// manifest. Supabase uses PKCE and restores the resulting session.
  Future<bool> signInWithGoogle() async {
    if (client == null) throw StateError('Supabase is not configured');
    if (googleAvailable == false) {
      throw StateError('Google sign-in is not enabled');
    }
    await _stashGuestState();
    return client!.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb
          ? Uri.base.replace(query: '', fragment: '/auth').toString()
          : 'com.bid2scale.app://login-callback/',
      authScreenLaunchMode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      queryParams: const {'prompt': 'select_account'},
    );
  }

  Future<void> _stashGuestState() async {
    if (signedIn) return;
    await prefs.setString(
      'saathi.auth.pending_guest',
      jsonEncode({'data': data, 'queue': queue}),
    );
  }

  Future<void> _adoptAuthenticatedSession() async {
    if (!signedIn) return;
    if (_handlingAuth) return _authReady!;
    final done = Completer<void>();
    _authReady = done.future;
    _handlingAuth = true;
    try {
      Map<String, dynamic> guest = {};
      List<Map<String, dynamic>> guestQueue = [];
      final pending = prefs.getString('saathi.auth.pending_guest');
      if (pending != null) {
        try {
          final decoded = Map<String, dynamic>.from(jsonDecode(pending));
          guest = Map<String, dynamic>.from(decoded['data'] as Map? ?? {});
          guestQueue = List<Map<String, dynamic>>.from(
            (decoded['queue'] as List? ?? []).map(
              (e) => Map<String, dynamic>.from(e as Map),
            ),
          );
        } catch (_) {
          // A malformed hand-off is ignored; account/cloud state still loads.
        }
      }
      _read();
      if (data.isEmpty && guest.isNotEmpty) {
        data = guest;
        queue = guestQueue;
      }
      _loadedCloud = false;
      await restoreCloud();
      await loadAlerts();
      // A device keeps its token across accounts; point it at this one.
      unawaited(push?.refresh());
      await prefs.remove('saathi.auth.pending_guest');
      await prefs.remove('saathi.v1.guest');
      await prefs.remove('saathi.v1.guest.events');
      await persist();
      await sync();
      notifyListeners();
    } finally {
      _handlingAuth = false;
      done.complete();
    }
  }

  Future<void> restoreCloud() async {
    if (!signedIn) return;
    try {
      final row = await client!
          .from('profiles')
          .select('state')
          .eq('id', client!.auth.currentUser!.id)
          .maybeSingle();
      final remote = Map<String, dynamic>.from(row?['state'] ?? {});
      if (remote.isNotEmpty &&
          (remote['updatedAt'] as String? ?? '').compareTo(
                data['updatedAt'] as String? ?? '',
              ) >
              0) {
        data = remote;
      }
      _loadedCloud = true;
      outcomes = List<Map<String, dynamic>>.from(
        await client!.from('outcomes').select(),
      );
      await persist();
    } catch (_) {
      status = 'offline';
    }
    notifyListeners();
  }

  Future<void> sync() async {
    if (!signedIn || _deleting) return;
    if (syncing) {
      _syncAgain = true;
      return _syncDone!.future;
    }
    syncing = true;
    _syncDone = Completer<void>();
    notifyListeners();
    try {
      if (!_loadedCloud) {
        await restoreCloud();
        if (!_loadedCloud) return;
      }
      do {
        _syncAgain = false;
        final id = client!.auth.currentUser!.id;
        final snapshot = jsonDecode(jsonEncode(data));
        await client!.from('profiles').upsert({
          'id': id,
          'state': snapshot,
          'research_consent': consent,
        });
        if (consent && queue.isNotEmpty) {
          final batch = queue.take(100).toList();
          await client!
              .from('funnel_events')
              .upsert(
                batch.map((e) => {...e, 'user_id': id}).toList(),
                onConflict: 'id',
                ignoreDuplicates: true,
              );
          final sent = batch.map((e) => e['id']).toSet();
          queue.removeWhere((e) => sent.contains(e['id']));
          if (queue.isNotEmpty) _syncAgain = true;
        }
        status = 'synced';
        await persist();
      } while (_syncAgain && !_deleting);
    } catch (_) {
      status = 'offline';
    } finally {
      syncing = false;
      _syncDone!.complete();
      notifyListeners();
    }
  }

  Future<void> requestHelp(
    String kind,
    String note,
    bool partnerConsent,
  ) async {
    if (!signedIn) throw StateError('sign_in_required');
    await client!.from('support_requests').insert({
      'user_id': client!.auth.currentUser!.id,
      'kind': kind,
      'note': note,
      'partner_consent': partnerConsent,
    });
    event('support_requested', page: 'support', props: {'kind': kind});
    await sync();
  }

  /// Sends a testimonial to the `submit-testimonial` Edge Function, which
  /// stores it and emails the team in the background. Works signed out.
  /// The id makes a retry of the same submission safe (no duplicate email).
  Future<void> submitTestimonial(
    String id,
    String name,
    String email,
    String message, {
    int? rating,
  }) async {
    if (client == null) throw StateError('not_configured');
    await client!.functions.invoke(
      'submit-testimonial',
      body: {
        'id': id,
        'name': name,
        'email': email,
        'message': message,
        'rating': rating,
        'language': language,
      },
    );
  }

  Future<void> claimOutcome(String stage, String reference) async {
    if (!signedIn) throw StateError('sign_in_required');
    await client!.from('outcomes').upsert({
      'user_id': client!.auth.currentUser!.id,
      'stage': stage,
      'reference': reference,
    }, onConflict: 'user_id,stage');
    event('${stage}_self_reported', page: 'register');
    await restoreCloud();
    await sync();
  }

  Future<void> signOut() async {
    await sync();
    await _detachPush();
    await client!.auth.signOut();
    _loadedCloud = false;
    outcomes = [];
    alertPreferences = {};
    bidNotifications = [];
    openBidsValue = null;
    savedBids = [];
    _savedBidIds = {};
    analyticsData = [];
    analyticsSyncStatus.clear();
    _read();
    notifyListeners();
  }

  /// Deletes the authenticated Supabase identity and its cascade-owned app
  /// rows through the no-argument, auth.uid()-scoped database function.
  Future<void> deleteAccount() async {
    if (!signedIn) throw StateError('sign_in_required');
    _deleting = true;
    try {
      if (syncing) await _syncDone!.future;
      final accountStorageKey = storageKey;
      await _detachPush();
      await client!.rpc('delete_my_account');
      await client!.auth.signOut(scope: SignOutScope.local);
      data = {};
      queue = [];
      outcomes = [];
      alertPreferences = {};
      bidNotifications = [];
      openBidsValue = null;
      _loadedCloud = false;
      await prefs.remove('saathi.auth.pending_guest');
      await prefs.remove(accountStorageKey);
      await prefs.remove('$accountStorageKey.events');
      _read();
      notifyListeners();
    } finally {
      _deleting = false;
    }
  }

  @override
  void dispose() {
    _gemStatsTimer?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }

  Future<void> deleteData() async {
    _deleting = true;
    try {
      if (syncing) await _syncDone!.future;
      if (signedIn) {
        await client!.rpc('delete_my_data');
      }
      data = {};
      queue = [];
      outcomes = [];
      alertPreferences = {};
      bidNotifications = [];
      openBidsValue = null;
      _loadedCloud = false;
      await persist();
      notifyListeners();
    } finally {
      _deleting = false;
    }
  }

  Future<void> loadAlerts() async {
    if (!signedIn) return;
    final userId = currentUser!.id;
    try {
      var preferences = await client!
          .from('bid_alert_preferences')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      // Retry an onboarding answer that could not be saved at the time.
      final pending = List<String>.from(profile['bidKeywords'] ?? const []);
      if (preferences == null && pending.isNotEmpty) {
        preferences = Map<String, dynamic>.from(
          await client!.rpc(
                'save_bid_interests',
                params: {'p_keywords': pending},
              )
              as Map,
        );
      }
      // Retry a pending category save from onboarding.
      final pendingCat = profile['gemCategoryName'] as String?;
      if (pendingCat != null && pendingCat.isNotEmpty) {
        try {
          await client!.rpc('save_gem_category', params: {
            'p_industry': profile['gemIndustry'] ?? '',
            'p_category_name': pendingCat,
            'p_category_link': profile['gemCategoryLink'] ?? '',
          });
        } catch (_) {}
      }

      // Filter notifications by any of the user's selected GeM categories.
      final allKeywords = bidKeywords;
      final catName = profile['gemCategoryName'] as String?;
      // Use all saved keywords (multi-select); fall back to single category.
      final catNames = allKeywords.isNotEmpty
          ? allKeywords
          : (catName != null && catName.isNotEmpty ? [catName] : <String>[]);
      var query = client!
          .from('bid_notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(50);
      final notifications = await query;
      // Client-side category filter: keep notifications matching any selected
      // category (or all if no category is set).
      final filtered = catNames.isNotEmpty
          ? (notifications as List).where((n) {
              final nc = (n['gem_category'] as String? ?? '').toLowerCase();
              if (nc.isEmpty) return true;
              return catNames.any((c) => nc.contains(c.toLowerCase()));
            }).toList()
          : notifications;
      if (currentUser?.id != userId) return;
      alertPreferences = Map<String, dynamic>.from(preferences ?? {});
      bidNotifications = List<Map<String, dynamic>>.from(filtered);
      alertsError = null;
      // Background: enrich any rows that are missing dates by fetching
      // their bid document page from the app (the app can reach GeM servers).
      unawaited(_enrichMissingDates());
      // Background: fetch live matching-bids counts for the metric tiles.
      unawaited(_loadMatchingBidsStats());
      // Background: load saved bids for the dashboard count.
      unawaited(loadSavedBids());
      // Background: load tender analytics data.
      unawaited(loadAnalyticsData());
      // Background: estimated value of open matched bids.
      unawaited(loadOpenBidsValue());
    } catch (_) {
      if (currentUser?.id != userId) return;
      alertsError = 'Could not load alerts. Check your connection and retry.';
    }
    notifyListeners();
  }

  Future<void> _loadMatchingBidsStats() async {
    if (client == null || !signedIn) return;
    try {
      final rows = await client!.rpc('my_matching_bids_stats') as List<dynamic>;
      if (rows.isEmpty) return;
      final row = Map<String, dynamic>.from(rows.first as Map);
      matchingBidsCount = (row['total'] as num?)?.toInt();
      closingSoonCount = (row['closing_7d'] as num?)?.toInt();
      notifyListeners();
    } catch (_) {
      // Stats unavailable — tiles stay hidden.
    }
  }

  /// Loads [openBidsValue]. Totals stay hidden if the RPC is unavailable.
  Future<void> loadOpenBidsValue() async {
    if (client == null || !signedIn) return;
    final userId = currentUser?.id;
    try {
      final raw = await client!.rpc('my_open_bids_value');
      if (currentUser?.id != userId || raw is! Map) return;
      final row = Map<String, dynamic>.from(raw);
      openBidsValue = (
        open: (row['open_count'] as num?)?.toInt() ?? 0,
        complete: (row['complete_count'] as num?)?.toInt() ?? 0,
        incomplete: (row['incomplete_count'] as num?)?.toInt() ?? 0,
        pending: (row['pending_count'] as num?)?.toInt() ?? 0,
        failed: (row['failed_count'] as num?)?.toInt() ?? 0,
        noPrice: (row['no_price_count'] as num?)?.toInt() ?? 0,
        completeValue: (row['complete_value_inr'] as num?)?.toDouble() ?? 0,
        partialValue: (row['partial_value_inr'] as num?)?.toDouble() ?? 0,
      );
      notifyListeners();
    } catch (_) {
      // Non-fatal: the card shows its loading state.
    }
  }

  /// One bid's valuation status ('valued', 'failed' or 'pending') and
  /// breakdown. Null if the bid is not in the caller's own inbox.
  Future<Map<String, dynamic>?> bidValuationDetail(String bidId) async {
    if (client == null || !signedIn) return null;
    final raw = await client!.rpc(
      'bid_valuation_detail',
      params: {'p_bid_id': bidId},
    );
    return raw is Map ? Map<String, dynamic>.from(raw) : null;
  }

  /// Fetches bid document pages for rows missing dates and updates Supabase.
  /// Runs entirely in the background — never throws.
  Future<void> _enrichMissingDates() async {
    if (client == null || !signedIn) return;
    final toEnrich = bidNotifications.where((n) =>
      n['bid_start_date'] == null,
    ).toList();
    for (final bid in toEnrich) {
      unawaited(_fetchDatesForBid(
        bid['id'] as String,
        bid['source_url'] as String? ?? '',
        bid['body'] as String? ?? '',
      ));
    }
  }

  Future<void> _fetchDatesForBid(
      String id, String sourceUrl, String body) async {
    try {
      // Extract GEM bid number from body
      String? gemBidNum;
      for (final part in body.split(' · ')) {
        if (part.trim().startsWith('GEM/')) {
          gemBidNum = part.trim();
          break;
        }
      }
      if (gemBidNum == null) return;

      final encoded = Uri.encodeComponent(gemBidNum);

      // JSON API headers — signals an AJAX call, which the GeM Angular app
      // routes to its backend API rather than the HTML shell.
      final jsonHeaders = {
        'User-Agent': 'Mozilla/5.0 (Linux; Android 12) AppleWebKit/537.36 '
            '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36',
        'Accept': 'application/json, text/plain, */*',
        'X-Requested-With': 'XMLHttpRequest',
        'Referer': 'https://bidplus.gem.gov.in/bidlists',
        'Origin': 'https://bidplus.gem.gov.in',
      };

      // Googlebot UA can trigger Angular Universal / SSR on some portals
      final botHeaders = {
        'User-Agent': 'Googlebot/2.1 (+http://www.google.com/bot.html)',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9',
      };

      String? rawContent;

      // 1. Try known GeM internal JSON API patterns
      final jsonApis = [
        'https://bidplus.gem.gov.in/gem-portal/api/getBidDetailsByBidNumber?bidNo=$encoded',
        'https://bidplus.gem.gov.in/api/getBidsByBidNumber?bidNumber=$encoded',
        'https://bidplus.gem.gov.in/gem-portal-api/api/v1/bidLists?searchBidNumber=$encoded',
        'https://bidplus.gem.gov.in/api/bidLists/searchByBidNumber?bidNo=$encoded',
      ];
      for (final url in jsonApis) {
        try {
          final r = await http.get(Uri.parse(url), headers: jsonHeaders)
              .timeout(const Duration(seconds: 12));
          final ct = r.headers['content-type'] ?? '';
          if (r.statusCode == 200 &&
              (ct.contains('json') || r.body.trim().startsWith('{'))) {
            rawContent = r.body;
            break;
          }
        } catch (_) {}
      }

      // 2. HTML fallback: Googlebot UA to try triggering SSR
      if (rawContent == null) {
        try {
          final r = await http.get(
            Uri.parse('https://bidplus.gem.gov.in/bidlists'
                '?search_bid_number=$encoded&page_no=1'),
            headers: botHeaders,
          ).timeout(const Duration(seconds: 20));
          if (r.statusCode == 200 && r.body.length > 1000) {
            rawContent = r.body;
          }
        } catch (_) {}
      }

      if (rawContent == null) return;

      // Extract from JSON key-value patterns first (API response or embedded JSON)
      String? startDate = _extractJsonDate(rawContent, [
        'startDate', 'start_date', 'bidStartDate', 'bid_start_date',
        'openingDate', 'opening_date', 'BidStartDate', 'StartDate',
        'bidOpeningDate', 'publishDate', 'publish_date',
      ]);
      String? endDate = _extractJsonDate(rawContent, [
        'endDate', 'end_date', 'bidEndDate', 'bid_end_date',
        'closingDate', 'closing_date', 'lastDate', 'last_date',
        'BidEndDate', 'EndDate', 'LastDate', 'bidClosingDate',
      ]);

      // Fall back to labelled text in HTML
      if (startDate == null || endDate == null) {
        final text = rawContent
            .replaceAll(RegExp(r'<[^>]+>'), ' ')
            .replaceAll(RegExp(r'&nbsp;'), ' ')
            .replaceAll(RegExp(r'&#\d+;'), ' ')
            .replaceAll(RegExp(r'\s+'), ' ');
        startDate ??= _extractBidDate(text, [
          'Bid Opening Date and Time', 'Bid Opening Date',
          'Start Date and Time', 'Start Date',
          'Opening Date and Time', 'Opening Date',
          'Bid Start Date', 'Publication Date',
        ]);
        endDate ??= _extractBidDate(text, [
          'Bid Closing Date and Time', 'Bid Closing Date',
          'End Date and Time', 'End Date',
          'Closing Date and Time', 'Closing Date',
          'Last Date and Time', 'Last Date',
          'Bid End Date',
        ]);
      }

      if (startDate == null && endDate == null) return;

      final updates = <String, String>{
        'bid_start_date': ?startDate,
        'bid_end_date': ?endDate,
      };
      await client!.from('bid_notifications').update(updates).eq('id', id);
      final idx = bidNotifications.indexWhere((n) => n['id'] == id);
      if (idx >= 0) {
        updates.forEach((k, v) => bidNotifications[idx][k] = v);
        notifyListeners();
      }
    } catch (_) {
      // Non-fatal — dates stay null, UI shows "View on GeM" link instead
    }
  }

  static String? _extractJsonDate(String content, List<String> keys) {
    for (final key in keys) {
      final re = RegExp(
        '"$key"\\s*:\\s*"([^"]{5,25})"',
        caseSensitive: false,
      );
      final m = re.firstMatch(content);
      if (m != null) {
        final v = m.group(1)!.trim();
        final normalized = _normalizeToIso(v);
        if (normalized != null) return normalized;
      }
    }
    return null;
  }

  static String? _extractBidDate(String text, List<String> labels) {
    for (final label in labels) {
      // Match date with optional trailing time (e.g., "12/11/2026 14:00:00")
      final re = RegExp(
        '$label[:\\s]+'
        r'(\d{1,2}[\/\-\s][A-Za-z\d]{2,3}[\/\-\s]\d{4}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?)',
        caseSensitive: false,
      );
      final m = re.firstMatch(text);
      if (m != null) return _normalizeToIso(m.group(1)!.trim());
    }
    return null;
  }

  static String? _normalizeToIso(String raw) {
    // Strip optional trailing time
    final cleaned = raw.split(RegExp(r'\s+\d{1,2}:\d{2}')).first.trim();

    // dd/mm/yyyy or dd-mm-yyyy
    final dmy =
        RegExp(r'^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})').firstMatch(cleaned);
    if (dmy != null) {
      return '${dmy.group(3)}-${dmy.group(2)!.padLeft(2, '0')}'
          '-${dmy.group(1)!.padLeft(2, '0')}';
    }

    // dd MMM yyyy or dd-MMM-yyyy  (e.g. "12 Nov 2026" or "12-Nov-2026")
    const months = {
      'jan': '01', 'feb': '02', 'mar': '03', 'apr': '04',
      'may': '05', 'jun': '06', 'jul': '07', 'aug': '08',
      'sep': '09', 'oct': '10', 'nov': '11', 'dec': '12',
    };
    final mon3 =
        RegExp(r'^(\d{1,2})[\s\-]([A-Za-z]{3})\w*[\s\-](\d{4})').firstMatch(cleaned);
    if (mon3 != null) {
      final m = months[mon3.group(2)!.toLowerCase().substring(0, 3)];
      if (m != null) {
        return '${mon3.group(3)}-$m-${mon3.group(1)!.padLeft(2, '0')}';
      }
    }

    // Already ISO
    if (RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(cleaned)) {
      return cleaned.substring(0, 10);
    }
    return null;
  }

  /// Public, read-only `gem_bulletins` table. Safe to call from initState:
  /// it only notifies after the first await.
  Future<void> loadGemVideos() async {
    final db = client;
    if (db == null || gemVideosLoading) return;
    gemVideosLoading = true;
    const columns = 'video_id,title,published_at,kind,duration_seconds';
    try {
      final rows = await Future.wait([
        db
            .from('gem_bulletins')
            .select(columns)
            .eq('kind', 'bulletin')
            .order('published_at', ascending: false)
            .limit(20),
        db
            .from('gem_bulletins')
            .select(columns)
            .neq('kind', 'bulletin')
            .order('published_at', ascending: false)
            .limit(30),
      ]);
      bulletins = List<Map<String, dynamic>>.from(rows[0]);
      gemVideos = List<Map<String, dynamic>>.from(rows[1]);
      gemVideosFailed = false;
    } catch (_) {
      gemVideosFailed = true;
    } finally {
      gemVideosLoading = false;
    }
    notifyListeners();
  }

  /// Fetches the total active bids count on GeM and the count of bids closing
  /// Count of GeM bids whose closing date is still in the future, from Supabase.
  /// Silently no-ops on failure (tile shows '—').
  Future<void> loadGemStats() async {
    try {
      if (client == null) return;
      final result = await client!.rpc('gem_active_bids_count');
      gemActiveBids = (result as num?)?.toInt();
    } catch (_) {
      // Network or DB unavailable — field stays null; tile shows '—'.
    }
    notifyListeners();
  }

  Future<void> saveAlertPreferences({
    String phone = '',
    bool whatsapp = false,
    bool inApp = true,
    List<String> keywords = const [],
    List<String> states = const [],
  }) async {
    if (!signedIn) throw StateError('sign_in_required');
    // If no phone supplied, preserve any previously stored number.
    final effectivePhone = phone.isNotEmpty
        ? phone
        : (alertPreferences['whatsapp_number'] as String? ?? '');
    final normalized = normalizeWhatsapp(effectivePhone);
    if (phone.isNotEmpty && normalized == null) {
      throw ArgumentError('Invalid mobile number');
    }
    final userId = currentUser!.id;
    final result = await client!.rpc(
      'save_bid_alert_preferences',
      params: {
        'p_phone': normalized ?? effectivePhone,
        'p_whatsapp': whatsapp,
        'p_in_app': inApp,
        'p_keywords': keywords,
        'p_states': states,
      },
    );
    if (currentUser?.id != userId) {
      throw StateError('Account changed during save');
    }
    alertPreferences = Map<String, dynamic>.from(result as Map);
    // Reuse the number in the seller preparation form, without a second entry.
    data['profile'] = {
      ...profile,
      if (normalized != null) 'mobile': normalized.substring(3),
      'bidKeywords': keywords,
    };
    save();
  }

  /// Saves the products or services the business supplies (onboarding's
  /// "What do you sell?"). Kept in the profile first, so an offline save is
  /// retried by [loadAlerts]; contact and channel choices are untouched.
  Future<void> saveBidInterests(List<String> keywords) async {
    data['profile'] = {...profile, 'bidKeywords': keywords};
    save();
    if (!signedIn || client == null) return;
    final userId = currentUser!.id;
    final result = await client!.rpc(
      'save_bid_interests',
      params: {'p_keywords': keywords},
    );
    if (currentUser?.id != userId) return;
    alertPreferences = Map<String, dynamic>.from(result as Map);
    notifyListeners();
  }

  /// Saves the user's GeM industry (Level 1) and category (Level 2) chosen
  /// during onboarding. Persisted locally first; Supabase write follows.
  Future<void> saveGemCategory({
    required String industry,
    required String categoryName,
    required String categoryLink,
    String? quadrant,
  }) async {
    data['profile'] = {
      ...profile,
      'gemIndustry': industry,
      'gemCategoryName': categoryName,
      'gemCategoryLink': categoryLink,
      'gemCategoryQuadrant': ?quadrant,
    };
    save();
    if (!signedIn || client == null) return;
    try {
      await client!.rpc('save_gem_category', params: {
        'p_industry': industry,
        'p_category_name': categoryName,
        'p_category_link': categoryLink,
      });
    } catch (_) {
      // Profile already saved locally; Supabase will sync on next session.
    }
    notifyListeners();
  }

  /// Daily-ish email digest of matching bids, sent to the sign-in address.
  bool get emailAlerts => alertPreferences['email_enabled'] != false;

  /// The Alerts page "App Notifications" switch. Saved on its own;
  /// off also cancels pushes still waiting to go.
  Future<void> setInAppAlerts(bool enabled) async {
    if (!signedIn || client == null) return;
    final userId = currentUser!.id;
    final result = await client!.rpc(
      'set_in_app_alerts',
      params: {'p_enabled': enabled},
    );
    if (currentUser?.id != userId) return;
    alertPreferences = Map<String, dynamic>.from(result as Map);
    notifyListeners();
  }

  Future<void> setEmailAlerts(bool enabled) async {
    if (!signedIn || client == null) return;
    final userId = currentUser!.id;
    final result = await client!.rpc(
      'set_email_alerts',
      params: {'p_enabled': enabled},
    );
    if (currentUser?.id != userId) return;
    alertPreferences = Map<String, dynamic>.from(result as Map);
    notifyListeners();
  }

  /// Asks Saathi, the assistant. The question goes to the `saathi` Edge
  /// Function, which holds the Gemini key and reads this user's own data
  /// server-side; the app never sees the key. [turns] end with the question.
  Future<String> askSaathi(List<SaathiTurn> turns) async {
    if (!signedIn || client == null) {
      throw const SaathiException('sign_in_required');
    }
    try {
      final response = await client!.functions.invoke(
        'saathi',
        body: {
          'messages': [for (final t in turns) t.toJson()],
          'language': language,
        },
      );
      final answer = (response.data as Map?)?['answer'] as String?;
      if (answer == null || answer.trim().isEmpty) {
        throw const SaathiException('no_answer');
      }
      return answer.trim();
    } on FunctionException catch (e) {
      final details = e.details;
      throw SaathiException(
        details is Map && details['error'] is String
            ? details['error'] as String
            : 'unavailable',
      );
    }
  }

  Future<void> registerPushDevice(String token, String platform) async {
    if (!signedIn || client == null) return;
    await client!.rpc(
      'register_push_device',
      params: {
        'p_token': token,
        'p_platform': platform,
        'p_language': language,
      },
    );
  }

  Future<void> unregisterPushDevice(String token) async {
    if (!signedIn || client == null) return;
    await client!.rpc('unregister_push_device', params: {'p_token': token});
  }

  Future<void> _detachPush() async {
    try {
      await push?.detach();
    } catch (_) {
      // Signing out or deleting must never be blocked by the push service.
    }
  }

  Future<void> markAlertRead(String id) async {
    if (!signedIn) throw StateError('sign_in_required');
    await client!.rpc('mark_bid_notification_read', params: {'p_id': id});
    await loadAlerts();
  }

  String report() {
    final b = StringBuffer(
      t('Bid2Scale • My business plan', 'Bid2Scale • मेरी व्यवसाय योजना'),
    );
    b.writeln(
      '\n${DateFormat('dd MMM yyyy').format(DateTime.now())} | $ruleVersion',
    );
    b.writeln(
      t(
        'Planning guidance, not GeM approval or guaranteed income.',
        'यह योजना मार्गदर्शन है, GeM की मंजूरी या आय की गारंटी नहीं।',
      ),
    );
    for (final key in completed) {
      final s = section(key);
      b.writeln('\n${toolName(key)}');
      if (key == 'eligibility') {
        final r = Eligibility.evaluate(s);
        b.writeln(
          '${classificationName(r.enterprise, language)} • ${r.verdict}',
        );
      }
      if (key == 'revenue') {
        b.writeln(
          '${money(s['low'])} – ${money(s['high'])} / ${t('year', 'वर्ष')}',
        );
        b.writeln(
          t(
            'User-entered scenario; not observed seller revenue.',
            'उपयोगकर्ता का परिदृश्य; वास्तविक विक्रेता आय नहीं।',
          ),
        );
      }
      if (key == 'pricing') {
        b.writeln(
          '${t('Target price', 'लक्षित मूल्य')}: ${money(s['price'])} | ${s['margin']}%',
        );
      }
      if (key == 'roi') {
        b.writeln(
          '${t('1-year net contribution', '1-वर्ष शुद्ध योगदान')}: ${money(s['firstYear'])}\n${t('3-year net contribution', '3-वर्ष शुद्ध योगदान')}: ${money(s['threeYear'])}',
        );
      }
      b.writeln(
        '${t('Inputs and calculation', 'इनपुट और गणना')}: ${jsonEncode(s)}',
      );
    }
    final c = checklist;
    b.writeln(
      '\n${t('Your next action', 'आपका अगला कदम')}: ${(() {
        final row = steps[!c.contains(false) ? steps.length - 1 : c.indexOf(false)];
        return tr(language, row[0], row[1]);
      })()}',
    );
    b.writeln(
      '\n${t('Sources', 'स्रोत')}:\n$udyamSource\n$feeSource\n$gemSource',
    );
    return b.toString();
  }

  String toolName(String key) => switch (key) {
    'eligibility' => t('Eligibility checker', 'पात्रता जाँच'),
    'revenue' => t('Revenue estimator', 'आय अनुमान'),
    'pricing' => t('Pricing & margin', 'मूल्य और मार्जिन'),
    'roi' => t('ROI & effort', 'लाभ और प्रयास'),
    'tracker' => t('Readiness tracker', 'तैयारी ट्रैकर'),
    'workingCapital' => t('Working capital', 'कार्यशील पूँजी'),
    'emd' => t('EMD', 'EMD'),
    'unitEconomics' => t('Unit economics', 'यूनिट अर्थशास्त्र'),
    'gstCalc' => t('GST calculator', 'GST कैलकुलेटर'),
    'netCash' => t('Net cash receivable', 'वास्तविक प्राप्त नकद'),
    'raWalkaway' => t(
      'Reverse auction walk-away price',
      'रिवर्स ऑक्शन वॉक-अवे मूल्य',
    ),
    _ => key,
  };
}
