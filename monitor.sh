#!/bin/bash

set -o pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1 #Projenin bulunduğu klasorun yolunu tutmak icin

CONFIG_FILE="$PROJECT_DIR/config.conf" #Ayar dosyasının yolu
DISK_SCRIPT="$PROJECT_DIR/lib/disk.sh" #Disk kullanim hesaplama dosya yolu
MEMORY_SCRIPT="$PROJECT_DIR/lib/memory.sh" #Ram kullanim hesaplama dosya yolu
CPU_SCRIPT="$PROJECT_DIR/lib/cpu.sh" #CPU kullanim hesaplama dosya yolu
PROCESS_SCRIPT="$PROJECT_DIR/lib/process.sh" #Surec kullanim hesaplama dosya yolu
PROCESS_CONTROL_SCRIPT="$PROJECT_DIR/lib/process_control.sh" #Surec kontrol fonksiyonlari
ALERTS_SCRIPT="$PROJECT_DIR/lib/alerts.sh" #Uyari fonksiyonlari
LOG_SCRIPT="$PROJECT_DIR/lib/log.sh" #Log fonksiyonlari
REPORT_SCRIPT="$PROJECT_DIR/lib/report.sh" #Rapor fonksiyonlari
CRON_SCRIPT="$PROJECT_DIR/lib/cron.sh" #Cron fonksiyonlari
CLI_SCRIPT="$PROJECT_DIR/interfaces/cli.sh" #CLI arayuz fonksiyonlari
TUI_SCRIPT="$PROJECT_DIR/interfaces/tui.sh" #TUI arayuz fonksiyonlari
GUI_SCRIPT="$PROJECT_DIR/interfaces/gui.sh" #GUI arayuz fonksiyonlari

#Config dosyasini yukleme
load_config() {
  if [[ ! -r "$CONFIG_FILE" ]]; then #dosyanin okunabilirligini kontrol etme
    echo "Hata: Config dosyası okunamıyor." >&2
    return 1
  fi #if blogunu kapatmak icin
  
  #config dosyasini programa yukleme
  # shellcheck source=config.conf
  source "$CONFIG_FILE" || {
    echo "Hata: Config dosyası yüklenemedi." >&2
    return 1
  } 

  return 0
}

#Disk hesaplama fonksiyonunu yuklemek icin
disk_modulu_yukle() {
  if [[ ! -r "$DISK_SCRIPT" ]]; then
    echo "Hata: disk.sh bulunamadı: $DISK_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/disk.sh
  source "$DISK_SCRIPT" || return 1

  return 0
}

#Ram hesaplama fonksiyonunu yuklemek icin
memory_modulu_yukle() {
  if [[ ! -r "$MEMORY_SCRIPT" ]]; then
    echo "Hata: memory.sh bulunamadı: $MEMORY_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/memory.sh
  source "$MEMORY_SCRIPT" || return 1

  return 0
}

#CPU hesaplama fonksiyonunu yuklemek icin
cpu_modulu_yukle() {
  if [[ ! -r "$CPU_SCRIPT" ]]; then
    echo "Hata: cpu.sh bulunamadı: $CPU_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/cpu.sh
  source "$CPU_SCRIPT" || return 1

  return 0
}

#Surec hesaplama fonksiyonunu yuklemek icin
process_modulu_yukle() {
  if [[ ! -r "$PROCESS_SCRIPT" ]]; then
    echo "Hata: process.sh bulunamadı: $PROCESS_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/process.sh
  source "$PROCESS_SCRIPT" || return 1

  return 0
}

process_control_modulu_yukle() {
  if [[ ! -r "$PROCESS_CONTROL_SCRIPT" ]]; then
    echo "Hata: process_control.sh bulunamadı: $PROCESS_CONTROL_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/process_control.sh
  source "$PROCESS_CONTROL_SCRIPT" || return 1

  return 0
}

#Uyari modulunu yuklemek icin
alerts_modulu_yukle() {
  if [[ ! -r "$ALERTS_SCRIPT" ]]; then
    echo "Hata: alerts.sh bulunamadı: $ALERTS_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/alerts.sh
  source "$ALERTS_SCRIPT" || return 1

  return 0
}

#Log modulunu yuklemek icin
log_modulu_yukle() {
  if [[ ! -r "$LOG_SCRIPT" ]]; then
    echo "Hata: log.sh bulunamadı: $LOG_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/log.sh
  source "$LOG_SCRIPT" || return 1

  return 0
}

#Rapor modulunu yuklemek icin
report_modulu_yukle() {
  if [[ ! -r "$REPORT_SCRIPT" ]]; then
    echo "Hata: report.sh bulunamadı: $REPORT_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/report.sh
  source "$REPORT_SCRIPT" || return 1

  return 0
}

