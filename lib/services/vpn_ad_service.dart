import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import '../providers/config_provider.dart';

class VpnAdService {
  // Real Production AdMob IDs (fallbacks when Admin Panel has not overridden or still has test IDs)
  static const String defaultAppId = 'ca-app-pub-7123383137224753~6165158796';
  static const String defaultBannerId = 'ca-app-pub-7123383137224753/9602354272';
  static const String defaultInterstitialId = 'ca-app-pub-7123383137224753/2226572923';
  static const String defaultRewardedInterstitialId = 'ca-app-pub-7123383137224753/6065920595';
  static const String defaultRewardedId = 'ca-app-pub-7123383137224753/9989512873';
  static const String defaultNativeId = 'ca-app-pub-7123383137224753/5319815139';
  static const String defaultAppOpenId = 'ca-app-pub-7123383137224753/3623590080';

  static bool _isSdkInitialized = false;
  static bool _isInitializingSdk = false;
  static InterstitialAd? _cachedInterstitialAd;
  static RewardedInterstitialAd? _cachedRewardedInterstitialAd;
  static RewardedAd? _cachedRewardedAd;
  static AppOpenAd? _cachedAppOpenAd;
  static bool _hasShownAppOpenThisSession = false;

  static String _loadedInterstitialId = '';
  static String _loadedRewardedInterstitialId = '';
  static String _loadedRewardedId = '';

  static bool _isLoadingInterstitial = false;
  static bool _isLoadingRewardedInterstitial = false;
  static bool _isLoadingRewarded = false;
  static bool _isLoadingAppOpen = false;

