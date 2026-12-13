#!/bin/bash

#Surec kimligini dogrulama
pid_dogrula() {
    local pid="${1:-}"

    #PID pozitif tam sayi olmali
    if ! [[ "$pid" =~ ^[1-9][0-9]*$ ]]; then
        echo "Hata: Geçersiz PID: '$pid' (pozitif tam sayı olmalı)." >&2
        return 1
    fi

    #Kritik ve mevcut betige ait PID'leri koruma
    if (( pid == 1 || pid == $$ || pid == PPID )); then
        echo "Hata: PID $pid korumalı bir süreç, işlem yapılamaz." >&2
        return 1
    fi

    #Surecin varligini kontrol etme
    if ! ps -p "$pid" > /dev/null 2>&1; then
        echo "Hata: PID $pid ile çalışan süreç bulunamadı." >&2
        return 1
    fi

    return 0
}

#Verilen sinyali surece gonderen ortak fonksiyon
#Kullanim: surec_sinyal_gonder PID SINYAL "basari mesaji" "hata mesaji"
surec_sinyal_gonder() {
    local pid="${1:-}"
    local sinyal="${2:-}"
    local basari_mesaji="${3:-}"
    local hata_mesaji="${4:-}"

    pid_dogrula "$pid" || return 1

    #Sinyal turunu dogrulama
    case "$sinyal" in
        TERM|STOP|CONT) #Gecerli sinyaller
            ;;
        *)
            echo "Hata: Desteklenmeyen sinyal '$sinyal'" >&2
            return 1
            ;;
    esac

    #Surece sinyal gonderme
    if ! kill -"$sinyal" "$pid"; then
        echo "Hata: PID $pid $hata_mesaji" >&2
        return 1
    fi

    echo "PID $pid $basari_mesaji"
    return 0
}

#Sureci sonlandirma
surec_sonlandir() {
    surec_sinyal_gonder "${1:-}" TERM \
        "için sonlandırma sinyali gönderildi." \
        "sonlandırılamadı."
}

#Sureci duraklatma
surec_duraklat() {
    surec_sinyal_gonder "${1:-}" STOP \
        "için durdurma sinyali gönderildi." \
        "duraklatılamadı."
}

#Sureci devam ettirme
surec_devam_ettir() {
    surec_sinyal_gonder "${1:-}" CONT \
        "için devam ettirme sinyali gönderildi." \
        "devam ettirilemedi."
}

#Surecin onceligini degistirme
surec_oncelik_degistir() {
    local pid="${1:-}"
    local nice_degeri="${2:-}"

    #Nice degerinin tam sayi olup olmadigini ve araligini kontrol etme
    pid_dogrula "$pid" || return 1
    if ! [[ "$nice_degeri" =~ ^-?[0-9]+$ ]] || ((nice_degeri < -20 || nice_degeri > 19)); then
        echo "Hata: Nice değeri -20 ile 19 arasında tam sayı olmalıdır." >&2
        return 1
    fi

    #Nice degerini degistirme
    if ! renice -n "$nice_degeri" "-p" "$pid" > /dev/null 2>&1; then
        echo "Hata: PID $pid onceligi $nice_degeri olarak degistirilemedi (Negatif değerler için root yetkisi gerekebilir)." >&2
        return 1
    fi

    echo "PID $pid onceligi $nice_degeri olarak basariyla degistirildi."
    return 0
}

#Kullaniciya evet/hayir sorusu sorar; e veya E ise basarili doner
onay_al() {
    local soru="${1:-Devam edilsin mi?}"
    local cevap

    read -r -p "$soru [e/H]: " cevap #Kullanicidan alinan cevabin buyuk kucuk harf duyarsiz eslestirilmesi

    if [[ "$cevap" =~ ^[eE]$ ]]; then #e veya E girildiginde 0 (basarili) dondurur
        return 0
    fi

    return 1
}