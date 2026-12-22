import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../services/native_ad_pool.dart';

// ─────────────────────────────────────────────────────────
//  Ad Unit IDs (test + production)
// ─────────────────────────────────────────────────────────
class _AdUnits {
  // Banner
  static const String bannerTest = 'ca-app-pub-3940256099942544/6300978111';
  static const String bannerProd = 'ca-app-pub-3351319116434923/3527481038';

  // Interstitial
  static const String interstitialTest =
      'ca-app-pub-3940256099942544/1033173712';
  static const String interstitialProd =
      'ca-app-pub-3351319116434923/5813365382';

  // Rewarded (Annunci con premio)
  static const String rewardedTest =
      'ca-app-pub-3940256099942544/5224354917';
  static const String rewardedProd =
      'ca-app-pub-3351319116434923/2436643024';

  // Native
  static const String nativeTest = 'ca-app-pub-3940256099942544/2247696110';
  static const String nativeProd = 'ca-app-pub-3351319116434923/8986498334';
}

// ─────────────────────────────────────────────────────────
//  Modelli per Risultato Asta e Waterfall
// ─────────────────────────────────────────────────────────
class _AdapterAttempt {
  final String adSourceName;
  final String adapterClassName;
  final int latencyMillis;
  final String? errorMessage;
  final int? errorCode;
  final bool isWinner;

  const _AdapterAttempt({
    required this.adSourceName,
    required this.adapterClassName,
    required this.latencyMillis,
    this.errorMessage,
    this.errorCode,
    required this.isWinner,
  });
}

class _AuctionResult {
  final String? winningSource;
  final String? winningAdapter;
  final String? instanceName;
  final String? instanceId;
  final int? latencyMillis;
  final double? paidValue;
  final String? paidCurrency;
  final String? mediationGroupName;
  final List<_AdapterAttempt> waterfall;

  const _AuctionResult({
    this.winningSource,
    this.winningAdapter,
    this.instanceName,
    this.instanceId,
    this.latencyMillis,
    this.paidValue,
    this.paidCurrency,
    this.mediationGroupName,
    this.waterfall = const [],
  });

  bool get hasData =>
      winningSource != null ||
      winningAdapter != null ||
      waterfall.isNotEmpty ||
      mediationGroupName != null;
}

// ─────────────────────────────────────────────────────────
//  Screen
// ─────────────────────────────────────────────────────────
class AdsTestScreen extends StatefulWidget {
  const AdsTestScreen({super.key});

  @override
  State<AdsTestScreen> createState() => _AdsTestScreenState();
}

class _AdsTestScreenState extends State<AdsTestScreen> {
  bool _useProdIds = false;

  // Custom ID Overrides (per forzare Ad Unit personalizzate)
  bool _customIdsEnabled = false;
  final TextEditingController _bannerCustomCtrl =
      TextEditingController(text: _AdUnits.bannerProd);
  final TextEditingController _interstitialCustomCtrl =
      TextEditingController(text: _AdUnits.interstitialProd);
  final TextEditingController _rewardedCustomCtrl =
      TextEditingController(text: _AdUnits.rewardedProd);
  final TextEditingController _nativeCustomCtrl =
      TextEditingController(text: _AdUnits.nativeProd);

  // ── Banner ──────────────────────────────────────────────
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;
  bool _bannerLoading = false;
  String? _bannerError;
  _AuctionResult _bannerAuction = const _AuctionResult();

  // ── Interstitial ────────────────────────────────────────
  InterstitialAd? _interstitialAd;
  bool _interstitialLoaded = false;
  bool _interstitialLoading = false;
  String? _interstitialError;
  _AuctionResult _interstitialAuction = const _AuctionResult();

  // ── Rewarded (Premio) ───────────────────────────────────
  RewardedAd? _rewardedAd;
  bool _rewardedLoaded = false;
  bool _rewardedLoading = false;
  String? _rewardedError;
  _AuctionResult _rewardedAuction = const _AuctionResult();
  String? _rewardEarned;

  // ── Native ──────────────────────────────────────────────
  NativeAd? _nativeAd;
  bool _nativeLoaded = false;
  bool _nativeLoading = false;
  String? _nativeError;
  _AuctionResult _nativeAuction = const _AuctionResult();

  @override
  void initState() {
    super.initState();

    // Assicura che il test device sia registrato
    MobileAds.instance.updateRequestConfiguration(
      RequestConfiguration(
        testDeviceIds: const [
          '541726EEEF042B0E6256A819CCC7837D',
        ],
      ),
    );
  }