  /// Resolves a dynamic Ad Unit ID from Admin Panel, automatically replacing blank or Google test IDs with real production IDs.
  static String _resolveUnitId(dynamic raw, String fallback) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty || s.startsWith('ca-app-pub-3940256099942544')) {
      return fallback;
    }
    return s;
  }

  static Future<bool> ensureInitialized() async {
    if (_isSdkInitialized) return true;
    if (_isInitializingSdk) return false;
    _isInitializingSdk = true;
    try {
      await MobileAds.instance.initialize();
      _isSdkInitialized = true;
    } catch (e) {
      debugPrint('MobileAds init error: $e');
      _isSdkInitialized = false;
    } finally {
      _isInitializingSdk = false;
    }
    return _isSdkInitialized;
  }

  /// Check if master ads are enabled from Admin Panel
  static bool isAdsGloballyEnabled(BuildContext context) {
    final ads = context.read<ConfigProvider>().ads;
    return _isMasterEnabledFromMap(ads);
  }

  static bool _isMasterEnabledFromMap(Map<String, dynamic> ads) {
    if (ads.isEmpty) return true;
    if (ads.containsKey('admob_status')) {
      return ads['admob_status'] == 'enabled';
    }
    if (ads.containsKey('status')) {
      return ads['status'] == 'enabled';
    }
    return ads['ads_enabled'] as bool? ?? true;
  }

  /// Default policy: Video Ad (rewarded) is ON by default; all other formats follow Admin Panel switches.
  static bool _isFormatEnabledFromMap(Map<String, dynamic> ads, String format) {
    if (!_isMasterEnabledFromMap(ads)) return false;
    switch (format) {
      case 'banner':
        return ads['banner_enabled'] as bool? ?? (ads['admob_banner_enabled'] as bool? ?? false);
      case 'interstitial':
        return ads['interstitial_enabled'] as bool? ?? (ads['admob_interstitial_enabled'] as bool? ?? false);
      case 'rewarded_interstitial':
        return ads['rewarded_interstitial_enabled'] as bool? ??
            (ads['admob_rewarded_interstitial_enabled'] as bool? ?? false);
      case 'rewarded':
        return ads['rewarded_enabled'] as bool? ?? (ads['admob_rewarded_enabled'] as bool? ?? true);
      case 'native':
        return ads['native_enabled'] as bool? ?? (ads['admob_native_enabled'] as bool? ?? false);
      case 'app_open':
        return ads['app_open_enabled'] as bool? ?? (ads['admob_app_open_enabled'] as bool? ?? false);
      default:
        return false;
    }
  }

  /// Check if a specific ad format is enabled in Admin Panel
  static bool isAdFormatEnabled(BuildContext context, String format) {
    final ads = context.read<ConfigProvider>().ads;
    return _isFormatEnabledFromMap(ads, format);
  }

  /// Get the admin-configured START button click ad delay in seconds (default 3s)
  static int getStartButtonAdDelaySeconds(BuildContext context) {
    final ads = context.read<ConfigProvider>().ads;
    final delay = ads['ad_delay_seconds'];
    if (delay is int && delay > 0) return delay;
    if (delay is String) {
      final parsed = int.tryParse(delay);
      if (parsed != null && parsed > 0) return parsed;
    }
    return 3;
  }

  /// Preload enabled ads using dynamic Ad Unit IDs from Admin Panel
  static Future<void> preloadAds(Map<String, dynamic> ads) async {
    if (!_isMasterEnabledFromMap(ads)) return;
    final ready = await ensureInitialized();
    if (!ready) return;

    if (_isFormatEnabledFromMap(ads, 'interstitial')) {
      final interId = _resolveUnitId(ads['admob_interstitial_id'] ?? ads['interstitial_id'] ?? ads['interstitial'], defaultInterstitialId);
      if (_cachedInterstitialAd == null && !_isLoadingInterstitial) {
        _loadInterstitial(interId);
      }
    }

    if (_isFormatEnabledFromMap(ads, 'rewarded_interstitial')) {
      final riId = _resolveUnitId(
        ads['admob_rewarded_interstitial_id'] ?? ads['rewarded_interstitial_id'] ?? ads['rewarded_interstitial'],
        defaultRewardedInterstitialId,
      );
      if (_cachedRewardedInterstitialAd == null && !_isLoadingRewardedInterstitial) {
        _loadRewardedInterstitial(riId);
      }
    }

    if (_isFormatEnabledFromMap(ads, 'rewarded')) {
      final rewardId = _resolveUnitId(ads['admob_rewarded_id'] ?? ads['rewarded_id'] ?? ads['rewarded'], defaultRewardedId);
      if (_cachedRewardedAd == null && !_isLoadingRewarded) {
        _loadRewarded(rewardId);
      }
    }

    if (_isFormatEnabledFromMap(ads, 'app_open') && !_hasShownAppOpenThisSession) {
      final appOpenId = _resolveUnitId(ads['admob_app_open_id'] ?? ads['app_open_id'] ?? ads['app_open'], defaultAppOpenId);
      if (_cachedAppOpenAd == null && !_isLoadingAppOpen) {
        _loadAndShowAppOpen(appOpenId);
      }
    }
  }

  static void _loadInterstitial(String adUnitId) {
    _isLoadingInterstitial = true;
    InterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _cachedInterstitialAd = ad;
          _loadedInterstitialId = adUnitId;
          _isLoadingInterstitial = false;
        },
        onAdFailedToLoad: (_) {
          _cachedInterstitialAd = null;
          _isLoadingInterstitial = false;
        },
      ),
    );
  }

  static void _loadRewardedInterstitial(String adUnitId) {
    _isLoadingRewardedInterstitial = true;
    RewardedInterstitialAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _cachedRewardedInterstitialAd = ad;
          _loadedRewardedInterstitialId = adUnitId;
          _isLoadingRewardedInterstitial = false;
        },
        onAdFailedToLoad: (_) {
          _cachedRewardedInterstitialAd = null;
          _isLoadingRewardedInterstitial = false;
        },
      ),
    );
  }

  static void _loadRewarded(String adUnitId) {
    _isLoadingRewarded = true;
    RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _cachedRewardedAd = ad;
          _loadedRewardedId = adUnitId;
          _isLoadingRewarded = false;
        },
        onAdFailedToLoad: (_) {
          _cachedRewardedAd = null;
          _isLoadingRewarded = false;
        },
      ),
    );
  }

  static void _loadAndShowAppOpen(String adUnitId) {
    _isLoadingAppOpen = true;
    AppOpenAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _cachedAppOpenAd = ad;
          _isLoadingAppOpen = false;
          if (!_hasShownAppOpenThisSession) {
            _hasShownAppOpenThisSession = true;
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (a) {
                a.dispose();
                _cachedAppOpenAd = null;
              },
              onAdFailedToShowFullScreenContent: (a, _) {
                a.dispose();
                _cachedAppOpenAd = null;
              },
            );
            ad.show();
          }
        },
        onAdFailedToLoad: (_) {
          _cachedAppOpenAd = null;
          _isLoadingAppOpen = false;
        },
      ),
    );
  }

  /// Show enabled full-screen ad after the admin-configured delay when START is clicked.
  /// Priority: Interstitial (if enabled) -> Rewarded Interstitial (if enabled) -> Rewarded Video (default).
  static Future<void> showDelayedConnectAd(
    BuildContext context, {
    VoidCallback? onFinished,
  }) async {
    final ads = context.read<ConfigProvider>().ads;
    if (!_isMasterEnabledFromMap(ads)) {
      onFinished?.call();
      return;
    }
    final ready = await ensureInitialized();
    if (!ready) {
      onFinished?.call();
      return;
    }

    final interEnabled = _isFormatEnabledFromMap(ads, 'interstitial');
    final riEnabled = _isFormatEnabledFromMap(ads, 'rewarded_interstitial');
    final rewardedEnabled = _isFormatEnabledFromMap(ads, 'rewarded');

    void tryRewardedVideoFallback() {
      if (!rewardedEnabled) {
        onFinished?.call();
        return;
      }
      final rewardId = _resolveUnitId(ads['admob_rewarded_id'] ?? ads['rewarded_id'] ?? ads['rewarded'], defaultRewardedId);
      if (_cachedRewardedAd != null && _loadedRewardedId == rewardId) {
        final ad = _cachedRewardedAd!;
        _cachedRewardedAd = null;
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (a) {
            a.dispose();
            _loadRewarded(rewardId);
            onFinished?.call();
          },
          onAdFailedToShowFullScreenContent: (a, _) {
            a.dispose();
            _loadRewarded(rewardId);
            onFinished?.call();
          },
        );
        ad.show(onUserEarnedReward: (_, _) {});
        return;
      }
      RewardedAd.load(
        adUnitId: rewardId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (a) {
                a.dispose();
                _loadRewarded(rewardId);
                onFinished?.call();
              },
              onAdFailedToShowFullScreenContent: (a, _) {
                a.dispose();
                onFinished?.call();
              },
            );
            ad.show(onUserEarnedReward: (_, _) {});
          },
          onAdFailedToLoad: (err) {
            debugPrint('Connect RewardedAd failed: ${err.code} ${err.message}');
            onFinished?.call();
          },
        ),
      );
    }

    void tryRewardedInterstitialFallback() {
      if (!riEnabled) {
        tryRewardedVideoFallback();
        return;
      }
      final riId = _resolveUnitId(
        ads['admob_rewarded_interstitial_id'] ?? ads['rewarded_interstitial_id'] ?? ads['rewarded_interstitial'],
        defaultRewardedInterstitialId,
      );
      if (_cachedRewardedInterstitialAd != null && _loadedRewardedInterstitialId == riId) {
        final ad = _cachedRewardedInterstitialAd!;
        _cachedRewardedInterstitialAd = null;
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (a) {
            a.dispose();
            _loadRewardedInterstitial(riId);
            onFinished?.call();
          },
          onAdFailedToShowFullScreenContent: (a, _) {
            a.dispose();
            _loadRewardedInterstitial(riId);
            onFinished?.call();
          },
        );
        ad.show(onUserEarnedReward: (_, _) {});
        return;
      }
      RewardedInterstitialAd.load(
        adUnitId: riId,
        request: const AdRequest(),
        rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (a) {
                a.dispose();
                _loadRewardedInterstitial(riId);
                onFinished?.call();
              },
              onAdFailedToShowFullScreenContent: (a, _) {
                a.dispose();
                onFinished?.call();
              },
            );
            ad.show(onUserEarnedReward: (_, _) {});
          },
          onAdFailedToLoad: (err) {
            debugPrint('Connect RewardedInterstitial failed: ${err.code} ${err.message}');
            tryRewardedVideoFallback();
          },
        ),
      );
    }

    if (interEnabled) {
      final adUnitId = _resolveUnitId(ads['admob_interstitial_id'] ?? ads['interstitial_id'] ?? ads['interstitial'], defaultInterstitialId);
      if (_cachedInterstitialAd != null && _loadedInterstitialId == adUnitId) {
        final ad = _cachedInterstitialAd!;
        _cachedInterstitialAd = null;
        ad.fullScreenContentCallback = FullScreenContentCallback(
          onAdDismissedFullScreenContent: (a) {
            a.dispose();
            _loadInterstitial(adUnitId);
            onFinished?.call();
          },
          onAdFailedToShowFullScreenContent: (a, _) {
            a.dispose();
            _loadInterstitial(adUnitId);
            onFinished?.call();
          },
        );
        await ad.show();
        return;
      }

      InterstitialAd.load(
        adUnitId: adUnitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            ad.fullScreenContentCallback = FullScreenContentCallback(
              onAdDismissedFullScreenContent: (a) {
                a.dispose();
                _loadInterstitial(adUnitId);
                onFinished?.call();
              },
              onAdFailedToShowFullScreenContent: (a, _) {
                a.dispose();
                onFinished?.call();
              },
            );
            ad.show();
          },
          onAdFailedToLoad: (err) {
            debugPrint('Connect Interstitial failed: ${err.code} ${err.message}');
            tryRewardedInterstitialFallback();
          },
        ),
      );
      return;
    }

    tryRewardedInterstitialFallback();
  }

  /// Legacy alias
  static Future<void> showConnectAd(
    BuildContext context, {
    required VoidCallback onDone,
  }) async {
    onDone();
    final delaySec = getStartButtonAdDelaySeconds(context);
    Future.delayed(Duration(seconds: delaySec), () {
      if (context.mounted) {
        showDelayedConnectAd(context);
      }
    });
  }

  /// Show Google AdMob Rewarded Video Ad to earn +5 hours (300 minutes) VPN time
  static Future<void> showRewardedAd(
    BuildContext context, {
    required Function(int bonusMinutes) onReward,
  }) async {
    final ads = context.read<ConfigProvider>().ads;
    final isGlobalEnabled = _isMasterEnabledFromMap(ads);
    final isRewardedActive = _isFormatEnabledFromMap(ads, 'rewarded');
    final rewardMinutes = (ads['reward_minutes'] as int?) ?? (ads['reward_ad_add_minutes'] as int?) ?? 300;
    final adUnitId = _resolveUnitId(ads['admob_rewarded_id'] ?? ads['rewarded_id'] ?? ads['rewarded'], defaultRewardedId);

    if (!isGlobalEnabled || !isRewardedActive || adUnitId.isEmpty) {
      onReward(rewardMinutes);
      return;
    }
    await ensureInitialized();

    if (_cachedRewardedAd != null && _loadedRewardedId == adUnitId) {
      final ad = _cachedRewardedAd!;
      _cachedRewardedAd = null;
      bool earned = false;
      ad.fullScreenContentCallback = FullScreenContentCallback(
        onAdDismissedFullScreenContent: (a) {
          a.dispose();
          _loadRewarded(adUnitId);
          if (earned) {
            onReward(rewardMinutes);
          }
        },
        onAdFailedToShowFullScreenContent: (a, _) {
          a.dispose();
          _loadRewarded(adUnitId);
        },
      );
      await ad.show(onUserEarnedReward: (adView, rewardItem) {
        earned = true;
      });
      return;
    }

    bool cancelled = false;
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          content: const Row(
            children: [
              CircularProgressIndicator(color: Color(0xFF2E7D32)),
              SizedBox(width: 16),
              Expanded(child: Text('Loading Video Ad...')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                cancelled = true;
                Navigator.of(ctx).pop();
              },
              child: const Text('Back to App'),
            ),
          ],
        ),
      );
    }

    RewardedAd.load(
      adUnitId: adUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (cancelled) {
            ad.dispose();
            return;
          }
          if (context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
          }
          bool earned = false;
          ad.fullScreenContentCallback = FullScreenContentCallback(
            onAdDismissedFullScreenContent: (a) {
              a.dispose();
              _loadRewarded(adUnitId);
              if (earned) {
                onReward(rewardMinutes);
              }
            },
            onAdFailedToShowFullScreenContent: (a, _) {
              a.dispose();
            },
          );
          ad.show(onUserEarnedReward: (adView, rewardItem) {
            earned = true;
          });
        },
        onAdFailedToLoad: (_) {
          if (!cancelled && context.mounted && Navigator.of(context).canPop()) {
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Video ad not ready yet. Please try again in a few seconds.'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        },
      ),
    );
  }
}

