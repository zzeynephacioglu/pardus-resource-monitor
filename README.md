# Pardus Kaynak İzleyici (`pardus-resource-monitor`)

**BLM0365 Linux Araçları ve Kabuk Programlama (2026-2027 Güz Dönemi)** dersi kapsamında geliştirilmiş, **Pardus** işletim sistemi üzerinde çalışan modüler **Süreç ve Kaynak İzleyici** aracıdır.

Araç; CPU, RAM ve disk kullanımını ölçer, belirlenen uyarı/kritik eşiklere göre durum bildirir, en çok kaynak tüketen süreçleri listeler, süreçleri yönetir (sonlandırma, durdurma, devam ettirme, öncelik değiştirme), tarihli log ve CSV raporları üretir ve `cron` ile zamanlanabilir. Tüm işlevler **CLI (arayüzsüz komut satırı)**, **TUI (`whiptail`)** ve **GUI (`zenity`)** üzerinden aynı çekirdek Bash fonksiyonlarını çağırarak çalışır.

---

## Tanıtım Videosu

> Kurulumu ve üç çalışma kipinin (CLI, TUI, GUI) kullanımını gösteren sesli anlatımlı proje tanıtım videosu:
>
> **YouTube Video Bağlantısı:** https://youtu.be/ElJXO1IMRCc

---

## Özellikler

- **Kaynak İzleme:** `/proc/stat` sayaç farkı ile gerçek zamanlı CPU %, `/proc/meminfo` ile RAM % ve `df -P` ile disk doluluk oranı ölçümü.
- **Eşik ve Uyarı Sistemi:** `config.conf` üzerinden okunan uyarı ve kritik eşiklere göre `NORMAL`, `UYARI` ve `KRİTİK` durum sınıflandırması.
- **Süreç Listeleme ve Kontrol:** En çok CPU ve RAM kullanan ilk `N` süreci listeleme; seçilen süreci onaylı sonlandırma (`TERM`), duraklatma (`STOP`), devam ettirme (`CONT`) ve öncelik değiştirme (`renice`).
- **Günlük (Log) Tutma:** Tüm işlemlerin, uyarıların ve hataların tarih damgasıyla `logs/monitor.log` dosyasına `>>` ve `2>>` ile kaydedilmesi.
- **CSV Raporlama ve Periyodik İzleme:** Belirli aralıklarla alınan ölçümlerin `reports/` altında tarihli CSV dosyalarına yazılması ve `RAPOR_MAX_ADET` sınırını aşan eski raporların otomatik temizlenmesi.
- **Cron Zamanlama:** Rapor üreten CLI işlevinin tek komutla `crontab` içine eklenip kaldırılabilmesi ve durumunun görüntülenmesi.
- **Üç Çalışma Kipi:** Aynı `lib/*.sh` fonksiyonlarını kullanan CLI, TUI (`whiptail`) ve GUI (`zenity`) arayüzleri.

---

## Proje Yapısı

```text
pardus-resource-monitor/
├── monitor.sh                # Ana giriş noktası ve kip yönlendirici
├── config.conf               # Eşik değerleri, aralık, dizin ve cron ayarları
├── interfaces/
│   ├── cli.sh                # Arayüzsüz komut satırı kipi (--cli)
│   ├── tui.sh                # whiptail terminal arayüzü (--tui)
│   └── gui.sh                # zenity grafik arayüzü (--gui)
├── lib/
│   ├── cpu.sh                # CPU kullanım hesaplama (/proc/stat)
│   ├── memory.sh             # RAM kullanım hesaplama (/proc/meminfo)
│   ├── disk.sh               # Disk kullanım hesaplama (df)
│   ├── process.sh            # En çok CPU/RAM kullanan süreç listesi (ps)
│   ├── process_control.sh    # PID doğrulama, kill/stop/continue/renice ve onay
│   ├── alerts.sh             # Eşik karşılaştırma ve durum gösterimi
│   ├── log.sh                # >> ve 2>> ile tarihli log yönetimi
│   ├── report.sh             # CSV rapor oluşturma, temizleme ve izleme döngüsü
│   └── cron.sh               # Crontab ekleme, kaldırma ve durum kontrolü
├── tests/                    # Örnek /proc test verileri
├── logs/                     # Çalışma zamanı log dosyaları
├── reports/                  # Üretilen CSV rapor dosyaları
└── screenshots/              # Kullanım kılavuzu ekran görüntüleri
```

> **Not:** Güvenlik ve gizlilik nedeniyle çalışma zamanında üretilen log (`logs/*.log`) ve CSV rapor (`reports/*.csv`) dosyaları `.gitignore` ile hariç tutularak GitHub deposuna yüklenmemiştir. Depoda yalnızca `logs/` ve `reports/` klasör yapıları (`.gitkeep` ile) korunur; ilgili dosyalar araç çalıştırıldığında otomatik olarak oluşturulur.

---

## Bağımlılıklar ve Kurulum (Pardus)

### Gerekli Paketler

