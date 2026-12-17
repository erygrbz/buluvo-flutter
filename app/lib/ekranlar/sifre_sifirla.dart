import "package:flutter/material.dart";

import "../api.dart";
import "../tema.dart";

/// Sifremi unuttum: e-postaya kod gelir, kod ve yeni sifre ile tamamlanir.
class SifreSifirlaEkrani extends StatefulWidget {
  final String? eposta;
  const SifreSifirlaEkrani({super.key, this.eposta});

  @override
  State<SifreSifirlaEkrani> createState() => _SifreSifirlaDurum();
}

class _SifreSifirlaDurum extends State<SifreSifirlaEkrani> {
  late final TextEditingController _eposta =
      TextEditingController(text: widget.eposta ?? "");
  final _kod = TextEditingController();
  final _sifre = TextEditingController();

  bool _kodAsamasi = false;
  bool _calisiyor = false;
  String? _hata;

  @override
  void dispose() {
    _eposta.dispose();
    _kod.dispose();
    _sifre.dispose();
    super.dispose();
  }

  Future<void> _sar(Future<void> Function() is_) async {
    setState(() {
      _calisiyor = true;
      _hata = null;
    });
    try {
      await is_();
    } on ApiHata catch (e) {
      if (mounted) setState(() => _hata = e.mesaj);
    } catch (_) {
      if (mounted) setState(() => _hata = "Baglanti kurulamadi.");
    } finally {
      if (mounted) setState(() => _calisiyor = false);
    }
  }

  Future<void> _kodGonder() => _sar(() async {
        await Api.sifreKodIste(_eposta.text.trim());
        if (mounted) setState(() => _kodAsamasi = true);
      });

  Future<void> _yenile() => _sar(() async {
        await Api.sifreYenile(_eposta.text.trim(), _kod.text.trim(), _sifre.text);
        if (!mounted) return;
        Navigator.of(context).pop();
        blvBildir(context, "Sifren guncellendi, yeni sifrenle girebilirsin.");
      });

  @override
  Widget build(BuildContext baglam) {
    return Scaffold(
      backgroundColor: blvZemin,
      appBar: AppBar(title: const Text("Sifremi unuttum")),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Text(
            _kodAsamasi
                ? "${_eposta.text.trim()} adresine 6 haneli bir kod gonderdik. Kodu ve yeni sifreni yaz."
                : "Hesabinin e-posta adresini yaz, sifreni yenilemen icin kod gonderelim.",
            style: const TextStyle(color: blvGri, height: 1.4),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _eposta,
            enabled: !_kodAsamasi,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: "E-posta",
              prefixIcon: Icon(Icons.alternate_email, color: blvSolukGri),
            ),
          ),
          if (_kodAsamasi) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _kod,
              keyboardType: TextInputType.number,
              maxLength: 6,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 24, letterSpacing: 12, fontWeight: FontWeight.w800),
              decoration: const InputDecoration(counterText: "", hintText: "------"),
            ),
            const SizedBox(height: 4),
            TextField(
              controller: _sifre,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Yeni sifre (en az 6 karakter)",
                prefixIcon: Icon(Icons.lock_outline, color: blvSolukGri),
              ),
            ),
          ],
          if (_hata != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFDECEC),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _hata!,
                style: const TextStyle(
                    color: Color(0xFFC02626), fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 22),
          BlvGecisButon(
            metin: _kodAsamasi ? "Sifremi degistir" : "Kod gonder",
            mesgul: _calisiyor,
            basinca: _calisiyor ? null : (_kodAsamasi ? _yenile : _kodGonder),
          ),
          if (_kodAsamasi)
            TextButton(
              onPressed: _calisiyor ? null : () => setState(() => _kodAsamasi = false),
              child: const Text("E-postayi degistir"),
            ),
        ],
      ),
    );
  }
}