/// Dynamic Real Google AdMob Banner Widget synced with Admin Panel
class VpnBannerAdWidget extends StatefulWidget {
  const VpnBannerAdWidget({super.key});

  @override
  State<VpnBannerAdWidget> createState() => _VpnBannerAdWidgetState();
}

class _VpnBannerAdWidgetState extends State<VpnBannerAdWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  String _currentUnitId = '';

  Future<void> _loadBanner(String adUnitId) async {
    if (_currentUnitId == adUnitId && _bannerAd != null) return;
    _currentUnitId = adUnitId;
    _bannerAd?.dispose();
    _bannerAd = null;
    _isLoaded = false;

    final ready = await VpnAdService.ensureInitialized();
    if (!ready || !mounted) return;

    try {
      final banner = BannerAd(
        adUnitId: adUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (_) {
            if (mounted) {
              setState(() => _isLoaded = true);
            }
          },
          onAdFailedToLoad: (ad, _) {
            ad.dispose();
            if (mounted) {
              setState(() {
                _bannerAd = null;
                _isLoaded = false;
              });
            }
          },
        ),
      );
      _bannerAd = banner;
      await banner.load();
    } catch (e) {
      debugPrint('BannerAd load error: $e');
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ads = context.watch<ConfigProvider>().ads;
    final isBannerEnabled = VpnAdService._isFormatEnabledFromMap(ads, 'banner');
    final bannerId = VpnAdService._resolveUnitId(
      ads['admob_banner_id'] ?? ads['banner_id'] ?? ads['banner'],
      VpnAdService.defaultBannerId,
    );

    if (!isBannerEnabled || bannerId.isEmpty) {
      return const SizedBox.shrink();
    }

    if (_currentUnitId != bannerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadBanner(bannerId);
      });
    }

    if (!_isLoaded || _bannerAd == null) {
      return const SizedBox(height: 50);
    }

    return SizedBox(
      width: _bannerAd!.size.width.toDouble(),
      height: _bannerAd!.size.height.toDouble(),
      child: AdWidget(ad: _bannerAd!),
    );
  }
}

