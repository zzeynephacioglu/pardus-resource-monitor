#!/bin/bash

#Log dizini ve dosyasi hazirlama
log_dosya_hazirla() {
    if [[ -z "${LOG_DIZIN:-}" || -z "${LOG_DOSYASI:-}" ]]; then #LOG_DIZIN ya da LOG_DOSYASI bos mu diye kontrol ediyoruz
        echo "Hata: Log ayarları (LOG_DIZIN / LOG_DOSYASI) eksik." >&2 # Hata mesaji yazdiriyoruz
        return 1 # Hata kodu donduruyoruz
    fi

    local log_path="$LOG_DIZIN/$LOG_DOSYASI" # Log dosyasinin tam yolunu olusturuyoruz

    if ! mkdir -p "$LOG_DIZIN"; then #Log dizini olusturulamazsa 
        echo "Hata: Log dizini oluşturulamadı: $LOG_DIZIN" >&2
        return 1
    fi

    if ! touch "$log_path"; then #Log dosyasi olusturulamazsa
        echo "Hata: Log dosyası oluşturulamadı: $log_path" >&2
        return 1
    fi

    if [[ ! -w "$log_path" ]]; then #Log dosyasına yazma yetkisi yoksa
        echo "Hata: Log dosyasına yazma yetkisi yok: $log_path" >&2
        return 1
    fi

    echo "$log_path" #Log dosyasının tam yolunu donduruyoruz
    return 0
}

#Tarih ve seviye bilgisiyle log kaydi yazma fonksiyonu
log_yaz() {
    local seviye="${1:-BILGI}"
    local mesaj="${2:-}"
    local log_path
    local tarih

    #Mesaj bos mu kontrol et
    if [[ -z "$mesaj" ]]; then
        echo "Hata: Log mesajı boş olamaz." >&2
        return 1
    fi

    #Gecerli seviye kontrolu
    case "$seviye" in 
        BILGI|UYARI|HATA) ;; 
        *)
            echo "Hata: Geçersiz log seviyesi '$seviye' (BILGI, UYARI veya HATA olmalı)." >&2
            return 1
            ;;
    esac

    #Log dosyasina yazma izinlerini kontrol et
    log_path=$(log_dosya_hazirla)
    if [[ $? -ne 0 || -z "$log_path" ]]; then
        return 1
    fi

    #Tarih ve saat bilgisini al
    tarih=$(date '+%Y-%m-%d %H:%M:%S') || return 1 

    #Hatalar 2>> ile, normal islemler >> ile log dosyasina eklenir
    if [[ "$seviye" == "HATA" ]]; then
        { echo "[$tarih] [$seviye] $mesaj" >&2; } 2>> "$log_path" || {
            echo "Hata: Log dosyasına yazılamadı: $log_path" >&2
            return 1
        }
    else
        echo "[$tarih] [$seviye] $mesaj" >> "$log_path" || {
            echo "Hata: Log dosyasına yazılamadı: $log_path" >&2
            return 1
        }
    fi

    return 0
}

#Kısa log yazma fonksiyonları
log_bilgi() {
    log_yaz "BILGI" "$*"
}

log_uyari() {
    log_yaz "UYARI" "$*"
}

log_hata() {
    log_yaz "HATA" "$*"
}

#Log dosyasinin son N satirini gosterir (varsayilan 20)
log_goruntule() {
    local satir_sayisi="${1:-20}" #Varsayilan 20 satir
    local log_path="$LOG_DIZIN/$LOG_DOSYASI" #Log dosyasinin tam yolu

    #satir sayisinin pozitif tam sayi olup olmadigini kontrol et
    if ! [[ "$satir_sayisi" =~ ^[1-9][0-9]{0,5}$ ]]; then #Pozitif tam sayi kontrolu
        echo "Hata: Satır sayısı pozitif tam sayı olmalıdır." >&2
        return 1
    fi

    if [[ ! -f "$log_path" ]]; then #Log dosyasi yoksa
        echo "Henüz log kaydı bulunmuyor: $log_path"
        return 0
    fi

    if [[ ! -r "$log_path" ]]; then #Log dosyasi okunamiyorsa
        echo "Hata: Log dosyası okunamıyor: $log_path" >&2
        return 1
    fi

    tail -n "$satir_sayisi" "$log_path"
}

