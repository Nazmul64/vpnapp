import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import '../providers/config_provider.dart';

class VpnAdService {
  static bool _isSdkInitialized = false;
  static bool _isInitializingSdk = false;
  static InterstitialAd? _cachedInterstitialAd;
  static RewardedAd? _cachedRewardedAd;
  static String _loadedInterstitialId = '';
  static String _loadedRewardedId = '';
  static bool _isLoadingInterstitial = false;
  static bool _isLoadingRewarded = false;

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
    if (ads.isEmpty) return true; // Default enabled until synced
    if (ads.containsKey('admob_status')) {
      return ads['admob_status'] == 'enabled';
    }
    if (ads.containsKey('status')) {
      return ads['status'] == 'enabled';
    }
    return ads['ads_enabled'] as bool? ?? true;
  }

  /// Check if a specific ad format is enabled in Admin Panel
  static bool isAdFormatEnabled(BuildContext context, String format) {
    if (!isAdsGloballyEnabled(context)) return false;
    final ads = context.read<ConfigProvider>().ads;
    switch (format) {
      case 'banner':
        return ads['banner_enabled'] as bool? ?? (ads['admob_banner_enabled'] as bool? ?? true);
      case 'interstitial':
        return ads['interstitial_enabled'] as bool? ?? (ads['admob_interstitial_enabled'] as bool? ?? true);
      case 'rewarded':
        return ads['rewarded_enabled'] as bool? ?? (ads['admob_rewarded_enabled'] as bool? ?? true);
      case 'native':
        return ads['native_enabled'] as bool? ?? (ads['admob_native_enabled'] as bool? ?? true);
      case 'app_open':
        return ads['app_open_enabled'] as bool? ?? (ads['admob_app_open_enabled'] as bool? ?? true);
      default:
        return false;
    }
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

  /// Preload Interstitial and Rewarded ads using dynamic Ad Unit IDs from Admin Panel
  static Future<void> preloadAds(Map<String, dynamic> ads) async {
    if (!_isMasterEnabledFromMap(ads)) return;
    final ready = await ensureInitialized();
    if (!ready) return;

    final interActive = ads['interstitial_enabled'] as bool? ?? (ads['admob_interstitial_enabled'] as bool? ?? true);
    final interId = (ads['admob_interstitial_id'] ?? ads['interstitial_id'] ?? 'ca-app-pub-3940256099942544/1033173712').toString().trim();
    if (interActive && interId.isNotEmpty && _cachedInterstitialAd == null && !_isLoadingInterstitial) {
      _loadInterstitial(interId);
    }

    final rewardActive = ads['rewarded_enabled'] as bool? ?? (ads['admob_rewarded_enabled'] as bool? ?? true);
    final rewardId = (ads['admob_rewarded_id'] ?? ads['rewarded_id'] ?? 'ca-app-pub-3940256099942544/5224354917').toString().trim();
    if (rewardActive && rewardId.isNotEmpty && _cachedRewardedAd == null && !_isLoadingRewarded) {
      _loadRewarded(rewardId);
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

  /// Show Google AdMob Interstitial Ad after the admin-configured delay when START is clicked
  static Future<void> showDelayedConnectAd(
    BuildContext context, {
    VoidCallback? onFinished,
  }) async {
    final ads = context.read<ConfigProvider>().ads;
    final isGlobalEnabled = _isMasterEnabledFromMap(ads);
    final isInterstitialActive = ads['interstitial_enabled'] as bool? ?? (ads['admob_interstitial_enabled'] as bool? ?? true);

    if (!isGlobalEnabled || !isInterstitialActive) {
      onFinished?.call();
      return;
    }

    final adUnitId = (ads['admob_interstitial_id'] ?? ads['interstitial_id'] ?? 'ca-app-pub-3940256099942544/1033173712').toString().trim();
    if (adUnitId.isEmpty) {
      onFinished?.call();
      return;
    }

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

    // Load and show directly if not yet cached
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
        onAdFailedToLoad: (_) {
          onFinished?.call();
        },
      ),
    );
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
    final isRewardedActive = ads['rewarded_enabled'] as bool? ?? (ads['admob_rewarded_enabled'] as bool? ?? true);
    final rewardMinutes = (ads['reward_minutes'] as int?) ?? (ads['reward_ad_add_minutes'] as int?) ?? 300;
    final adUnitId = (ads['admob_rewarded_id'] ?? ads['rewarded_id'] ?? 'ca-app-pub-3940256099942544/5224354917').toString().trim();

    if (!isGlobalEnabled || !isRewardedActive || adUnitId.isEmpty) {
      onReward(rewardMinutes);
      return;
    }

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

    // Show clean loading indicator while fetching real AdMob rewarded ad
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
              Expanded(child: Text('Loading Rewarded Ad...')),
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
                content: Text('Ad not ready yet. Please try again in a few seconds.'),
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
    final isMasterEnabled = VpnAdService._isMasterEnabledFromMap(ads);
    final isBannerEnabled = ads['banner_enabled'] as bool? ?? (ads['admob_banner_enabled'] as bool? ?? true);
    final bannerId = (ads['admob_banner_id'] ?? ads['banner_id'] ?? 'ca-app-pub-3940256099942544/6300978111').toString().trim();

    if (!isMasterEnabled || !isBannerEnabled || bannerId.isEmpty) {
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

/// Optional Native Ad placeholder
class VpnNativeAdCard extends StatelessWidget {
  const VpnNativeAdCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