#Rapor sistemini hazirlama fonksiyonu
rapor_sistemini_hazirla() {
  log_modulu_yukle || return 1
  log_dosya_hazirla > /dev/null || return 1

  cpu_modulu_yukle || return 1
  memory_modulu_yukle || return 1
  disk_modulu_yukle || return 1
  process_modulu_yukle || return 1
  alerts_modulu_yukle || return 1
  report_modulu_yukle || return 1

  rapor_dizini_hazirla || return 1

  return 0
}

#Cron modulunu yuklemek icin
cron_modulu_yukle() {
  if [[ ! -r "$CRON_SCRIPT" ]]; then
    echo "Hata: cron.sh bulunamadı: $CRON_SCRIPT." >&2
    return 1
  fi

  #shellcheck source=lib/cron.sh
  source "$CRON_SCRIPT" || return 1

  return 0
}


#Esik degerleri dogrulama
validate_config() {
  local deger #yerel degisken okuma

  #esik degerlerini sirayla diziye atama
  local -a esik_degerleri=(
    "$CPU_UYARI"
    "$CPU_KRITIK"
    "$RAM_UYARI"
    "$RAM_KRITIK"
    "$DISK_UYARI"
    "$DISK_KRITIK"
   )

  for deger in "${esik_degerleri[@]}"; do 

    #degerin sayisal olup olmadigini kontrol et
    if ! [[ "$deger" =~ ^[0-9]{1,3}$ ]]; then 
      echo "Hata: Eşik değerleri tam sayı olmalıdır." >&2
      return 1
    fi

    #degerin 1-100 arasi oldugunu kontrol et
    if (( 10#$deger < 1 || 10#$deger > 100 )); then 
      echo "Hata: Eşik değerleri 1-100 arasında olmalıdır." >&2
      return 1
    fi
  
  done #dongu kapatma

  #Rapor sayisini kontrol et
    if ! [[ "$RAPOR_MAX_ADET" =~ ^[1-9][0-9]{0,5}$ ]]; then
      echo "HATA: Maksimum rapor sayısı pozitif tam sayı olmalıdır." >&2
      return 1
    fi

  #Uyari ve kritik esiklerini karsilastirma
  if (( 10#$CPU_UYARI >= 10#$CPU_KRITIK )) ||
    (( 10#$RAM_UYARI >= 10#$RAM_KRITIK )) ||
    (( 10#$DISK_UYARI >= 10#$DISK_KRITIK )); then
    echo "Hata: Uyarı eşiği değeri kritik eşiğinden küçük olmalıdır." >&2
    return 1
  fi

  #izleme araligi kontrolu
  if ! [[ "$IZLEME_ARALIK" =~ ^[1-9][0-9]{0,5}$ ]]; then
    echo "Hata: İzleme aralığı pozitif tam sayı olmalıdır." >&2
    return 1
  fi

  #Listelenecek surec sayisi kontrolu
  if ! [[ "$EN_COK_SUREC_SAYISI" =~ ^[1-9][0-9]{0,5}$ ]]; then
    echo "Hata: Süreç sayısı pozitif tam sayı olmalıdır." >&2
    return 1
  fi

  return 0
}

#Yardim menusu
show_help() {
    echo "=========================="
    echo " Pardus Resource Monitor "
    echo "=========================="
    echo ""
    echo "Kullanım:"
    echo " ./monitor.sh --gui   Grafik Arayüz"
    echo " ./monitor.sh --tui   Terminal Arayüz "
    echo " ./monitor.sh --cli   Komut Satırı Modu"
    echo " ./monitor.sh --help, -h   Yardım Menüsünü Göster"
    echo " ./monitor.sh --config   Mevcut Ayarları Göster"
    echo " ./monitor.sh --test-disk   Disk Kullanımını Test Et"
    echo " ./monitor.sh --test-memory   RAM Kullanımını Test Et"
    echo " ./monitor.sh --test-cpu   CPU Kullanımını Test Et"
    echo " ./monitor.sh --test-process   Süreç Kullanımını Test Et"
    echo " ./monitor.sh --kill PID   Süreci onay alarak sonlandır"
    echo " ./monitor.sh --stop PID   Süreci duraklat"
    echo " ./monitor.sh --continue PID   Duraklatılmış süreci devam ettir"
    echo " ./monitor.sh --renice PID NICE   Süreç önceliğini değiştir (-20 ile 19 arası)"
    echo " ./monitor.sh --test-alerts   Örnek değerlerle eşik sistemini test et"
    echo " ./monitor.sh --test-status   Gerçek sistem kaynaklarını göster"
    echo " ./monitor.sh --log   Log dosyalarını listele"
    echo " ./monitor.sh --test-report   Rapor sistemini test et"
    echo " ./monitor.sh --report   Tek ölçümlük rapor oluştur"
    echo " ./monitor.sh --monitor   Periyodik İzleme Modu"
    echo " ./monitor.sh --cron-add   Rapor görevini crontab'a ekle"
    echo " ./monitor.sh --cron-remove   Rapor görevini crontab'dan kaldır"
    echo " ./monitor.sh --cron-status   Cron görevinin durumunu göster"
    echo ""
}

#Grafik arayuz fonksiyonu
run_gui() {
    if [[ ! -r "$GUI_SCRIPT" ]]; then
      echo "Hata: gui.sh bulunamadı: $GUI_SCRIPT." >&2
      return 1
    fi

    #shellcheck source=interfaces/gui.sh
    source "$GUI_SCRIPT" || return 1

    gui_baslat
}

#Terminal arayuz fonksiyonu
run_tui() {
    if [[ ! -r "$TUI_SCRIPT" ]]; then
      echo "Hata: tui.sh bulunamadı: $TUI_SCRIPT." >&2
      return 1
    fi

    #shellcheck source=interfaces/tui.sh
    source "$TUI_SCRIPT" || return 1

    tui_baslat
}

#Komut satiri fonksiyonu
run_cli() {
    if [[ ! -r "$CLI_SCRIPT" ]]; then
      echo "Hata: cli.sh bulunamadı: $CLI_SCRIPT." >&2
      return 1
    fi

    #shellcheck source=interfaces/cli.sh
    source "$CLI_SCRIPT" || return 1

    cli_baslat "$@"
}

#Config ayarlarini gosterme
show_config() {
  echo "Mevcut Uygulama Ayarları"
  echo "--------------------------"
  echo "CPU sınırı: %$CPU_UYARI / %$CPU_KRITIK"
  echo "RAM sınırı: %$RAM_UYARI / %$RAM_KRITIK"
  echo "Disk sınırı: %$DISK_UYARI / %$DISK_KRITIK"
  echo "Ölçüm aralığı: $IZLEME_ARALIK saniye"
  echo "Süreç sayısı: $EN_COK_SUREC_SAYISI"
}

#Calisma kipi secimi
main() {
  case "${1:-}" in
    --gui) #grafik arayuz secme
      run_gui || return 1
      ;; 

    --tui) #terminal arayuz secme
      run_tui || return 1
      ;;
    
    --cli) #komut satir kipi secme (--cli sonrasindaki alt komutlari aktar)
      shift
      run_cli "$@" || return 1
      ;;

    --help|-h|"") #yardım menusunu cagırma
      show_help
      ;;

    --config) #ayarlari yukler, dogrular ve gosterir
      load_config || return 1
      validate_config || return 1
      show_config
      ;;

    --test-disk) #disk kullanimini test etme
      load_config || return 1
      validate_config || return 1
      disk_modulu_yukle || return 1

      local disk_kullanim
      disk_kullanim=$(disk_kullanim_hesapla) || return 1

      echo "Disk kullanımı: %$disk_kullanim"
      ;;

    --test-memory) #ram kullanimini test etme
      load_config || return 1
      validate_config || return 1
      memory_modulu_yukle || return 1

      local ram_kullanim
      ram_kullanim=$(ram_kullanim_hesapla "${2:-/proc/meminfo}") || return 1 #terminalden verilen ikinci paremetreyi alir

      echo "RAM kullanımı: %$ram_kullanim"
      ;;

    --test-cpu) #cpu kullanimini test etme (parametre yoksa /proc/stat, iki dosya verilirse onlar kullanilir) 
      load_config || return 1
      validate_config || return 1
      cpu_modulu_yukle || return 1

      local cpu_kullanim
      cpu_kullanim=$(cpu_kullanim_hesapla "${2:-/proc/stat}" "${3:-}") || return 1

      echo "CPU kullanımı: %$cpu_kullanim"
      ;;

    --kill) #sureci onay alarak sonlandirma
      load_config || return 1
      validate_config || return 1
      process_control_modulu_yukle || return 1
      log_modulu_yukle || return 1

      #PID verilmediyse once uyar
      if [[ -z "${2:-}" ]]; then
        echo "Hata: PID belirtilmedi. Kullanim: $0 --kill <PID>" >&2
        return 1
      fi

      #Gecersiz, korumali veya olmayan PID icin onay sormadan hata ver
      pid_dogrula "$2" || return 1 

      if onay_al "PID $2 sonlandırılsın mı?"; then
        if surec_sonlandir "$2"; then
          log_bilgi "PID $2 sonlandırıldı."
        else
          log_hata "PID $2 sonlandırılamadı."
          return 1
        fi
      else 
        echo "PID $2 sonlandırma işlemi iptal edildi."
        log_bilgi "PID $2 sonlandırma işlemi kullanıcı tarafından iptal edildi."
        return 0
      fi
      ;;

    --stop) #Sureci duraklatma
      load_config || return 1
      validate_config || return 1
      process_control_modulu_yukle || return 1
      log_modulu_yukle || return 1
      if surec_duraklat "${2:-}"; then
      log_bilgi "PID ${2:-} duraklatıldı."
      else
        log_hata "PID ${2:-} duraklatılamadı."
        return 1
      fi
      ;;

    --continue) #Sureci devam ettirme
      load_config || return 1
      validate_config || return 1
      process_control_modulu_yukle || return 1
      log_modulu_yukle || return 1
      if surec_devam_ettir "${2:-}"; then
        log_bilgi "PID ${2:-} devam ettirildi."
      else
        log_hata "PID ${2:-} devam ettirilemedi."
        return 1
      fi
      ;;

    --renice) #Surecin onceligini degistirme
      load_config || return 1
      validate_config || return 1
      process_control_modulu_yukle || return 1
      log_modulu_yukle || return 1
      if surec_oncelik_degistir "${2:-}" "${3:-}"; then
        log_bilgi "PID ${2:-} önceliği ${3:-} olarak değiştirildi."
      else
        log_hata "PID ${2:-} önceliği ${3:-} olarak değiştirilemedi."
        return 1
      fi
      ;;

    --log) #Log dosyasini goruntuleme
      load_config || return 1
      validate_config || return 1
      log_modulu_yukle || return 1
      log_goruntule "${2:-20}" || return 1
      ;;

    --test-status) #Gercek zamanli sistem kaynak durumlarini test etme
      load_config || return 1
      validate_config || return 1

      cpu_modulu_yukle || return 1
      memory_modulu_yukle || return 1
      disk_modulu_yukle || return 1
      alerts_modulu_yukle || return 1

      kaynaklari_kontrol_et
      ;;

    --test-process) #surec listelemeyi test etme
      load_config || return 1
      validate_config || return 1
      process_modulu_yukle || return 1

      echo "En çok CPU kullanan süreçler:"
      cpu_surecleri_listele || return 1 #fonksiyonlar kendi ciktisini yazdirir
      echo ""
      echo "En çok RAM kullanan süreçler:"
      ram_surecleri_listele || return 1
      ;;

    --test-alerts) #Ornek degerlerle esik sistemini test etmek icin
      load_config || return 1
      validate_config || return 1
      alerts_modulu_yukle || return 1

      kaynak_durumu_goster CPU 82 "$CPU_UYARI" "$CPU_KRITIK" || return 1
      kaynak_durumu_goster MEMORY 67 "$RAM_UYARI" "$RAM_KRITIK" || return 1
      kaynak_durumu_goster DISK 95 "$DISK_UYARI" "$DISK_KRITIK" || return 1
      ;;

    --test-report) #Ornek degerlerle rapor sistemini test etmek icin
      load_config || return 1
      validate_config || return 1
      log_modulu_yukle || return 1
      alerts_modulu_yukle || return 1
      report_modulu_yukle || return 1
      rapor_olustur || return 1

      rapora_kaydet 25 60 35 || return 1
      rapora_kaydet 82 65 35 || return 1
      rapora_kaydet 95 80 92 || return 1
      ;;

    --report) #Tek olcum icin rapor hazirlama
      load_config || return 1
      validate_config || return 1
      rapor_sistemini_hazirla || return 1
      kaynaklar_izleme_dongusu 1 || return 1
      ;;

    --monitor) #Periyodik izleme icin
      load_config || return 1
      validate_config || return 1
      rapor_sistemini_hazirla || return 1
      kaynaklar_izleme_dongusu "${2:-0}" || return 1
      ;;

    --cron-add) #Rapor gorevini crontab'e ekleme
      load_config || return 1
      validate_config || return 1
      log_modulu_yukle || return 1
      cron_modulu_yukle || return 1
      cron_ekle || return 1
      ;;

    --cron-remove) #Rapor gorevini crontab'dan kaldirmak icin
      load_config || return 1
      validate_config || return 1
      log_modulu_yukle || return 1
      cron_modulu_yukle || return 1
      cron_kaldir || return 1
      ;;

    --cron-status) #Cron gorevinin durumunu gosterme
      load_config || return 1
      validate_config || return 1
      cron_modulu_yukle || return 1
      cron_durum_goster || return 1
      ;;
    
    *) #gecersiz parametreleri yakalamak icin
        echo "Hata: Gecersiz veya eksik parametre: $1" >&2
        show_help
        return 1
        ;;
esac #case yapisini kapatma
}

#Programi baslat
main "$@"