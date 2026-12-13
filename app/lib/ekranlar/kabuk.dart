import "package:flutter/material.dart";
import "../tema.dart";
import "deste.dart";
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

  @override
  Widget build(BuildContext baglam) {
    final sayfalar = [
      const DesteEkrani(),
      SohbetlerEkrani(key: _sohbetAnahtar),
      ProfilEkrani(cikisYapildi: widget.cikisYapildi),
    ];
    return Scaffold(
      body: IndexedStack(index: _sekme, children: sayfalar),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _sekme,
        onDestinationSelected: (i) {
          setState(() => _sekme = i);
          if (i == 1) _sohbetAnahtar.currentState?.yenile();
        },
        indicatorColor: blvMor.withValues(alpha: 0.14),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: "Kesfet"),
          NavigationDestination(
              icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: "Mesajlar"),
          NavigationDestination(
              icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: "Profil"),
        ],
      ),
    );
  }
}
