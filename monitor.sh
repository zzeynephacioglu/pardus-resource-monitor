#!/bin/bash

set -o pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" #Projenin bulunduğu klasorun yolunu tutmak icin

#Ayar dosyasının yolu
CONFIG_FILE="$PROJECT_DIR/config.conf"

#Config dosyasini yukleme
load_config() {
  if [[ ! -r "$CONFIG_FILE" ]]; then #dosyanin okunabilirligini kontrol etme
    echo "Hata: Config dosyası okunamıyor." >&2
    return 1
  fi #if blogunu kapatmak icin
  
  # shellcheck source=config.conf
  source "$CONFIG_FILE" #config dosyasni programa yukleme
}

#Esik degerleri dogrulama
validate_config() {
  local deger #yerel degisken okuma

  for deger in "$CPU_UYARI" "$RAM_UYARI" "$DISK_KRITIK"; do #esik degerleirni sirayla deger degiskenine ata

    if ! [[ "$deger" =~ ^[0-9]{1,3}$ ]]; then #degerin sayisal olup olmadigini kontrol et
      echo "Hata: Eşik değerleri tam sayı olmalıdır." >&2
      return 1
    fi

    if (( 10#$deger < 1 || 10#$deger > 100 )); then #degerin 1-100 arasi oldugunu kontrol et
      echo "Hata: Eşik değerleri 1-100 arasında olmalıdır." >&2
      return 1
    fi

  done #dongu kapatma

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
    echo ""
}

#Grafik arayuz fonksiyonu
run_gui() {
    echo "GUI modu seçildi. Grafik arayüz başlatılıyor..."
}

#Terminal arayuz fonksiyonu
run_tui() {
    echo "TUI modu seçildi. Terminal arayüzü başlatılıyor..."
} 

#Komut satiri fonksiyonu
run_cli() {
    echo "CLI modu seçildi. Komut satiri modu başlatılıyor..."
}

#Config ayarlarini gosterme
show_config() {
  echo "Mevcut Uygulama Ayarları"
  echo "--------------------------"
  echo "CPU sınırı: %$CPU_UYARI"
  echo "RAM sınırı: %$RAM_UYARI"
  echo "Disk sınırı: %$DISK_KRITIK"
  echo "Ölçüm aralığı: $IZLEME_ARALIK saniye"
  echo "Süreç sayısı: $EN_COK_SUREC_SAYISI"
}

#Calisma kipi secimi
main() {
  case "${1:-}" in
    --gui) #grafik arayuz secme
      run_gui
      ;; #seçenegin bittigini belirtir

    --tui) #terminal arayuz secme
      run_tui
      ;;
    
    --cli) #komut satir kipi secme
      run_cli
      ;;

    --help|-h|"") #yardım menusunu cagırma
      show_help
      ;;

    --config) #ayarlari yukler, dogrular ve gosterir
      load_config || return 1
      validate_config || return 1
      show_config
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