  @override
  void dispose() {
    _bannerCustomCtrl.dispose();
    _interstitialCustomCtrl.dispose();
    _rewardedCustomCtrl.dispose();
    _nativeCustomCtrl.dispose();
    _bannerAd?.dispose();
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
    _nativeAd?.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────
  String get _bannerUnit {
    if (_customIdsEnabled && _bannerCustomCtrl.text.trim().isNotEmpty) {
      return _bannerCustomCtrl.text.trim();
    }
    return _useProdIds ? _AdUnits.bannerProd : _AdUnits.bannerTest;
  }

  String get _interstitialUnit {
    if (_customIdsEnabled && _interstitialCustomCtrl.text.trim().isNotEmpty) {
      return _interstitialCustomCtrl.text.trim();
    }
    return _useProdIds ? _AdUnits.interstitialProd : _AdUnits.interstitialTest;
  }

  String get _rewardedUnit {
    if (_customIdsEnabled && _rewardedCustomCtrl.text.trim().isNotEmpty) {
      return _rewardedCustomCtrl.text.trim();
    }
    return _useProdIds ? _AdUnits.rewardedProd : _AdUnits.rewardedTest;
  }

  String get _nativeUnit {
    if (_customIdsEnabled && _nativeCustomCtrl.text.trim().isNotEmpty) {
      return _nativeCustomCtrl.text.trim();
    }
    return _useProdIds ? _AdUnits.nativeProd : _AdUnits.nativeTest;
  }

  // ─────────────────────────────────────────────────────────
  //  Estrazione dettagli Asta
  // ─────────────────────────────────────────────────────────
  static String _formatAdapterName(String adapterClass) {
    final lower = adapterClass.toLowerCase();
    if (lower.contains('ironsource')) return 'IronSource (LevelPlay)';
    if (lower.contains('admob')) return 'Google AdMob';
    if (lower.contains('unity')) return 'Unity Ads';
    if (lower.contains('meta') || lower.contains('facebook')) {
      return 'Meta Audience Network';
    }
    if (lower.contains('applovin')) return 'AppLovin';
    if (lower.contains('vungle') || lower.contains('liftoff')) {
      return 'Liftoff (Vungle)';
    }
    if (lower.contains('mintegral')) return 'Mintegral';
    return adapterClass.split('.').last;
  }

  _AuctionResult _extractAuction(
    ResponseInfo? info, {
    double? paidValue,
    String? paidCurrency,
  }) {
    if (info == null) return const _AuctionResult();

    final winner = info.loadedAdapterResponseInfo;
    final groupName = info.responseExtras['mediation_group_name'] as String?;

    final List<_AdapterAttempt> attempts = [];
    if (info.adapterResponses != null) {
      for (final r in info.adapterResponses!) {
        final isWin = winner != null &&
            r.adapterClassName == winner.adapterClassName &&
            r.adSourceInstanceId == winner.adSourceInstanceId;

        String sourceName = r.adSourceName;
        if (sourceName.isEmpty) {
          sourceName = _formatAdapterName(r.adapterClassName);
        }

        attempts.add(
          _AdapterAttempt(
            adSourceName: sourceName,
            adapterClassName: r.adapterClassName,
            latencyMillis: r.latencyMillis,
            errorMessage: r.adError?.message,
            errorCode: r.adError?.code,
            isWinner: isWin,
          ),
        );
      }
    }

    String winSource = winner?.adSourceName ?? '';
    if (winSource.isEmpty && winner != null) {
      winSource = _formatAdapterName(winner.adapterClassName);
    }

    return _AuctionResult(
      winningSource: winSource.isNotEmpty ? winSource : null,
      winningAdapter: winner?.adapterClassName,
      instanceName: winner?.adSourceInstanceName,
      instanceId: winner?.adSourceInstanceId,
      latencyMillis: winner?.latencyMillis,
      paidValue: paidValue,
      paidCurrency: paidCurrency,
      mediationGroupName: groupName,
      waterfall: attempts,
    );
  }

  // ─────────────────────────────────────────────────────────
  //  Ad Inspector (Metodo ufficiale Google per forzare sorgenti)
  // ─────────────────────────────────────────────────────────
  void _openAdInspector() {
    MobileAds.instance.openAdInspector((error) {
      if (!mounted) return;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Impossibile aprire Ad Inspector: ${error.message} (codice ${error.code})',
            ),
            backgroundColor: Colors.red,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ad Inspector chiuso. Le impostazioni di test sorgente sono attive!',
            ),
            duration: Duration(seconds: 3),
          ),
        );
      }
    });
  }

  // ─────────────────────────────────────────────────────────
  //  Load helpers
  // ─────────────────────────────────────────────────────────
  Future<void> _loadBanner() async {
    _bannerAd?.dispose();
    setState(() {
      _bannerAd = null;
      _bannerLoaded = false;
      _bannerLoading = true;
      _bannerError = null;
      _bannerAuction = const _AuctionResult();
    });

    final width = MediaQuery.of(context).size.width.truncate();
    final adSize =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width) ??
            AdSize.banner;

    double? paidValue;
    String? paidCurrency;

    final ad = BannerAd(
      adUnitId: _bannerUnit,
      size: adSize,
      request: const AdRequest(),
      listener: BannerAdListener(
        onPaidEvent: (a, valueMicros, precision, currencyCode) {
          paidValue = valueMicros / 1000000.0;
          paidCurrency = currencyCode;
          if (mounted) {
            setState(() {
              _bannerAuction = _extractAuction(
                a.responseInfo,
                paidValue: paidValue,
                paidCurrency: paidCurrency,
              );
            });
          }
        },
        onAdLoaded: (a) {
          if (!mounted) return;
          final banner = a as BannerAd;
          setState(() {
            _bannerAd = banner;
            _bannerLoaded = true;
            _bannerLoading = false;
            _bannerAuction = _extractAuction(
              banner.responseInfo,
              paidValue: paidValue,
              paidCurrency: paidCurrency,
            );
          });
        },
        onAdFailedToLoad: (a, err) {
          if (!mounted) return;
          a.dispose();
          setState(() {
            _bannerLoading = false;
            _bannerError = 'Codice ${err.code}: ${err.message}';
            _bannerAuction = _extractAuction(err.responseInfo);
          });
        },
      ),
    );
    ad.load();
  }

  void _loadInterstitial() {
    _interstitialAd?.dispose();
    setState(() {
      _interstitialAd = null;
      _interstitialLoaded = false;
      _interstitialLoading = true;
      _interstitialError = null;
      _interstitialAuction = const _AuctionResult();
    });

    double? paidValue;
    String? paidCurrency;

    InterstitialAd.load(
      adUnitId: _interstitialUnit,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (!mounted) return;
          ad.onPaidEvent = (a, valueMicros, precision, currencyCode) {
            paidValue = valueMicros / 1000000.0;
            paidCurrency = currencyCode;
            if (mounted) {
              setState(() {
                _interstitialAuction = _extractAuction(
                  ad.responseInfo,
                  paidValue: paidValue,
                  paidCurrency: paidCurrency,
                );
              });
            }
          };

          setState(() {
            _interstitialAd = ad;
            _interstitialLoaded = true;
            _interstitialLoading = false;
            _interstitialAuction = _extractAuction(
              ad.responseInfo,
              paidValue: paidValue,
              paidCurrency: paidCurrency,
            );
          });
        },
        onAdFailedToLoad: (err) {
          if (!mounted) return;
          setState(() {
            _interstitialLoading = false;
            _interstitialError = 'Codice ${err.code}: ${err.message}';
            _interstitialAuction = _extractAuction(err.responseInfo);
          });
        },
      ),
    );
  }

  void _loadRewarded() {
    _rewardedAd?.dispose();
    setState(() {
      _rewardedAd = null;
      _rewardedLoaded = false;
      _rewardedLoading = true;
      _rewardedError = null;
      _rewardedAuction = const _AuctionResult();
      _rewardEarned = null;
    });

    double? paidValue;
    String? paidCurrency;

    RewardedAd.load(
      adUnitId: _rewardedUnit,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          if (!mounted) return;
          ad.onPaidEvent = (a, valueMicros, precision, currencyCode) {
            paidValue = valueMicros / 1000000.0;
            paidCurrency = currencyCode;
            if (mounted) {
              setState(() {
                _rewardedAuction = _extractAuction(
                  ad.responseInfo,
                  paidValue: paidValue,
                  paidCurrency: paidCurrency,
                );
              });
            }
          };

          setState(() {
            _rewardedAd = ad;
            _rewardedLoaded = true;
            _rewardedLoading = false;
            _rewardedAuction = _extractAuction(
              ad.responseInfo,
              paidValue: paidValue,
              paidCurrency: paidCurrency,
            );
          });
        },
        onAdFailedToLoad: (err) {
          if (!mounted) return;
          setState(() {
            _rewardedLoading = false;
            _rewardedError = 'Codice ${err.code}: ${err.message}';
            _rewardedAuction = _extractAuction(err.responseInfo);
          });
        },
      ),
    );
  }

  void _loadNative() {
    _nativeAd?.dispose();
    setState(() {
      _nativeAd = null;
      _nativeLoaded = false;
      _nativeLoading = true;
      _nativeError = null;
      _nativeAuction = const _AuctionResult();
    });

    double? paidValue;
    String? paidCurrency;

    final ad = NativeAd(
      adUnitId: _nativeUnit,
      factoryId: NativeAdPool.factoryId,
      request: const AdRequest(),
      listener: NativeAdListener(
        onPaidEvent: (a, valueMicros, precision, currencyCode) {
          paidValue = valueMicros / 1000000.0;
          paidCurrency = currencyCode;
          if (mounted) {
            setState(() {
              _nativeAuction = _extractAuction(
                a.responseInfo,
                paidValue: paidValue,
                paidCurrency: paidCurrency,
              );
            });
          }
        },
        onAdLoaded: (a) {
          if (!mounted) return;
          final native = a as NativeAd;
          setState(() {
            _nativeAd = native;
            _nativeLoaded = true;
            _nativeLoading = false;
            _nativeAuction = _extractAuction(
              native.responseInfo,
              paidValue: paidValue,
              paidCurrency: paidCurrency,
            );
          });
        },
        onAdFailedToLoad: (a, err) {
          if (!mounted) return;
          a.dispose();
          setState(() {
            _nativeLoading = false;
            _nativeError = 'Codice ${err.code}: ${err.message}';
            _nativeAuction = _extractAuction(err.responseInfo);
          });
        },
      ),
    );
    ad.load();
  }

  void _resetAllAds() {
    _bannerAd?.dispose();
    _bannerAd = null;
    _bannerLoaded = false;
    _bannerError = null;
    _bannerAuction = const _AuctionResult();

    _interstitialAd?.dispose();
    _interstitialAd = null;
    _interstitialLoaded = false;
    _interstitialError = null;
    _interstitialAuction = const _AuctionResult();

    _rewardedAd?.dispose();
    _rewardedAd = null;
    _rewardedLoaded = false;
    _rewardedError = null;
    _rewardedAuction = const _AuctionResult();
    _rewardEarned = null;

    _nativeAd?.dispose();
    _nativeAd = null;
    _nativeLoaded = false;
    _nativeError = null;
    _nativeAuction = const _AuctionResult();
  }

  // ─────────────────────────────────────────────────────────
  //  Build
  // ─────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isAndroid = !kIsWeb && Platform.isAndroid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Test Annunci & Mediazione'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Text(
                  _useProdIds ? 'PROD' : 'TEST',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: _useProdIds ? Colors.red : Colors.green,
                  ),
                ),
                Switch(
                  value: _useProdIds,
                  onChanged: (v) => setState(() {
                    _useProdIds = v;
                    _resetAllAds();
                  }),
                  activeThumbColor: Colors.red,
                  inactiveThumbColor: Colors.green,
                ),
              ],
            ),
          ),
        ],
      ),
      body: !isAndroid
          ? const Center(child: Text('Gli annunci sono supportati solo su Android'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // ─── Banner Ad Inspector (Strumento Ufficiale di Forzatura) ───
                _AdInspectorCard(onOpenInspector: _openAdInspector),
                const SizedBox(height: 14),

                // ─── Mode chip ───────────────────────────────────
                _ModeChip(isProd: _useProdIds),
                const SizedBox(height: 14),

                // ─── Sezione Forzatura Ad Unit ID Personalizzate ───
                _CustomUnitOverrideCard(
                  enabled: _customIdsEnabled,
                  onToggle: (v) => setState(() {
                    _customIdsEnabled = v;
                    _resetAllAds();
                  }),
                  bannerCtrl: _bannerCustomCtrl,
                  interstitialCtrl: _interstitialCustomCtrl,
                  rewardedCtrl: _rewardedCustomCtrl,
                  nativeCtrl: _nativeCustomCtrl,
                ),
                const SizedBox(height: 20),

                // ─── Banner ──────────────────────────────────────
                _SectionCard(
                  title: 'Banner Ad',
                  adUnitId: _bannerUnit,
                  isLoading: _bannerLoading,
                  isLoaded: _bannerLoaded,
                  error: _bannerError,
                  auction: _bannerAuction,
                  onLoad: _loadBanner,
                  child: _bannerLoaded && _bannerAd != null
                      ? Container(
                          alignment: Alignment.center,
                          height: _bannerAd!.size.height.toDouble(),
                          child: AdWidget(ad: _bannerAd!),
                        )
                      : null,
                ),
                const SizedBox(height: 16),

                // ─── Interstitial ─────────────────────────────────
                _SectionCard(
                  title: 'Interstitial Ad',
                  adUnitId: _interstitialUnit,
                  isLoading: _interstitialLoading,
                  isLoaded: _interstitialLoaded,
                  error: _interstitialError,
                  auction: _interstitialAuction,
                  onLoad: _loadInterstitial,
                  showButton: _interstitialLoaded
                      ? ElevatedButton.icon(
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Mostra Interstitial'),
                          onPressed: () {
                            _interstitialAd?.fullScreenContentCallback =
                                FullScreenContentCallback(
                                  onAdDismissedFullScreenContent: (ad) {
                                    ad.dispose();
                                    if (mounted) {
                                      setState(() {
                                        _interstitialAd = null;
                                        _interstitialLoaded = false;
                                        _interstitialAuction =
                                            const _AuctionResult();
                                      });
                                    }
                                  },
                                );
                            _interstitialAd?.show();
                          },
                        )
                      : null,
                ),
                const SizedBox(height: 16),

                // ─── Rewarded (Annunci Premio) ────────────────────
                _SectionCard(
                  title: 'Rewarded Ad (Annuncio con Premio)',
                  adUnitId: _rewardedUnit,
                  isLoading: _rewardedLoading,
                  isLoaded: _rewardedLoaded,
                  error: _rewardedError,
                  auction: _rewardedAuction,
                  onLoad: _loadRewarded,
                  extraContent: _rewardEarned != null
                      ? Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.green.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.stars_rounded,
                                  color: Colors.green, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _rewardEarned!,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : null,
                  showButton: _rewardedLoaded
                      ? ElevatedButton.icon(
                          icon: const Icon(Icons.card_giftcard_rounded),
                          label: const Text('Mostra Annuncio con Premio'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade800,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            _rewardedAd?.fullScreenContentCallback =
                                FullScreenContentCallback(
                              onAdDismissedFullScreenContent: (ad) {
                                ad.dispose();
                                if (mounted) {
                                  setState(() {
                                    _rewardedAd = null;
                                    _rewardedLoaded = false;
                                    _rewardedAuction = const _AuctionResult();
                                  });
                                }
                              },
                              onAdFailedToShowFullScreenContent: (ad, err) {
                                ad.dispose();
                                if (mounted) {
                                  setState(() {
                                    _rewardedAd = null;
                                    _rewardedLoaded = false;
                                    _rewardedError =
                                        'Errore visualizzazione: ${err.message}';
                                  });
                                }
                              },
                            );
                            _rewardedAd?.show(
                              onUserEarnedReward: (ad, reward) {
                                if (mounted) {
                                  setState(() {
                                    _rewardEarned =
                                        '🎉 Premio ottenuto: ${reward.amount} ${reward.type}';
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '🎉 Premio ottenuto con successo: ${reward.amount} ${reward.type}!',
                                      ),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              },
                            );
                          },
                        )
                      : null,
                ),
                const SizedBox(height: 16),

                // ─── Native ───────────────────────────────────────
                _SectionCard(
                  title: 'Native Ad',
                  adUnitId: _nativeUnit,
                  isLoading: _nativeLoading,
                  isLoaded: _nativeLoaded,
                  error: _nativeError,
                  auction: _nativeAuction,
                  onLoad: _loadNative,
                  child: _nativeLoaded && _nativeAd != null
                      ? SizedBox(
                          height: 120,
                          child: AdWidget(ad: _nativeAd!),
                        )
                      : null,
                ),

                const SizedBox(height: 32),
              ],
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Scheda Ad Inspector (Forzatura Sorgente Ufficiale)
// ─────────────────────────────────────────────────────────
class _AdInspectorCard extends StatelessWidget {
  final VoidCallback onOpenInspector;

  const _AdInspectorCard({required this.onOpenInspector});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.blue.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.blue.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune_rounded, color: Colors.blue, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Forza Sorgente (Ad Inspector)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: Colors.blue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Ad Inspector di Google permette di attivare "Single Ad Source Testing" per forzare '
            'esclusivamente IronSource (LevelPlay) o qualsiasi altro network durante ogni richiesta.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Apri Google Ad Inspector'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              onPressed: onOpenInspector,
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Scheda Override Manuale Ad Unit ID
// ─────────────────────────────────────────────────────────
class _CustomUnitOverrideCard extends StatelessWidget {
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final TextEditingController bannerCtrl;
  final TextEditingController interstitialCtrl;
  final TextEditingController rewardedCtrl;
  final TextEditingController nativeCtrl;

  const _CustomUnitOverrideCard({
    required this.enabled,
    required this.onToggle,
    required this.bannerCtrl,
    required this.interstitialCtrl,
    required this.rewardedCtrl,
    required this.nativeCtrl,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.edit_note_rounded,
                size: 18,
                color: enabled ? theme.primaryColor : theme.disabledColor,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Personalizza Ad Unit ID (Forzatura Manuale)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              Switch(
                value: enabled,
                onChanged: onToggle,
              ),
            ],
          ),
          if (enabled) ...[
            const SizedBox(height: 8),
            const Text(
              'Inserisci ID specifici collegati al gruppo di mediazione IronSource:',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            _buildTextField(bannerCtrl, 'Ad Unit ID Banner'),
            const SizedBox(height: 8),
            _buildTextField(interstitialCtrl, 'Ad Unit ID Interstitial'),
            const SizedBox(height: 8),
            _buildTextField(rewardedCtrl, 'Ad Unit ID Rewarded (Premio)'),
            const SizedBox(height: 8),
            _buildTextField(nativeCtrl, 'Ad Unit ID Native'),
          ],
        ],
      ),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, String label) {
    return TextField(
      controller: ctrl,
      style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 12),
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final bool isProd;
  const _ModeChip({required this.isProd});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isProd
            ? Colors.red.withValues(alpha: 0.1)
            : Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isProd
              ? Colors.red.withValues(alpha: 0.4)
              : Colors.green.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        children: [
          Icon(
            isProd ? Icons.warning_amber_rounded : Icons.science_rounded,
            color: isProd ? Colors.red : Colors.green,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              isProd
                  ? 'Modalità PRODUZIONE — Mediazione IronSource attiva. '
                      'Device registrato come test device: le impression non vengono conteggiate.'
                  : 'Modalità TEST — ID Google ufficiali. IronSource NON viene chiamato. '
                      'Attiva PROD per testare la mediazione IronSource.',
              style: TextStyle(
                fontSize: 12,
                color: isProd ? Colors.red : Colors.green,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────
//  Scheda Sezione Annuncio con Vincitore Asta e Waterfall
// ─────────────────────────────────────────────────────────
class _SectionCard extends StatefulWidget {
  final String title;
  final String adUnitId;
  final bool isLoading;
  final bool isLoaded;
  final String? error;
  final _AuctionResult auction;
  final VoidCallback onLoad;
  final Widget? child;
  final Widget? showButton;
  final Widget? extraContent;

  const _SectionCard({
    required this.title,
    required this.adUnitId,
    required this.isLoading,
    required this.isLoaded,
    required this.error,
    required this.auction,
    required this.onLoad,
    this.child,
    this.showButton,
    this.extraContent,
  });

  @override
  State<_SectionCard> createState() => _SectionCardState();
}

class _SectionCardState extends State<_SectionCard> {
  bool _showWaterfall = false;

  Color _getSourceColor(String? sourceName, String? adapterClass) {
    final s = '${sourceName ?? ''} ${adapterClass ?? ''}'.toLowerCase();
    if (s.contains('ironsource')) return Colors.orange;
    if (s.contains('admob')) return Colors.blue;
    if (s.contains('unity')) return Colors.purple;
    if (s.contains('meta') || s.contains('facebook')) return Colors.indigo;
    return Colors.teal;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Color statusColor;
    IconData statusIcon;
    String statusText;

    if (widget.isLoading) {
      statusColor = Colors.orange;
      statusIcon = Icons.hourglass_top_rounded;
      statusText = 'Caricamento…';
    } else if (widget.isLoaded) {
      statusColor = Colors.green;
      statusIcon = Icons.check_circle_rounded;
      statusText = 'Caricato ✓';
    } else if (widget.error != null) {
      statusColor = Colors.red;
      statusIcon = Icons.error_rounded;
      statusText = 'Errore';
    } else {
      statusColor = theme.disabledColor;
      statusIcon = Icons.radio_button_unchecked;
      statusText = 'Non caricato';
    }

    final auction = widget.auction;
    final winnerName = auction.winningSource ?? 'Sorgente non identificata';
    final winnerColor =
        _getSourceColor(auction.winningSource, auction.winningAdapter);

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Icon(statusIcon, color: statusColor, size: 18),
                const SizedBox(width: 8),
                Text(
                  widget.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                Text(
                  statusText,
                  style: TextStyle(fontSize: 12, color: statusColor),
                ),
              ],
            ),
          ),

          // Ad unit ID
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              widget.adUnitId,
              style: TextStyle(
                fontSize: 10,
                color: theme.textTheme.bodySmall?.color,
                fontFamily: 'monospace',
              ),
            ),
          ),

          // ─── Box Vincitore Asta ─────────────────────────────
          if (widget.isLoaded && (auction.winningSource != null || auction.winningAdapter != null))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: winnerColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: winnerColor.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.emoji_events_rounded,
                            color: Colors.amber, size: 20),
                        const SizedBox(width: 6),
                        const Text(
                          "VINCITORE DELL'ASTA:",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: winnerColor,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            winnerName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (auction.winningAdapter != null)
                      Text(
                        'Adapter: ${auction.winningAdapter}',
                        style: const TextStyle(
                            fontSize: 10, fontFamily: 'monospace'),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (auction.latencyMillis != null)
                          Text(
                            'Latenza: ${auction.latencyMillis} ms',
                            style: const TextStyle(fontSize: 11),
                          ),
                        if (auction.paidValue != null)
                          Text(
                            'Valore: ${auction.paidValue!.toStringAsFixed(4)} ${auction.paidCurrency ?? ""}',
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                      ],
                    ),
                    if (auction.mediationGroupName != null)
                      Text(
                        'Gruppo Mediazione: ${auction.mediationGroupName}',
                        style: TextStyle(
                          fontSize: 10,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // ─── Box Extra Content (Es. Premio ottenuto) ───────
          if (widget.extraContent != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: widget.extraContent!,
            ),

          // ─── Box Dettaglio Errore ──────────────────────────
          if (widget.error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.error!,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.red,
                        fontFamily: 'monospace',
                      ),
                    ),
                    if (auction.mediationGroupName != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Gruppo Mediazione AdMob: ${auction.mediationGroupName}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

          // ─── Tendina Waterfall / Reti partecipanti ─────────
          if (auction.waterfall.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: InkWell(
                onTap: () => setState(() => _showWaterfall = !_showWaterfall),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.dividerColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _showWaterfall
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Dettaglio Waterfall Asta (${auction.waterfall.length} sorgenti)',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          if (_showWaterfall && auction.waterfall.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Column(
                children: auction.waterfall.map((att) {
                  final color = _getSourceColor(att.adSourceName, att.adapterClassName);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: att.isWinner
                          ? color.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: att.isWinner
                            ? color
                            : theme.dividerColor.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          att.isWinner
                              ? Icons.check_circle_rounded
                              : Icons.cancel_outlined,
                          size: 14,
                          color: att.isWinner ? Colors.green : Colors.grey,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                att.adSourceName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: att.isWinner
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                              if (att.errorMessage != null)
                                Text(
                                  '${att.errorMessage} (codice ${att.errorCode})',
                                  style: const TextStyle(
                                      fontSize: 9, color: Colors.redAccent),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          '${att.latencyMillis} ms',
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),

          // ─── Ad Preview ────────────────────────────────────
          if (widget.child != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: widget.child,
              ),
            ),

          // ─── Pulsanti ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Row(
              children: [
                OutlinedButton.icon(
                  icon: widget.isLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.refresh, size: 16),
                  label: Text(widget.isLoaded ? 'Ricarica' : 'Carica'),
                  onPressed: widget.isLoading ? null : widget.onLoad,
                ),
                if (widget.showButton != null) ...[
                  const SizedBox(width: 10),
                  widget.showButton!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
