import "dart:async";
import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";
import "deste.dart";
import "kesfet.dart";
import "sohbetler.dart";
import "profil.dart";

/// Alt menulu ana kabuk. Sekmeler arasi gecis anlik —
/// eski WebView kabugunda her gecis tam sayfa yuklemesiydi.
class Kabuk extends StatefulWidget {
  final VoidCallback cikisYapildi;
  const Kabuk({super.key, required this.cikisYapildi});

  @override
  State<Kabuk> createState() => _KabukDurum();
}

class _KabukDurum extends State<Kabuk> {
  int _sekme = 0;
  final _sohbetAnahtar = GlobalKey<SohbetlerEkraniDurum>();
  final _kesfetAnahtar = GlobalKey<KesfetEkraniDurum>();
  Timer? _rozetSaat;
  int _mesajRozet = 0;
  int _begeniRozet = 0;

  @override
  void initState() {
    super.initState();
    _rozetleriGetir();
    _rozetSaat = Timer.periodic(const Duration(seconds: 25), (_) => _rozetleriGetir());
  }

  @override
  void dispose() {
    _rozetSaat?.cancel();
    super.dispose();
  }

  Future<void> _rozetleriGetir() async {
    try {
      final d = await Api.okunmamis();
      if (!mounted) return;
      setState(() {
        _mesajRozet = (d["mesaj"] as num?)?.toInt() ?? 0;
        _begeniRozet = (d["begeni"] as num?)?.toInt() ?? 0;
      });
    } catch (_) {
      // rozet onemsiz; sessizce gec
    }
  }

  @override
  Widget build(BuildContext baglam) {
    final sayfalar = [
      const DesteEkrani(),
      KesfetEkrani(key: _kesfetAnahtar),
      SohbetlerEkrani(key: _sohbetAnahtar),
      ProfilEkrani(cikisYapildi: widget.cikisYapildi),
    ];
    return Scaffold(
      body: IndexedStack(index: _sekme, children: sayfalar),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sekme,
        onDestinationSelected: (i) {
          setState(() => _sekme = i);
          if (i == 1) _kesfetAnahtar.currentState?.yenile();
          if (i == 2) {
            _sohbetAnahtar.currentState?.yenile();
            _rozetleriGetir();
          }
        },
        indicatorColor: blvMor.withValues(alpha: 0.14),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _begeniRozet > 0,
              label: Text("$_begeniRozet"),
              child: const Icon(Icons.style_outlined),
            ),
            selectedIcon: const Icon(Icons.style),
            label: "Kaydir",
          ),
          const NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              selectedIcon: Icon(Icons.grid_view),
              label: "Kesfet"),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: _mesajRozet > 0,
              label: Text("$_mesajRozet"),
              child: const Icon(Icons.forum_outlined),
            ),
            selectedIcon: const Icon(Icons.forum),
            label: "Mesajlar",
          ),
          const NavigationDestination(
              icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: "Profil"),
        ],
      ),
    );
  }
}
