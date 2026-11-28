import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

const String remoteContentUrl = '';

const String bannerAdUnitId = 'ca-app-pub-3940256099942544/6300978111';
const String interstitialAdUnitId = 'ca-app-pub-3940256099942544/1033173712';
const String rewardedAdUnitId = 'ca-app-pub-3940256099942544/5224354917';

const int interstitialEveryNPdfs = 3;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await MobileAds.instance.updateRequestConfiguration(
    RequestConfiguration(
      tagForChildDirectedTreatment: TagForChildDirectedTreatment.yes,
      tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.yes,
      maxAdContentRating: MaxAdContentRating.g,
    ),
  );
  await MobileAds.instance.initialize();
  runApp(const StudyApp());
}

class StudyApp extends StatelessWidget {
  const StudyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      home: const MediumScreen(),
    );
  }
}

class PdfItem {
  final String medium;
  final int std;
  final String subject;
  final String title;
  final String url;

  PdfItem.fromJson(Map<String, dynamic> j)
      : medium = j['medium'].toString(),
        std = int.parse(j['std'].toString()),
        subject = j['subject'].toString(),
        title = j['title'].toString(),
        url = j['url'].toString();
}

Future<List<PdfItem>> loadContent() async {
  String raw;
  if (remoteContentUrl.isNotEmpty) {
    try {
      final r = await http.get(Uri.parse(remoteContentUrl));
      if (r.statusCode == 200) {
        raw = utf8.decode(r.bodyBytes);
        return _parse(raw);
      }
    } catch (_) {}
  }
  raw = await rootBundle.loadString('assets/content.json');
  return _parse(raw);
}

List<PdfItem> _parse(String raw) {
  final list = jsonDecode(raw) as List;
  return list
      .map((e) => PdfItem.fromJson(e as Map<String, dynamic>))
      .toList();
}

class Ads {
  static RewardedAd? _rewarded;
  static InterstitialAd? _interstitial;
  static int _pdfCount = 0;

  static void preload() {
    _loadRewarded();
    _loadInterstitial();
  }

  static void _loadRewarded() {
    RewardedAd.load(
      adUnitId: rewardedAdUnitId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) => _rewarded = ad,
        onAdFailedToLoad: (_) => _rewarded = null,
      ),
    );
  }

  static void _loadInterstitial() {
    InterstitialAd.load(
      adUnitId: interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) => _interstitial = ad,
        onAdFailedToLoad: (_) => _interstitial = null,
      ),
    );
  }

  static void showRewardedThen(VoidCallback onDone) {
    final ad = _rewarded;
    if (ad == null) {
      onDone();
      _loadRewarded();
      return;
    }
    _rewarded = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadRewarded();
        onDone();
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        _loadRewarded();
        onDone();
      },
    );
    ad.show(onUserEarnedReward: (_, __) {});
  }

  static void maybeShowInterstitial() {
    _pdfCount++;
    if (_pdfCount % interstitialEveryNPdfs != 0) return;
    final ad = _interstitial;
    if (ad == null) {
      _loadInterstitial();
      return;
    }
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (a) {
        a.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (a, e) {
        a.dispose();
        _loadInterstitial();
      },
    );
    ad.show();
  }
}

class BannerBar extends StatefulWidget {
  const BannerBar({super.key});

  @override
  State<BannerBar> createState() => _BannerBarState();
}

class _BannerBarState extends State<BannerBar> {
  BannerAd? _ad;

  @override
  void initState() {
    super.initState();
    _ad = BannerAd(
      adUnitId: bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) => setState(() {}),
        onAdFailedToLoad: (ad, _) {
          ad.dispose();
          _ad = null;
          if (mounted) setState(() {});
        },
      ),
    )..load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }
}

class AppScaffold extends StatelessWidget {
  final String title;
  final Widget body;
  const AppScaffold({super.key, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: body,
      bottomNavigationBar: const SafeArea(
        child: Align(
          heightFactor: 1,
          alignment: Alignment.bottomCenter,
          child: BannerBar(),
        ),
      ),
    );
  }
}

class MediumScreen extends StatefulWidget {
  const MediumScreen({super.key});

  @override
  State<MediumScreen> createState() => _MediumScreenState();
}

class _MediumScreenState extends State<MediumScreen> {
  late Future<List<PdfItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = loadContent();
    Ads.preload();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Study App',
      body: FutureBuilder<List<PdfItem>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.hasData) {
            return const Center(child: Text('Content load nahi hua'));
          }
          final items = snap.data!;
          final mediums = items.map((e) => e.medium).toSet().toList()..sort();
          return _ChoiceList(
            heading: 'Medium chuno',
            options: mediums,
            onTap: (m) => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => StdScreen(
                  all: items.where((e) => e.medium == m).toList(),
                  medium: m,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class StdScreen extends StatelessWidget {
  final List<PdfItem> all;
  final String medium;
  const StdScreen({super.key, required this.all, required this.medium});

  @override
  Widget build(BuildContext context) {
    final stds = all.map((e) => e.std).toSet().toList()..sort();
    return AppScaffold(
      title: medium,
      body: _ChoiceList(
        heading: 'Standard chuno',
        options: stds.map((s) => 'Std $s').toList(),
        onTap: (label) {
          final std = int.parse(label.replaceAll('Std ', ''));
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => SubjectScreen(
                all: all.where((e) => e.std == std).toList(),
                std: std,
              ),
            ),
          );
        },
      ),
    );
  }
}

class SubjectScreen extends StatelessWidget {
  final List<PdfItem> all;
  final int std;
  const SubjectScreen({super.key, required this.all, required this.std});

  @override
  Widget build(BuildContext context) {
    final subjects = all.map((e) => e.subject).toSet().toList()..sort();
    return AppScaffold(
      title: 'Std $std',
      body: _ChoiceList(
        heading: 'Subject chuno',
        options: subjects,
        onTap: (s) => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PdfListScreen(
              items: all.where((e) => e.subject == s).toList(),
              subject: s,
            ),
          ),
        ),
      ),
    );
  }
}

class PdfListScreen extends StatelessWidget {
  final List<PdfItem> items;
  final String subject;
  const PdfListScreen({super.key, required this.items, required this.subject});

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: subject,
      body: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final item = items[i];
          return Card(
            child: ListTile(
              leading: const Icon(Icons.picture_as_pdf, color: Colors.red),
              title: Text(item.title),
              subtitle: const Text('Kholne ke liye ek chhota ad dekho'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Ads.showRewardedThen(() {
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PdfScreen(item: item)),
                );
              }),
            ),
          );
        },
      ),
    );
  }
}

class PdfScreen extends StatefulWidget {
  final PdfItem item;
  const PdfScreen({super.key, required this.item});

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  @override
  void dispose() {
    Ads.maybeShowInterstitial();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: widget.item.title,
      body: SfPdfViewer.network(widget.item.url),
    );
  }
}

class _ChoiceList extends StatelessWidget {
  final String heading;
  final List<String> options;
  final void Function(String) onTap;
  const _ChoiceList({
    required this.heading,
    required this.options,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(heading, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final o in options)
          Card(
            child: ListTile(
              title: Text(o, style: const TextStyle(fontSize: 18)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => onTap(o),
            ),
          ),
      ],
    );
  }
}
