"""Offline Turkish walkthrough. No provider, network or credential access."""
import argparse
import sys

LESSONS = {
    "orkestra": """1 / ORKESTRA    Bir zamanlayıcı tasarla

Önce fikri seç, sonra kod taslağını iste. Aşağıdaki komutlar yalnızca örnek.
Bu ders hiçbirini çalıştırmaz.

  orchestra konsept --check
  orchestra kod --check

İlk kontrol AGY oturumuna, ikincisi ZCode kuyruk ayarlarına bakar.
Mac'te kod kontrolü uzak kuyruğa bağlanır. Kontrol bir model yanıtı garantilemez.

  orchestra konsept "Zamanlayıcı için iki sade arayüz öner"
  orchestra kod "Seçtiğim halka tasarımı için kalan süreyi hesaplayan bir Python fonksiyonu ve iki test yaz"

Konsept AGY'ye, kod ZCode kuyruğuna gider. Seçtiğin fikri ikinci isteğe
kendin ekle. Örnek sonuç olarak 90 saniyeden 30 saniye geçince 60,
100 saniye geçince 0 kalmasını bekle. Taslağı çalıştırmadan önce incele.

Araç değiştirmek için
  orchestra kod --via agy "Kalan süre için test yaz"
  orchestra konsept --via zcode "İki renk paleti öner"

Gerçek görevler kota kullanabilir. Kuyrukta metin ve yanıt saklanır.
Sır veya kişisel veri ekleme. Zaman aşımında tekrar göndermeden kuyruğu kontrol et.
AGY girişi için ai login agy kullan. Gemini ayrı çalışır.""",
    "infra": """2 / INFRA    Bir durum kaydını oku

Örnek kayıt
  Son kayıt  2026-01-01T12:00:00+03:00
  antigravity   güncel
  claude        eski
  codex         eksik
  xai           durum yok

Hangi sağlayıcı hakkında hiç kayıt yok? xai. Önce saate bak.
Güncel, kaydın alındığı andaki durumu anlatır. Canlı kota veya giriş kanıtı değildir.
Eksik, kontrol edilen hesabın bulunamadığını belirtir. Çift, birden çok kayıt demektir.

Infra deposunun kökünde örnek veriyi kendin oku
  python3 platform/colors/agent/colors_agent/account_status.py --queue examples/account-status

Windows'ta python3 yerine python kullanabilirsin. Okuyucu dosyayı okur,
hesaplara bağlanmaz. Dosya yoksa durum yok yazar. Bozuk kayıtta hata verir."""
}


def main():
    if sys.platform == "win32" and not sys.stdout.isatty():
        # Match the code page PowerShell uses to decode native pipelines.
        import ctypes
        cp = ctypes.windll.kernel32.GetConsoleOutputCP()
        sys.stdout.reconfigure(encoding=f"cp{cp}" if cp else "utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("lesson", nargs="?", choices=LESSONS)
    args = parser.parse_args()
    print("ÇEVRİMDIŞI DERS  |  Gerçek görev gönderilmez.\n")
    print(LESSONS[args.lesson] if args.lesson else "\n\n".join(LESSONS.values()))


if __name__ == "__main__":
    main()
