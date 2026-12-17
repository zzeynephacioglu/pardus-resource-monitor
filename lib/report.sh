#!/bin/bash

#Rapor dizinini hazirlar ve yazma yetkisini kontrol eder
rapor_dizini_hazirla() {
    if [[ -z "${RAPOR_DIZIN:-}" ]]; then
        echo "Hata: RAPOR_DIZIN ayarı eksik." >&2
        return 1
    fi

    if ! mkdir -p "$RAPOR_DIZIN"; then
        echo "Hata: Rapor dizini oluşturulamadı: $RAPOR_DIZIN" >&2
        return 1
    fi

    if [[ ! -w "$RAPOR_DIZIN" ]]; then
        echo "Hata: Rapor dizinine yazma yetkisi yok: $RAPOR_DIZIN" >&2
        return 1
    fi

    return 0
}

#RAPOR_MAX_ADET sinirini asan en eski CSV rapor dosyalarini siler
eski_raporlari_temizle() {
    local max_adet="${RAPOR_MAX_ADET:-25}" #En fazla 25 rapor dosyasi tutulur
    local -a raporlar=() #Rapor dosyalarini tutmak icin dizi
    local dosya
    local toplam
    local silinecek_sayi
    local i

    if ! [[ "$max_adet" =~ ^[1-9][0-9]{0,5}$ ]]; then #RAPOR_MAX_ADET geçerli bir pozitif tam sayı olmalıdır.
        echo "Hata: RAPOR_MAX_ADET geçerli bir pozitif tam sayı olmalıdır." >&2
        return 1
    fi

    #Dosya adlari tarih sirali oldugu icin alfabetik sira eskiden yeniye dogrudur
    for dosya in "$RAPOR_DIZIN"/report_*.csv; do
        [[ -e "$dosya" ]] && raporlar+=("$dosya")
    done

    #Toplam rapor sayisini hesaplar
    toplam=${#raporlar[@]}
    if (( toplam <= max_adet )); then #Toplam rapor sayisi max_adet'ten az veya eşitse
        return 0
    fi

    #Silinecek rapor sayisini hesaplar
    silinecek_sayi=$((toplam - max_adet))
    for (( i = 0; i < silinecek_sayi; i++ )); do #Eski rapor dosyalarini siler
        rm -f "${raporlar[$i]}" || {
            echo "Hata: Eski rapor silinemedi: ${raporlar[$i]}" >&2
            return 1
        }
    done

    return 0
}

#Yeni bir CSV rapor dosyasi olusturur ve baslik satirini yazar
rapor_olustur() {
    local tarih

    rapor_dizini_hazirla || return 1

    #Rapor dosyasinin adini olusturur
    tarih=$(date '+%Y%m%d_%H%M%S') || return 1
    RAPOR_DOSYASI="$RAPOR_DIZIN/report_${tarih}_$$.csv"

    #noclobber mevcut dosyanin uzerine yazilmasini engeller
    if ! (
        set -o noclobber
        echo "tarih,cpu,ram,disk,cpu_durum,ram_durum,disk_durum" > "$RAPOR_DOSYASI"
    ); then
        echo "Hata: Rapor dosyası oluşturulamadı: $RAPOR_DOSYASI" >&2
        return 1
    fi

    eski_raporlari_temizle || return 1
    log_bilgi "Rapor oluşturuldu: $RAPOR_DOSYASI" || return 1

    echo "Rapor dosyası hazır: $RAPOR_DOSYASI"
    return 0
}

#Normal olmayan kaynak durumlarini log dosyasina kaydeder
kaynak_uyarisini_kaydet() {
    local kaynak="${1:-}"
    local kullanim="${2:-}"
    local durum="${3:-}"

    case "$durum" in
        NORMAL)
            return 0
            ;;
        UYARI)
            log_uyari "$kaynak kullanımı: %$kullanim"
            ;;
        KRİTİK)
            log_uyari "KRİTİK: $kaynak kullanımı: %$kullanim"
            ;;
        *)
            echo "Hata: Geçersiz kaynak durumu: $durum" >&2
            return 1
            ;;
    esac
}