/// Dynamic Real Google AdMob Native Ad Card synced with Admin Panel
class VpnNativeAdCard extends StatefulWidget {
  const VpnNativeAdCard({super.key});

  @override
  State<VpnNativeAdCard> createState() => _VpnNativeAdCardState();
}

class _VpnNativeAdCardState extends State<VpnNativeAdCard> {
  NativeAd? _nativeAd;
  bool _isLoaded = false;
  String _currentUnitId = '';

  Future<void> _loadNative(String adUnitId) async {
    if (_currentUnitId == adUnitId && _nativeAd != null) return;
    _currentUnitId = adUnitId;
    _nativeAd?.dispose();
    _nativeAd = null;
    _isLoaded = false;

    final ready = await VpnAdService.ensureInitialized();
    if (!ready || !mounted) return;

    try {
      final ad = NativeAd(
        adUnitId: adUnitId,
        request: const AdRequest(),
        nativeTemplateStyle: NativeTemplateStyle(
          templateType: TemplateType.small,
          mainBackgroundColor: Colors.white,
          cornerRadius: 12.0,
        ),
        listener: NativeAdListener(
          onAdLoaded: (_) {
            if (mounted) {
              setState(() => _isLoaded = true);
            }
          },
          onAdFailedToLoad: (failedAd, _) {
            failedAd.dispose();
            if (mounted) {
              setState(() {
                _nativeAd = null;
                _isLoaded = false;
              });
            }
          },
        ),
      );
      _nativeAd = ad;
      await ad.load();
    } catch (e) {
      debugPrint('NativeAd load error: $e');
    }
  }

  @override
  void dispose() {
    _nativeAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ads = context.watch<ConfigProvider>().ads;
    final isNativeEnabled = VpnAdService._isFormatEnabledFromMap(ads, 'native');
    final nativeId = VpnAdService._resolveUnitId(
      ads['admob_native_id'] ?? ads['native_id'] ?? ads['native'],
      VpnAdService.defaultNativeId,
    );

    if (!isNativeEnabled || nativeId.isEmpty) {
      return const SizedBox.shrink();
    }

    if (_currentUnitId != nativeId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadNative(nativeId);
      });
    }

    if (!_isLoaded || _nativeAd == null) {
      return const SizedBox.shrink();
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 320, minHeight: 90, maxHeight: 120),
      child: AdWidget(ad: _nativeAd!),
    );
  }
}
