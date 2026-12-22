import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import '../models/station.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/radio_provider.dart';
import '../services/backup_service.dart';
import 'appearance_screen.dart';
import 'manage_stations_screen.dart';
import 'api_debug_screen.dart';
import 'debug_log_screen.dart';
import 'local_library_screen.dart';
import 'statistics_screen.dart';
import 'ads_test_screen.dart';
import 'export_mp3_screen.dart';
import '../services/entitlement_service.dart';
import '../providers/language_provider.dart';
import '../providers/theme_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../utils/glass_utils.dart';
import '../widgets/backup_restore_picker.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Timer? _backupUnlockTimer;
  Timer? _backupRefreshTimer;
  String _appVersion = '1.1.1';
  String _buildNumber = '';

  @override
  void initState() {
    super.initState();
    _loadAppInfo();
    _startBackupRefresh();
  }

  void _startBackupRefresh() {
    // Reload the last backup timestamp from storage so the UI always reflects
    // the most recent backup, including ones made by the background task.
    Future.delayed(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      Provider.of<RadioProvider>(context, listen: false).refreshBackupInfo();
    });
    _backupRefreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      Provider.of<RadioProvider>(context, listen: false).refreshBackupInfo();
    });
  }

  Future<void> _loadAppInfo() async {
    final packageInfo = await PackageInfo.fromPlatform();
    if (mounted) {
      setState(() {
        _appVersion = packageInfo.version;
        _buildNumber = packageInfo.buildNumber;
      });
    }
  }

  @override
  void dispose() {
    _backupUnlockTimer?.cancel();
    _backupRefreshTimer?.cancel();
    super.dispose();
  }

  String _getLastBackupText(int timestamp, LanguageProvider lang) {
    if (timestamp == 0) return lang.translate('never');
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inDays >= 365) {
      final years = (diff.inDays / 365).floor();
      if (years == 1) return lang.translate('year_ago');
      return lang.translate('years_ago').replaceAll('{0}', years.toString());
    } else if (diff.inDays >= 30) {
      final months = (diff.inDays / 30).floor();
      final days = diff.inDays % 30;
      if (days > 0) {
        final monthStr = months == 1
            ? lang.translate('month_ago')
            : lang.translate('months_ago').replaceAll('{0}', months.toString());
        final dayStr = days == 1
            ? lang.translate('day_ago')
            : lang.translate('days_ago').replaceAll('{0}', days.toString());
        return "$monthStr${lang.translate('and_separator')}$dayStr";
      }
      return months == 1
          ? lang.translate('month_ago')
          : lang.translate('months_ago').replaceAll('{0}', months.toString());
    } else if (diff.inDays >= 1) {
      return diff.inDays == 1
          ? lang.translate('day_ago')
          : lang.translate('days_ago').replaceAll('{0}', diff.inDays.toString());
    } else if (diff.inHours >= 1) {
      return diff.inHours == 1
          ? lang.translate('hour_ago')
          : lang.translate('hours_ago').replaceAll('{0}', diff.inHours.toString());
    } else if (diff.inMinutes >= 1) {
      return diff.inMinutes == 1
          ? lang.translate('minute_ago')
          : lang.translate('minutes_ago').replaceAll('{0}', diff.inMinutes.toString());
    } else {
      return lang.translate('just_now');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<BackupService>(context);
    final radio = Provider.of<RadioProvider>(context);
    final entitlements = Provider.of<EntitlementService>(context);
    final langProvider = Provider.of<LanguageProvider>(context);

    final canUseLocal = entitlements.isFeatureEnabled('local_library');
    final canManageStations = entitlements.isFeatureEnabled('manage_stations');
    final canUseAppearance = entitlements.isFeatureEnabled('appearance');
    final canUseDebugLogs = entitlements.isFeatureEnabled('debug_logs');

    return Stack(
      children: [
        Container(
          decoration: const BoxDecoration(color: Colors.transparent),
          clipBehavior: Clip.hardEdge,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  children: [
                    _buildSettingsTile(
                      context,
                      icon: Icons.language,
                      title: langProvider.translate('language'),
                      subtitle: langProvider.translate('language_desc'),
                      onTap: () {
                        _showLanguagePicker(context, langProvider);
                      },
                    ),
                    if (canUseAppearance)
                      _buildSettingsTile(
                        context,
                        icon: Icons.palette_rounded,
                        title: langProvider.translate('appearance'),
                        subtitle: langProvider.translate('appearance_desc'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AppearanceScreen(),
                            ),
                          );
                        },
                      ),

                    if (canManageStations)
                      _buildSettingsTile(
                        context,
                        icon: Icons.radio,
                        title: langProvider.translate('manage_stations'),
                        subtitle: langProvider.translate(
                          'manage_stations_desc',
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ManageStationsScreen(),
                            ),
                          );
                        },
                      ),

                    if (canUseLocal)
                      _buildSettingsTile(
                        context,
                        icon: Icons.folder,
                        title: langProvider.translate('local_library'),
                        subtitle: langProvider.translate('local_library_desc'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LocalLibraryScreen(),
                            ),
                          );
                        },
                      ),
                    if (canUseDebugLogs)
                      _buildSettingsTile(
                        context,
                        icon: Icons.bug_report_rounded,
                        title: langProvider.translate('logs'),
                        subtitle: langProvider.translate('logs_desc'),
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.transparent,
                            isScrollControlled: true,
                            builder: (context) => _buildLogsSubMenu(context),
                          );
                        },
                      ),

                    if (entitlements.isFeatureEnabled('statistics_page'))
                      _buildSettingsTile(
                        context,
                        icon: Icons.bar_chart_rounded,
                        title: langProvider.translate('statistics'),
                        subtitle: langProvider.translate('statistics_desc'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const StatisticsScreen(),
                            ),
                          );
                        },
                      ),

                    if (entitlements.isFeatureEnabled('ads_test'))
                      _buildSettingsTile(
                        context,
                        icon: Icons.ads_click_rounded,
                        title: langProvider.translate('ads_test'),
                        subtitle: langProvider.translate('ads_test_desc'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AdsTestScreen(),
                            ),
                          );
                        },
                      ),

                    if (entitlements.isFeatureEnabled('export_mp3'))
                      _buildSettingsTile(
                        context,
                        icon: Icons.audio_file_rounded,
                        title: langProvider.translate('export_mp3_title'),
                        subtitle: langProvider.translate('export_mp3_desc'),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ExportMp3Screen(),
                            ),
                          );
                        },
                      ),

                    const SizedBox(height: 32),
                    Text(
                      langProvider.translate('playback'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.titleLarge?.color,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildCrossfadeSlider(context, radio, langProvider),

                    const SizedBox(height: 32),

                    Text(
                      langProvider.translate('cloud_backup'),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.titleLarge?.color,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).dividerColor.withValues(alpha: 0.5),
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: entitlements.isUsingLocalConfig
                                      ? Border.all(
                                          color: Theme.of(context).primaryColor,
                                          width: 2,
                                        )
                                      : null,
                                ),
                                child: CircleAvatar(
                                  backgroundImage:
                                      auth.currentUser?.photoUrl != null
                                      ? NetworkImage(
                                          auth.currentUser!.photoUrl!,
                                        )
                                      : null,
                                  backgroundColor: Theme.of(
                                    context,
                                  ).dividerColor.withValues(alpha: 0.1),
                                  child: auth.currentUser?.photoUrl == null
                                      ? Icon(
                                          Icons.person,
                                          color: Theme.of(
                                            context,
                                          ).iconTheme.color,
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      auth.isSignedIn
                                          ? (auth.currentUser?.displayName
                                                    ?.split(' ')
                                                    .first ??
                                                langProvider.translate(
                                                  'user_default',
                                                ))
                                          : langProvider.translate(
                                              'not_signed_in',
                                            ),
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).textTheme.bodyLarge?.color,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    if (auth.isSignedIn)
                                      Text(
                                        auth.currentUser?.email ?? "",
                                        style: TextStyle(
                                          color: Theme.of(
                                            context,
                                          ).textTheme.bodySmall?.color,
                                          fontSize: 12,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              TextButton(
                                onPressed: () async {
                                  if (auth.isSignedIn) {
                                    final themeProvider =
                                        Provider.of<ThemeProvider>(
                                          context,
                                          listen: false,
                                        );

                                    // Uscita senza backup automatico: conserva
                                    // solo la cache locale del telefono.
                                    await radio.snapshotUserSession();

                                    final prefs =
                                        await SharedPreferences.getInstance();
                                    await prefs.setBool(
                                      'use_local_cache_on_login',
                                      true,
                                    );

                                    if (!context.mounted) return;
                                    await auth.signOut();
                                    // Clear ALL local session data for Guest mode
                                    // (playlists, history, theme, artist follows, etc.)
                                    await radio.resetAllData(
                                      themeProvider: themeProvider,
                                    );
                                    await prefs.setBool('was_guest', true);
                                  } else {
                                    try {
                                      final radio = Provider.of<RadioProvider>(
                                        context,
                                        listen: false,
                                      );
                                      final theme = Provider.of<ThemeProvider>(
                                        context,
                                        listen: false,
                                      );
                                      await radio.snapshotGuestSession();
                                      try {
                                        await radio.audioHandler.stop();
                                      } catch (_) {}

                                      // Pulisce tutto il vecchio stato Guest PRIMA di caricare Google
                                      await radio.resetAllData(
                                        themeProvider: theme,
                                        restoreGuest: false,
                                      );

                                      await auth.signIn();
                                      if (auth.isSignedIn && context.mounted) {
                                        // Ripristino post-login: usa sempre la
                                        // cache locale del telefono (mai il cloud)
                                        await radio.restoreAfterLogin(
                                          themeProvider: theme,
                                          isFullReplace: true,
                                        );

                                        final prefs =
                                            await SharedPreferences.getInstance();
                                        await prefs.setBool('was_guest', false);
                                      } else if (!auth.isSignedIn &&
                                          context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: const Text(
                                              "Sign in canceled",
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                            duration: const Duration(
                                              seconds: 2,
                                            ),
                                            behavior: SnackBarBehavior.floating,
                                            margin: const EdgeInsets.only(
                                              bottom: 40,
                                              left: 80,
                                              right: 80,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(30),
                                            ),
                                            elevation: 0,
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: const Text(
                                              "Sign-in failed. Try again.",
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white,
                                              ),
                                              textAlign: TextAlign.center,
                                            ),
                                            duration: const Duration(
                                              seconds: 3,
                                            ),
                                            behavior: SnackBarBehavior.floating,
                                            margin: const EdgeInsets.only(
                                              bottom: 40,
                                              left: 60,
                                              right: 60,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(30),
                                            ),
                                            elevation: 0,
                                          ),
                                        );
                                      }
                                    }
                                  }
                                },
                                child: Text(
                                  auth.isSignedIn
                                      ? langProvider.translate('sign_out')
                                      : langProvider.translate('sign_in'),
                                ),
                              ),
                            ],
                          ),
                          if (auth.isSignedIn) ...[
                            Divider(color: Theme.of(context).dividerColor.withValues(alpha: 0.2), height: 32),

                            // Last Backup
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  langProvider.translate('last_backup'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withValues(alpha: 0.7),
                                  ),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _getLastBackupText(
                                        radio.lastBackupTs,
                                        langProvider,
                                      ),
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(
                                          context,
                                        ).textTheme.bodyLarge?.color,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(20),
                                      onTap: () => _showBackupLog(
                                        context,
                                        radio,
                                        langProvider,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(2),
                                        child: Icon(
                                        Icons.history,
                                        size: 16,
                                        color: Theme.of(
                                          context,
                                        ).primaryColor.withValues(
                                          alpha: 0.6,
                                        ),
                                      ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Frequency Config
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  langProvider.translate('backup_frequency'),
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.color
                                        ?.withValues(alpha: 0.7),
                                  ),
                                ),
                                InkWell(
                                  onTap: !radio.canInitiateBackup
                                      ? null
                                      : () => _showFrequencyPicker(
                                          context,
                                          radio,
                                          langProvider,
                                        ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        langProvider.translate(
                                          radio.backupFrequency,
                                        ),
                                        style: TextStyle(
                                          color: Theme.of(context).primaryColor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.chevron_right,
                                        size: 16,
                                        color: Theme.of(context).primaryColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            // Actions section

                            // Actions
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (_) {
                                      if (!radio.canInitiateBackup) {
                                        _backupUnlockTimer?.cancel();
                                        _backupUnlockTimer = Timer(
                                          const Duration(seconds: 3),
                                          () {
                                            radio.enableBackupOverride();
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    langProvider.translate(
                                                      'backup_force_enabled',
                                                    ),
                                                  ),
                                                  duration: Duration(
                                                    seconds: 1,
                                                  ),
                                                ),
                                              );
                                            }
                                          },
                                        );
                                      }
                                    },
                                    onTapUp: (_) =>
                                        _backupUnlockTimer?.cancel(),
                                    onTapCancel: () =>
                                        _backupUnlockTimer?.cancel(),
                                    child: AbsorbPointer(
                                      absorbing: !radio.canInitiateBackup,
                                      child: ElevatedButton.icon(
                                        icon: radio.isBackingUp
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Theme.of(context).colorScheme.onPrimary,
                                                    ),
                                              )
                                            : const Icon(
                                                Icons.cloud_upload,
                                                size: 16,
                                              ),
                                        label: Text(
                                          langProvider.translate('backup'),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Theme.of(
                                            context,
                                          ).primaryColor,
                                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 12,
                                          ),
                                          // Visual feedback for disabled state
                                          disabledBackgroundColor: Theme.of(
                                            context,
                                          ).primaryColor.withValues(alpha: 0.35),
                                          disabledForegroundColor:
                                              Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.38),
                                        ),
                                        onPressed: !radio.canInitiateBackup
                                            ? null
                                            : () async {
                                                final confirm =
                                                    await GlassUtils.showGlassDialog<
                                                      bool
                                                    >(
                                                      context: context,
                                                      builder: (ctx) => AlertDialog(
                                                        surfaceTintColor:
                                                            Colors.transparent,
                                                        title: Text(
                                                          langProvider.translate(
                                                            'overwrite_backup_title',
                                                          ),
                                                        ),
                                                        content: Text(
                                                          langProvider.translate(
                                                            'overwrite_backup_desc',
                                                          ),
                                                        ),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.pop(
                                                                  ctx,
                                                                  false,
                                                                ),
                                                            child: Text(
                                                              langProvider
                                                                  .translate(
                                                                    'cancel',
                                                                  ),
                                                            ),
                                                          ),
                                                          TextButton(
                                                            onPressed: () =>
                                                                Navigator.pop(
                                                                  ctx,
                                                                  true,
                                                                ),
                                                            child: Text(
                                                              langProvider
                                                                  .translate(
                                                                    'backup',
                                                                  ),
                                                              style: TextStyle(
                                                                color: Theme.of(
                                                                  context,
                                                                ).primaryColor,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                if (confirm == true &&
                                                    context.mounted) {
                                                  try {
                                                    await radio.performBackup();
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            langProvider.translate(
                                                              'backup_successful',
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  } catch (e) {
                                                    if (context.mounted) {
                                                      ScaffoldMessenger.of(
                                                        context,
                                                      ).showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            "${langProvider.translate('backup_failed')}: $e",
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  }
                                                }
                                              },
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    icon: radio.isRestoring
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Theme.of(context).colorScheme.onPrimary,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.cloud_download,
                                            size: 16,
                                          ),
                                    label: Text(
                                      langProvider.translate('restore'),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Theme.of(
                                        context,
                                      ).primaryColor,
                                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      disabledBackgroundColor: Theme.of(
                                        context,
                                      ).primaryColor.withValues(alpha: 0.35),
                                      disabledForegroundColor:
                                          Theme.of(context).colorScheme.onPrimary.withValues(alpha: 0.38),
                                    ),
                                    onPressed:
                                        (radio.isBackingUp || radio.isRestoring)
                                        ? null
                                        : () async {
                                            final selected =
                                                await showBackupRestorePicker(
                                                  context: context,
                                                  radio: radio,
                                                  langProvider: langProvider,
                                                );
                                            if (selected == null ||
                                                !context.mounted) {
                                              return;
                                            }
                                            final confirm =
                                                await GlassUtils.showGlassDialog<
                                                  bool
                                                >(
                                                  context: context,
                                                  builder: (ctx) => AlertDialog(
                                                    surfaceTintColor:
                                                        Colors.transparent,
                                                    title: Text(
                                                      langProvider.translate(
                                                        'restore_backup_title',
                                                      ),
                                                    ),
                                                    content: Text(
                                                      langProvider.translate(
                                                        'restore_backup_desc',
                                                      ),
                                                    ),
                                                    actions: [
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              ctx,
                                                              false,
                                                            ),
                                                        child: Text(
                                                          langProvider
                                                              .translate(
                                                                'cancel',
                                                              ),
                                                        ),
                                                      ),
                                                      TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(
                                                              ctx,
                                                              true,
                                                            ),
                                                        child: Text(
                                                          langProvider
                                                              .translate(
                                                                'restore',
                                                              ),
                                                          style: TextStyle(
                                                            color: Theme.of(
                                                              context,
                                                            ).primaryColor,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                            if (confirm == true &&
                                                context.mounted) {
                                              try {
                                                await radio.restoreBackup(
                                                  fileId: selected.fileId,
                                                );
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        langProvider.translate(
                                                          'restore_successful',
                                                        ),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              } catch (e) {
                                                if (context.mounted) {
                                                  ScaffoldMessenger.of(
                                                    context,
                                                  ).showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        langProvider
                                                            .translate(
                                                              'restore_failed',
                                                            )
                                                            .replaceAll(
                                                              '{0}',
                                                              e.toString(),
                                                            ),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              }
                                            }
                                          },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(
                                context,
                              ).dividerColor.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Theme.of(
                                  context,
                                ).dividerColor.withValues(alpha: 0.05),
                              ),
                            ),
                            child: Text(
                              ( _buildNumber.isNotEmpty
                                      ? "${langProvider.translate('version').replaceAll('{0}', _appVersion)} | BUILD $_buildNumber"
                                      : langProvider.translate('version').replaceAll('{0}', _appVersion) )
                                  .toUpperCase(),
                              style: TextStyle(
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.color
                                    ?.withValues(alpha: 0.3),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildFooterButton(
                                context,
                                icon: Icons.public_rounded,
                                label: langProvider.translate('webpage'),
                                url: 'https://pjk72.github.io/musicstream',
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "•",
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).dividerColor.withValues(alpha: 0.2),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _buildFooterButton(
                                context,
                                icon: Icons.security_outlined,
                                label: langProvider.translate('privacy_policy'),
                                url:
                                    'https://pjk72.github.io/musicstream/policy.html',
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLogsSubMenu(BuildContext context) {
    final langProvider = Provider.of<LanguageProvider>(context, listen: false);
    final cardColor = Theme.of(context).cardColor;
    final contrastColor = cardColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                cardColor.withValues(alpha: 0.4),
                cardColor.withValues(alpha: 0.6),
              ],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(
              top: BorderSide(
                color: contrastColor.withValues(alpha: 0.1),
                width: 0.5,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                langProvider.translate('system_logs'),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              _buildSettingsTile(
                context,
                icon: Icons.code,
                title: langProvider.translate('api_debug_title'),
                subtitle: langProvider.translate('api_debug_desc'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ApiDebugScreen()),
                  );
                },
              ),
              _buildSettingsTile(
                context,
                icon: Icons.bug_report,
                title: langProvider.translate('debug_logs_title'),
                subtitle: langProvider.translate('debug_logs_desc'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DebugLogScreen()),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCrossfadeSlider(
    BuildContext context,
    RadioProvider radio,
    LanguageProvider lang,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border.all(
          color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.translate('crossfade_duration'),
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      lang.translate('crossfade_duration_desc'),
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodySmall?.color,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                lang
                    .translate('seconds_unit')
                    .replaceAll('{0}', radio.crossfadeDuration.toString()),
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: radio.crossfadeDuration.toDouble(),
              min: 0,
              max: 15,
              divisions: 15,
              label: radio.crossfadeDuration.toString(),
              activeColor: Theme.of(context).primaryColor,
              inactiveColor: Theme.of(
                context,
              ).primaryColor.withValues(alpha: 0.1),
              onChanged: (value) {
                radio.setCrossfadeDuration(value.toInt());
              },
            ),
          ),
          
          const Divider(color: Colors.white10, height: 32),

          // Startup Playback
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                lang.translate('startup_playback'),
                style: TextStyle(                  
                  color: Theme.of(context).textTheme.bodyLarge?.color,
                  fontWeight: FontWeight.bold,
                ),
              ),
              InkWell(
                onTap: () => _showStartOptionPicker(
                  context,
                  radio,
                  lang,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lang.translate(
                        radio.startOption == 'none'
                            ? 'none'
                            : radio.startOption == 'last'
                            ? 'last_played'
                            : 'specific_station',
                      ),
                      style: TextStyle(
                        color: Theme.of(context).primaryColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right,
                      size: 16,
                      color: Theme.of(context).primaryColor,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (radio.startOption == 'specific') ...[
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                final stations = radio.stations;
                final selectedStation =
                    radio.startupStationId != null &&
                        stations.isNotEmpty
                    ? (stations.any(
                            (s) =>
                                s.id ==
                                radio.startupStationId,
                          )
                          ? stations.firstWhere(
                              (s) =>
                                  s.id ==
                                  radio.startupStationId,
                            )
                          : stations.first)
                    : null;

                return Material(
                  color: Colors.transparent,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white10,
                        shape: BoxShape.circle,
                        image:
                            selectedStation?.logo != null &&
                                selectedStation!
                                    .logo!
                                    .isNotEmpty
                            ? DecorationImage(
                                image:
                                    selectedStation.logo!
                                        .startsWith('http')
                                    ? NetworkImage(
                                        selectedStation.logo!,
                                      )
                                    : AssetImage(
                                            selectedStation
                                                .logo!,
                                          )
                                          as ImageProvider,
                                fit: BoxFit.cover,
                              )
                            : null,
                      ),
                      child:
                          selectedStation?.logo == null ||
                              selectedStation!.logo!.isEmpty
                          ? const Icon(
                              Icons.radio,
                              color: Colors.white70,
                              size: 20,
                            )
                          : null,
                    ),
                    title: Text(
                      selectedStation?.name ??
                          lang.translate(
                            'select_station',
                          ),
                      style: const TextStyle(
                        color: Colors.white,
                      ),
                    ),
                    subtitle: Text(
                      lang.translate('tap_to_choose'),
                      style: const TextStyle(
                        color: Colors.white38,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: Colors.white38,
                    ),
                    onTap: () => _showStationPicker(
                      context,
                      radio,
                      lang,
                    ),
                  ),
                );
              },
            ),
          ],
          
          if (Provider.of<EntitlementService>(context).isFeatureEnabled('timer_alarm')) ...[
            const Divider(color: Colors.white10, height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.translate('sleep_timer'),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodyLarge?.color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        radio.sleepTimerEnabled
                            ? "${lang.translate('remaining_time')}: ${_formatDuration(radio.remainingSleepTime)}"
                            : lang.translate('sleep_timer_desc'),
                        style: TextStyle(
                          color: Theme.of(context).textTheme.bodySmall?.color,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Switch(
                  value: radio.sleepTimerEnabled,
                  onChanged: (val) => radio.setSleepTimerEnabled(val),
                  activeThumbColor: Theme.of(context).primaryColor,
                  inactiveTrackColor: Theme.of(context).dividerColor.withValues(alpha: 0.1),
                ),
              ],
            ),
            if (radio.sleepTimerEnabled) ...[
              const SizedBox(height: 16),
              InkWell(
                onTap: () => _showTimePicker(
                  context,
                  radio: radio,
                  langProvider: lang,
                  isDuration: true,
                  title: lang.translate('set_duration'),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      lang.translate('set_duration'),
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          _formatDuration(radio.sleepTimerDuration),
                          style: TextStyle(
                            color: Theme.of(context).primaryColor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right,
                          size: 16,
                          color: Theme.of(context).primaryColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildSettingsTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    final cardColor = Theme.of(context).cardColor;
    final contrastColor = cardColor.computeLuminance() > 0.5
        ? Colors.black
        : Colors.white;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: isActive
            ? Theme.of(context).primaryColor.withValues(alpha: 0.15)
            : cardColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(              
              color: isActive
                  ? Theme.of(context).primaryColor.withValues(alpha: 0.5)
                  : contrastColor.withValues(alpha: 0.2),
              width: isActive ? 2 : 1,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: Theme.of(
                        context,
                      ).primaryColor.withValues(alpha: 0.2),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: ListTile(
            leading: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Theme.of(context).primaryColor),
            ),
            title: Text(
              title,
              style: TextStyle(
                color: Theme.of(context).textTheme.titleMedium?.color,
                fontWeight: FontWeight.bold,
              ),
            ),
            subtitle: SizedBox(
              height: 32, // Fixed height for 2 lines of text
              child: Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(
                    context,
                  ).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                ),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isActive)
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.5),
                          blurRadius: 4,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                Icon(
                  Icons.chevron_right,
                  color: isActive
                      ? Theme.of(context).primaryColor
                      : Theme.of(
                          context,
                        ).iconTheme.color?.withValues(alpha: 0.5),
                ),
              ],
            ),
            onTap: onTap,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }

  void _showLanguagePicker(
    BuildContext context,
    LanguageProvider langProvider,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.8,
          expand: false,
          builder: (ctx, scrollController) {
            // Initial list of supported languages with their flags
            final languages = [
              {
                'code': 'en',
                'label': langProvider.translate('english'),
                'flag': '🇺🇸',
              },
              {
                'code': 'it',
                'label': langProvider.translate('italian'),
                'flag': '🇮🇹',
              },
              {
                'code': 'es',
                'label': langProvider.translate('spanish'),
                'flag': '🇪🇸',
              },
              {
                'code': 'fr',
                'label': langProvider.translate('french'),
                'flag': '🇫🇷',
              },
              {
                'code': 'de',
                'label': langProvider.translate('german'),
                'flag': '🇩🇪',
              },
              {
                'code': 'ru',
                'label': langProvider.translate('russian'),
                'flag': '🇷🇺',
              },
              {
                'code': 'pt',
                'label': langProvider.translate('portuguese'),
                'flag': '🇵🇹',
              },
              {
                'code': 'zh',
                'label': langProvider.translate('chinese'),
                'flag': '🇨🇳',
              },
              {
                'code': 'ar',
                'label': langProvider.translate('arabic'),
                'flag': '🇸🇦',
              },
            ];

            // Sort languages alphabetically by their translated label
            languages.sort((a, b) => a['label']!.compareTo(b['label']!));

            final options = [
              {
                'code': 'system',
                'label': langProvider.translate('system'),
                'flag': '🌐',
              },
              ...languages,
            ];

            final cardColor = Theme.of(context).cardColor;
            final contrastColor = cardColor.computeLuminance() > 0.5
                ? Colors.black
                : Colors.white;

            return ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        cardColor.withValues(alpha: 0.4),
                        cardColor.withValues(alpha: 0.6),
                      ],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: contrastColor.withValues(alpha: 0.1),
                        width: 0.5,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          langProvider.translate('language'),
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).textTheme.titleLarge?.color,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollController,
                          itemCount: options.length,
                          itemBuilder: (ctx, index) {
                            final option = options[index];
                            final isSelected =
                                langProvider.currentLanguageCode ==
                                option['code'];
                            return Material(
                              color: Colors.black.withValues(alpha: 0.001),
                              child: ListTile(
                                leading: Text(
                                  option['flag']!,
                                  style: const TextStyle(fontSize: 24),
                                ),
                                title: Text(
                                  option['label']!,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Theme.of(context).primaryColor
                                        : Theme.of(
                                            context,
                                          ).textTheme.bodyLarge?.color,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                trailing: isSelected
                                    ? Icon(
                                        Icons.check,
                                        color: Theme.of(context).primaryColor,
                                      )
                                    : null,
                                onTap: () {
                                  langProvider.setLanguage(option['code']!);
                                  Navigator.pop(ctx);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFooterButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String url,
  }) {
    return InkWell(
      onTap: () =>
          launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: Theme.of(context).primaryColor.withValues(alpha: 0.7),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(
                  context,
                ).textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFrequencyPicker(
    BuildContext context,
    RadioProvider radio,
    LanguageProvider langProvider,
  ) {
    final options = [
      {'code': 'hourly', 'label': langProvider.translate('hourly')},
      {'code': 'daily', 'label': langProvider.translate('daily')},
      {'code': 'weekly', 'label': langProvider.translate('weekly')},
    ];

    _showGlassPicker(
      context,
      title: langProvider.translate('backup_frequency'),
      options: options,
      currentValue: radio.backupFrequency,
      onSelect: (code) => radio.setBackupFrequency(code),
    );
  }

  void _showBackupLog(
    BuildContext context,
    RadioProvider radio,
    LanguageProvider langProvider,
  ) {
    final history = radio.backupHistory;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        final cardColor = Theme.of(context).cardColor;
        final contrastColor = cardColor.computeLuminance() > 0.5
            ? Colors.black
            : Colors.white;
        return ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    cardColor.withValues(alpha: 0.95),
                    cardColor.withValues(alpha: 0.98),
                  ],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(
                    color: contrastColor.withValues(alpha: 0.1),
                    width: 0.5,
                  ),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 20,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.65,
              ),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).dividerColor.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Icon(
                        Icons.history,
                        color: Theme.of(context).primaryColor,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        langProvider.translate('backup_log'),
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).textTheme.titleLarge?.color,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Flexible(
                    child: history.isEmpty
                        ? SizedBox(
                            height: 120,
                            child: Center(
                              child: Text(
                                langProvider.translate('backup_log_empty'),
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.color
                                      ?.withValues(alpha: 0.6),
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          )
                        : Builder(
                            builder: (context) {
                              // Deduplicate entries with the same dd/MM/yyyy HH:mm
                              final seen = <String>{};
                              final deduped = history.where((raw) {
                                final entry = _parseBackupRecord(raw);
                                final int ts = int.tryParse('${entry['ts']}') ?? 0;
                                final date = DateTime.fromMillisecondsSinceEpoch(ts);
                                final key = DateFormat('dd/MM/yyyy HH:mm').format(date);
                                return seen.add(key);
                              }).toList();

                              return ListView.separated(
                                shrinkWrap: true,
                                itemCount: deduped.length,
                                separatorBuilder: (_, _) => Divider(
                                  color: Theme.of(
                                    context,
                                  ).dividerColor.withValues(alpha: 0.3),
                                  height: 1,
                                ),
                                itemBuilder: (context, index) {
                                  final entry = _parseBackupRecord(
                                    deduped[index],
                                  );
                                  return _buildBackupLogRow(
                                    context,
                                    entry,
                                    langProvider,
                                  );
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Map<String, dynamic> _parseBackupRecord(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  Widget _buildBackupLogRow(
    BuildContext context,
    Map<String, dynamic> entry,
    LanguageProvider langProvider,
  ) {
    final bool isAuto = entry['type'] == 'auto';
    final typeText = isAuto
        ? langProvider.translate('backup_type_auto')
        : langProvider.translate('backup_type_manual');
    final int ts = int.tryParse('${entry['ts']}') ?? 0;
    final date = DateTime.fromMillisecondsSinceEpoch(ts);
    final dateStr = DateFormat('dd/MM/yyyy HH:mm').format(date);
    final theme = Theme.of(context);
    final color = isAuto
        ? theme.colorScheme.primary
        : theme.colorScheme.errorContainer;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.15),
            ),
            child: Icon(
              isAuto ? Icons.schedule : Icons.cloud_upload,
              size: 16,
              color: color,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateStr,
                  style: TextStyle(
                    color: Theme.of(context).textTheme.bodyLarge?.color,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  typeText,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showStartOptionPicker(
    BuildContext context,
    RadioProvider radio,
    LanguageProvider langProvider,
  ) {
    final options = [
      {'code': 'none', 'label': langProvider.translate('none')},
      {'code': 'last', 'label': langProvider.translate('last_played')},
      {'code': 'specific', 'label': langProvider.translate('specific_station')},
    ];

    _showGlassPicker(
      context,
      title: langProvider.translate('startup_playback'),
      options: options,
      currentValue: radio.startOption,
      onSelect: (code) {
        radio.setStartOption(code);
        if (code == 'specific') {
          // Apriamo il selettore stazione dopo una breve attesa per permettere alla modale corrente di chiudersi
          Future.delayed(const Duration(milliseconds: 300), () {
            if (context.mounted) {
              _showStationPicker(context, radio, langProvider);
            }
          });
        }
      },
    );
  }

  void _showGlassPicker(
    BuildContext context, {
    required String title,
    required List<Map<String, String>> options,
    required String currentValue,
    required Function(String) onSelect,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.4,
          minChildSize: 0.2,
          maxChildSize: 0.6,
          expand: false,
          builder: (ctx, scrollController) {
            final cardColor = Theme.of(context).cardColor;
            final contrastColor = cardColor.computeLuminance() > 0.5
                ? Colors.black
                : Colors.white;

            return ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        cardColor.withValues(alpha: 0.4),
                        cardColor.withValues(alpha: 0.6),
                      ],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    border: Border(
                      top: BorderSide(
                        color: contrastColor.withValues(alpha: 0.1),
                        width: 0.5,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, -5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          title,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).textTheme.titleLarge?.color,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollController,
                          itemCount: options.length,
                          itemBuilder: (ctx, index) {
                            final option = options[index];
                            final isSelected = currentValue == option['code'];
                            return Material(
                              color: Colors.black.withValues(alpha: 0.001),
                              child: ListTile(
                                title: Text(
                                  option['label']!,
                                  style: TextStyle(
                                    color: isSelected
                                        ? Theme.of(context).primaryColor
                                        : Theme.of(
                                            context,
                                          ).textTheme.bodyLarge?.color,
                                    fontWeight: isSelected
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                                trailing: isSelected
                                    ? Icon(
                                        Icons.check,
                                        color: Theme.of(context).primaryColor,
                                      )
                                    : null,
                                onTap: () {
                                  onSelect(option['code']!);
                                  Navigator.pop(ctx);
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showStationPicker(
    BuildContext context,
    RadioProvider radio,
    LanguageProvider langProvider, {
    void Function(Station)? onStationSelected,
  }) {
    final favorites = radio.stations
        .where((s) => radio.favorites.contains(s.id))
        .toList();
    final all = radio.stations;
    final displayList = favorites.isNotEmpty ? favorites : all;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.5),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    langProvider.translate('select_station'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: ListView.builder(
                      itemCount: displayList.length,
                      itemBuilder: (context, index) {
                        final station = displayList[index];
                        return Material(
                          color: Colors.black.withValues(alpha: 0.001),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.white10,
                              backgroundImage:
                                  station.logo != null &&
                                      station.logo!.isNotEmpty
                                  ? (station.logo!.startsWith('http')
                                        ? NetworkImage(station.logo!)
                                        : AssetImage(station.logo!)
                                              as ImageProvider)
                                  : null,
                              child:
                                  station.logo == null || station.logo!.isEmpty
                                  ? const Icon(Icons.radio, color: Colors.white)
                                  : null,
                            ),
                            title: Text(
                              station.name,
                              style: const TextStyle(color: Colors.white),
                            ),
                            onTap: () {
                              if (onStationSelected != null) {
                                onStationSelected(station);
                              } else {
                                radio.setStartupStationId(station.id);
                              }
                              Navigator.pop(ctx);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _formatDuration(Duration? d) {
    if (d == null) return "00:00";
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    return "${twoDigits(d.inHours)}:${twoDigits(d.inMinutes.remainder(60))}";
  }

  void _showTimePicker(
    BuildContext context, {
    required RadioProvider radio,
    required LanguageProvider langProvider,
    required bool isDuration,
    required String title,
  }) {
    int selectedHour = isDuration ? radio.sleepTimerDuration.inHours : DateTime.now().hour;
    int selectedMinute = isDuration ? radio.sleepTimerDuration.inMinutes.remainder(60) : DateTime.now().minute;

    showModalBottomSheet(
      context: context,
      backgroundColor:Theme.of(context).cardColor.withValues(alpha: 0.7),
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.45,
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).textTheme.titleLarge?.color,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildTimeColumn(
                          context: context,
                          max: 23,
                          current: selectedHour,
                          onChanged: (val) => setModalState(() => selectedHour = val),
                        ),
                        Text(":", style: TextStyle(color: Theme.of(context).textTheme.bodyLarge?.color, fontSize: 30, fontWeight: FontWeight.bold)),
                        _buildTimeColumn(
                          context: context,
                          max: 59,
                          current: selectedMinute,
                          onChanged: (val) => setModalState(() => selectedMinute = val),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: SizedBox(
                      width: double.infinity,
                      height: 55,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).primaryColor,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        ),
                        onPressed: () {
                          if (isDuration) {
                            radio.setSleepTimerDuration(Duration(hours: selectedHour, minutes: selectedMinute));
                          }
                          Navigator.pop(ctx);
                        },
                        child: Text(langProvider.translate('done').toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTimeColumn({required BuildContext context, required int max, required int current, required ValueChanged<int> onChanged}) {
    return SizedBox(
      width: 80,
      child: ListWheelScrollView.useDelegate(
        itemExtent: 50,
        perspective: 0.005,
        diameterRatio: 1.2,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: max + 1,
          builder: (context, index) {
            final isSelected = index == current;
            return Center(
              child: Text(
                index.toString().padLeft(2, '0'),
                style: TextStyle(
                  color: isSelected ? Theme.of(context).textTheme.bodyLarge?.color : Theme.of(context).textTheme.bodyMedium?.color?.withValues(alpha: 0.5),
                  fontSize: isSelected ? 28 : 20,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            );
          },
        ),
        controller: FixedExtentScrollController(initialItem: current),
      ),
    );
  }
}