#Verilen CPU, RAM ve Disk degerlerini aktif CSV raporuna satir olarak ekler
rapora_kaydet() {
    local cpu="${1:-}"
    local ram="${2:-}"
    local disk="${3:-}"
    local cpu_durum ram_durum disk_durum
    local tarih

    if [[ -z "${RAPOR_DOSYASI:-}" || ! -f "$RAPOR_DOSYASI" ]]; then
        echo "Hata: Rapor dosyası bulunamadı. Önce rapor_olustur çağrılmalıdır." >&2
        return 1
    fi

    #esik_durumu_belirle fonksiyonunu kullanarak cpu_durum, ram_durum ve disk_durum değişkenlerini ata
    cpu_durum=$(esik_durumu_belirle "$cpu" "$CPU_UYARI" "$CPU_KRITIK") || return 1
    ram_durum=$(esik_durumu_belirle "$ram" "$RAM_UYARI" "$RAM_KRITIK") || return 1
    disk_durum=$(esik_durumu_belirle "$disk" "$DISK_UYARI" "$DISK_KRITIK") || return 1

    tarih=$(date '+%Y-%m-%d %H:%M:%S') || return 1

    #CSV raporuna satir olarak ekler
    if ! printf "%s,%s,%s,%s,%s,%s,%s\n" \
        "$tarih" "$cpu" "$ram" "$disk" "$cpu_durum" "$ram_durum" "$disk_durum" \
        >> "$RAPOR_DOSYASI"; then
        log_hata "Rapor dosyasına yazılamadı: $RAPOR_DOSYASI"
        echo "Hata: Rapor dosyasına yazılamadı: $RAPOR_DOSYASI" >&2
        return 1
    fi

    log_bilgi "Ölçüm kaydedildi: CPU=%$cpu RAM=%$ram Disk=%$disk" || return 1

    #Normal olmayan kaynak durumlarini log dosyasina kaydeder
    kaynak_uyarisini_kaydet "CPU" "$cpu" "$cpu_durum" || return 1
    kaynak_uyarisini_kaydet "RAM" "$ram" "$ram_durum" || return 1
    kaynak_uyarisini_kaydet "Disk" "$disk" "$disk_durum" || return 1

    return 0
}

#Gercek sistem kaynaklarini olcer, rapora kaydeder ve ekranda gosterir
kaynak_olcumu_kaydet() {
    local cpu ram disk

    #cpu_kullanim_hesapla, ram_kullanim_hesapla ve disk_kullanim_hesapla fonksiyonlarini kullanarak cpu, ram ve disk değişkenlerini ata
    cpu=$(cpu_kullanim_hesapla) || return 1
    ram=$(ram_kullanim_hesapla) || return 1
    disk=$(disk_kullanim_hesapla) || return 1

    rapora_kaydet "$cpu" "$ram" "$disk" || return 1

    #kaynak_durumu_goster fonksiyonunu kullanarak cpu, ram ve disk durumlarini ekranda gosterir
    kaynak_durumu_goster "CPU" "$cpu" "$CPU_UYARI" "$CPU_KRITIK" || return 1
    kaynak_durumu_goster "RAM" "$ram" "$RAM_UYARI" "$RAM_KRITIK" || return 1
    kaynak_durumu_goster "Disk" "$disk" "$DISK_UYARI" "$DISK_KRITIK" || return 1

    return 0
}

#Belirli araliklarla sistem kaynaklarini izleme
kaynaklar_izleme_dongusu() {
    local olcum_sayisi="${1:-0}" #0 ise sonsuza kadar izleme
    local sayac=0
    local hata_durumu=0

    #olcum_sayisi 0-999999 arasında olmalıdır
    if ! [[ "$olcum_sayisi" =~ ^(0|[1-9][0-9]{0,5})$ ]]; then
      echo "HATA: Ölçüm sayısı geçerli bir tam sayı olmalıdır." >&2
      return 1
    fi

    #izleme aralığı 1-999999 saniye arasında olmalıdır
    if ! [[ "$IZLEME_ARALIK" =~ ^[1-9][0-9]{0,5}$ ]]; then
      echo "HATA: İzleme aralığı geçerli bir tam sayı olmalıdır." >&2
      return 1
    fi

    rapor_olustur || return 1

    log_bilgi "Periyodik izleme başladı. Her ${IZLEME_ARALIK} saniyede bir ölçüm yapılacak." || return 1

    #olcum_sayisi 0 ise sonsuza kadar, 0 dan büyükse o sayı kadar ölçüm yapar
    while (( olcum_sayisi == 0 || sayac < olcum_sayisi )); do
      echo "========================="
      echo "Ölçüm Zamanı: $(date '+%Y-%m-%d %H:%M:%S')"

      #kaynak_olcumu_kaydet fonksiyonu ile cpu, ram ve disk değerlerini ata
      if ! kaynak_olcumu_kaydet; then #kaynak_olcumu_kaydet hata dönerse
        hata_durumu=1
        break
      fi
      ((sayac++))
      if (( olcum_sayisi == 0 || sayac < olcum_sayisi )); then #sayac olcum_sayisina esit veya buyukse dongu biter
        sleep "$IZLEME_ARALIK" || return 1
      fi
    done

    log_bilgi "Periyodik izleme sonlandırıldı. Toplam $sayac ölçüm kaydedildi." || return 1

    return "$hata_durumu"
}