- `bash` (Kabuk programlama)
- `procps` (`ps` ve süreç bilgileri)
- `util-linux` (`renice`)
- `coreutils` (`df`, `date`, `sleep`, `tail`, `sort`, `tr`)
- `grep` (Metin filtreleme)
- `gawk` (Metin işleme)
- `whiptail` (TUI kipi için)
- `zenity` (GUI kipi için)
- `cron` (Otomatik zamanlama için)
- `git` (Proje deposunun indirilmesi için)
- `shellcheck` (İsteğe bağlı, statik kod denetimi için)

### Kurulum Adımları

```bash
# 1. Depoyu klonlayın
git clone https://github.com/zzeynephacioglu/pardus-resource-monitor.git
cd pardus-resource-monitor

# 2. Bağımlılıkları yükleyin (Pardus / Debian)
sudo apt update
sudo apt install -y bash procps util-linux coreutils grep gawk whiptail zenity cron git

# 3. Cron servisinin aktif olduğundan emin olun
sudo systemctl enable --now cron

# 4. Ana betiğe çalıştırma izni verin
chmod +x monitor.sh
```

---

## Yapılandırma (`config.conf`)

Araç tüm eşik ve çalışma ayarlarını [config.conf](config.conf) dosyasından okur ve `validate_config` ile doğrular:

```bash
CPU_UYARI=75
CPU_KRITIK=90
RAM_UYARI=75
RAM_KRITIK=90
DISK_UYARI=75
DISK_KRITIK=90

IZLEME_ARALIK=5          # Periyodik ölçüm aralığı (saniye)
EN_COK_SUREC_SAYISI=10   # Listelenecek en yoğun N süreç
DISK_HEDEF="/"           # İzlenecek disk bölümü

LOG_DIZIN="$PROJECT_DIR/logs"
RAPOR_DIZIN="$PROJECT_DIR/reports"
LOG_DOSYASI="monitor.log"
RAPOR_MAX_ADET=25        # En fazla saklanacak CSV rapor sayısı

CRON_ZAMANLAMA="*/5 * * * *"
```

---

## Kullanım Kılavuzu

### 1. Grafik Arayüz (GUI - Zenity)

```bash
./monitor.sh --gui
```

Masaüstü ortamında açılan pencereden kaynak durumu, CPU/RAM süreçleri, süreç yönetimi (sonlandırma, duraklatma, devam ettirme, öncelik değiştirme), tek seferlik CSV rapor, log görüntüleme ve cron yönetimi yapılabilir.

> ![GUI Arayüzü](screenshots/gui.jpeg)

### 2. Terminal Arayüzü (TUI - Whiptail)

```bash
./monitor.sh --tui
```

SSH veya terminal ortamında `whiptail` menüleriyle tüm işlemlere ulaşılabilir. Kısa bilgilendirmeler kompakt pencerede, uzun süreç ve log listeleri kaydırılabilir (`--scrolltext`) pencerede açılır.

> ![TUI Arayüzü](screenshots/tui.jpeg)

### 3. Komut Satırı Kipi (CLI)

Hiçbir grafik veya terminal penceresi açmadan doğrudan parametrelerle çalışır; bu sayede hem terminalden hızlıca hem de `cron` ile zamanlanarak otomatik çalıştırılabilir. Tüm işlevler `./monitor.sh --cli <komut>` biçimiyle çağrılabildiği gibi sık kullanılan işlemler için doğrudan kısayol parametreleri (`--report`, `--kill`, `--cron-add` vb.) de kullanılabilir:

```bash
# Kaynak izleme ve süreç listeleme
./monitor.sh --cli status
./monitor.sh --cli cpu
./monitor.sh --cli ram
./monitor.sh --cli disk

# Süreç yönetimi (kısa parametreler veya --cli üzerinden)
./monitor.sh --cli processes cpu
./monitor.sh --cli processes ram
./monitor.sh --stop <PID>
./monitor.sh --continue <PID>
./monitor.sh --kill <PID>           # Onay ister
./monitor.sh --renice <PID> 10

# Raporlama, periyodik izleme ve loglar
./monitor.sh --report               # Tek seferlik CSV rapor oluşturur
./monitor.sh --monitor 3            # 3 kez periyodik ölçüm alır (0 = sonsuz)
./monitor.sh --log 20               # Son 20 log kaydını gösterir

# Cron yönetimi
./monitor.sh --cron-add             # --report görevini crontab'a ekler
./monitor.sh --cron-remove          # Cron görevini kaldırır
./monitor.sh --cron-status          # Aktif cron zamanlamasını gösterir

# Diğer (ayarlar ve yardım)
./monitor.sh --config
./monitor.sh --cli help
./monitor.sh --help
```

> ![CLI Kullanımı](screenshots/cli.png)

---

## Zorunlu Özellikler Tablosu (Bölüm 4)

Aşağıdaki tabloda proje şartnamesinin 4. bölümünde istenen tüm zorunlu özelliklerin kodda hangi dosya ve satırlarda karşılandığı gösterilmiştir:

