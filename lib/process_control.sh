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
