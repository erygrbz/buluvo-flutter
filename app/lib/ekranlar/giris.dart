import "package:flutter/material.dart";
import "../api.dart";
import "../tema.dart";

class GirisEkrani extends StatefulWidget {
  final VoidCallback girisYapildi;
  const GirisEkrani({super.key, required this.girisYapildi});

  @override
  State<GirisEkrani> createState() => _GirisEkraniDurum();
}

class _GirisEkraniDurum extends State<GirisEkrani> {
  final _eposta = TextEditingController();
  final _sifre = TextEditingController();
  bool _calisiyor = false;
  bool _gizli = true;

  @override
  void dispose() {
    _eposta.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _girisYap() async {
    final e = _eposta.text.trim();
    final s = _sifre.text;
    if (e.isEmpty || !e.contains("@")) {
      blvBildir(context, "Gecerli bir e-posta yazin.", hata: true);
      return;
    }
    if (s.length < 6) {
      blvBildir(context, "Sifre en az 6 karakter olmali.", hata: true);
      return;
    }
    setState(() => _calisiyor = true);
    try {
      await Api.giris(e, s);
      widget.girisYapildi();
    } on ApiHata catch (h) {
      blvBildir(context, h.mesaj, hata: true);
    } catch (_) {
      blvBildir(context, "Baglanti kurulamadi. Internetini kontrol et.", hata: true);
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 96,
                  width: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: blvGecis,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(Icons.favorite, color: Colors.white, size: 52),
                ),
                const SizedBox(height: 20),
                const Text(
                  "BULUVO",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 3, color: blvLacivert),
                ),
                const SizedBox(height: 6),
                const Text(
                  "Gercek insanlarla tanis",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.black54),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: _eposta,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: "E-posta"),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _sifre,
                  obscureText: _gizli,
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _calisiyor ? null : _girisYap(),
                  decoration: InputDecoration(
                    labelText: "Sifre",
                    suffixIcon: IconButton(
                      icon: Icon(_gizli ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _gizli = !_gizli),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _calisiyor ? null : _girisYap,
                  child: _calisiyor
                      ? const SizedBox(
                          height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Text("Giris yap"),
                ),
                const SizedBox(height: 16),
                const Text(
                  "Girisle birlikte Kullanim Kosullari ve Gizlilik Politikasi'ni kabul etmis olursun.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: Colors.black45),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