|  No | Özellik            | Açıklama                                                                                      | Dosya                                                                                                                                                        | Satır                                                                                                              |
| --: | ------------------ | --------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------ |
|   1 | Üç çalışma kipi    | `--gui` (`zenity`), `--tui` (`whiptail`) ve `--cli` komut satırı kipi seçimi                  | [monitor.sh](monitor.sh), [interfaces/gui.sh](interfaces/gui.sh), [interfaces/tui.sh](interfaces/tui.sh), [interfaces/cli.sh](interfaces/cli.sh)             | `monitor.sh:308–320`, `interfaces/gui.sh:299–337`, `interfaces/tui.sh:290–325`, `interfaces/cli.sh:120–286`        |
|   2 | Cron ile zamanlama | Rapor üreten `--report` işlevini `crontab`'a ekleme ve kaldırma (`cron_ekle`, `cron_kaldir`)  | [lib/cron.sh](lib/cron.sh), [monitor.sh](monitor.sh)                                                                                                         | `lib/cron.sh:75–148`, `monitor.sh:325–327`                                                                         |
|   3 | Günlük (log) tutma | İşlemlerin ve hataların tarih damgasıyla `>>` ve `2>>` kullanılarak dosyaya yazılması         | [lib/log.sh](lib/log.sh)                                                                                                                                     | `lib/log.sh:60–74`                                                                                                 |
|   4 | Fonksiyonlar       | Kodun modüler fonksiyonlara bölünmesi (en az 3 fonksiyon; projede 40+ fonksiyon)              | [monitor.sh](monitor.sh), [lib/cpu.sh](lib/cpu.sh), [lib/process.sh](lib/process.sh)                                                                         | `monitor.sh:22–293`                                                                                                |
|   5 | Koşul ve döngüler  | `if`, `case`, `for` ve `while` yapılarının kullanılması                                       | [monitor.sh](monitor.sh), [lib/report.sh](lib/report.sh)                                                                                                     | `if`: `monitor.sh:23`, `case`: `monitor.sh:307–335`, `for`: `monitor.sh:185–200`, `while`: `lib/report.sh:190–203` |
|   6 | Dizi               | Bash dizilerinin (`local -a`) kullanılması                                                    | [monitor.sh](monitor.sh), [lib/cpu.sh](lib/cpu.sh), [lib/report.sh](lib/report.sh)                                                                           | `monitor.sh:176–183`, `lib/cpu.sh:7`, `lib/report.sh:26`                                                           |
|   7 | Pipe zinciri       | En az üç komuttan oluşan pipe zinciri (`ps \| sort \| awk` ve `printf \| grep \| awk`)        | [lib/process.sh](lib/process.sh), [lib/cron.sh](lib/cron.sh)                                                                                                 | `lib/process.sh:33–35`, `lib/cron.sh:162–164`                                                                      |
|   8 | Düzenli ifade      | `grep`, `awk` ve Bash `=~` ile düzenli ifade kullanımı                                        | [lib/cpu.sh](lib/cpu.sh), [lib/memory.sh](lib/memory.sh), [lib/cron.sh](lib/cron.sh), [monitor.sh](monitor.sh)                                               | `lib/cpu.sh:19`, `lib/memory.sh:20`, `lib/cron.sh:22`, `monitor.sh:188`                                            |
|   9 | Ayarlar            | Eşik değerleri, aralık, dizinler ve cron zamanlamasının `config.conf` dosyasından okunması    | [config.conf](config.conf), [monitor.sh](monitor.sh)                                                                                                         | `config.conf:1–21`, `monitor.sh:7, 22–36` (`load_config`)                                                          |
|  10 | Hata kontrolü      | Eksik bağımlılık (`command -v`), yazma/yetki kontrolü, hatalı girdi ve çıkış kodu kontrolleri | [lib/cron.sh](lib/cron.sh), [interfaces/tui.sh](interfaces/tui.sh), [interfaces/gui.sh](interfaces/gui.sh), [lib/process_control.sh](lib/process_control.sh) | `lib/cron.sh:8`, `interfaces/tui.sh:9`, `interfaces/gui.sh:9`, `lib/process_control.sh:4–26`                       |

> Tablodaki satır sayıların GitHub'taki son commite göre yazılmıştır.

---

## Geliştirme ve Doğrulama

Tüm betikler `shellcheck` ile denetlenmiştir:

```bash
shellcheck -x monitor.sh lib/*.sh interfaces/*.sh
```

## Pardus Uyumluluğu ve Testler

Proje Pardus işletim sistemi üzerinde test edilmiştir. Testler kapsamında CPU, RAM ve disk ölçümleri, eşik kontrolü, süreç listeleme ve yönetimi, hatalı parametre kontrolleri, CSV raporlama, log kayıtları ve cron zamanlama işlemleri doğrulanmıştır.

CLI, TUI ve GUI çalışma kiplerinin işlevselliği Pardus ortamında kontrol edilmiştir. Testlere ait ekran görüntüleri `screenshots/` dizininde bulunmaktadır.

## Lisans

Bu proje [LICENSE](LICENSE) dosyasında belirtilen koşullar altında lisanslanmıştır.
