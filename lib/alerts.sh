#!/bin/bash

#Kullanim esiklerin belirlemek icin
esik_durumu_belirle() {
    local kullanim="${1:-}"
    local uyari="${2:-}"
    local kritik="${3:-}"
    local deger

    #Parametreleri kontrol etme
    for deger in "${kullanim}" "${uyari}" "${kritik}" ; do 
        # Sayısal mi diye kontrol et
        if ! [[ "$deger" =~ ^[0-9]{1,3}$ ]]; then
            echo "Hata: Geçersiz kullanım veya eşik değeri." >&2
            return 1
        fi

        #Degerler 1-100 arasinda mi
        if (( 10#$deger < 0 || 10#$deger > 100 )); then
            echo "Hata: Değerler 0 ile 100 arasında olmalıdır." >&2
            return 1
        fi
    done

    #Esiklerin dogrulugunu kontrol etme
    if (( 10#$uyari < 1 || 10#$uyari >= 10#$kritik)); then
        echo "Hata: Geçersiz uyarı ve kritik eşik değerleri." >&2
        return 1
    fi

    #Kullanim durumunu belirleme
    if (( 10#$kullanim >= 10#$kritik )); then
        echo "KRİTİK"
    elif (( 10#$kullanim >= 10#$uyari )); then
        echo "UYARI"
    else
        echo "NORMAL"
    fi

    return 0
}

#Kaynak kullanimini ve durumunu gosterme
kaynak_durumu_goster() {
    local kaynak="${1:-}"
    local kullanim="${2:-}"
    local uyari="${3:-}"
    local kritik="${4:-}"
    local durum

    #esik durum fonksiyonunu cagir ve durumu değişkene atar
    durum=$(esik_durumu_belirle "${kullanim}" "${uyari}" "${kritik}") || return 1 

    #Kullanim durumuna göre uyarı mesajı
    printf '%s kullanımı: "%s" %%%s\n' "$kaynak" "$durum" "$kullanim" 

    return 0
}

#Sistem kaynaklarini olcme ve esiklerini kontrol etme
kaynaklari_kontrol_et() {
    local cpu_kullanim
    local ram_kullanim
    local disk_kullanim

    #Kaynak kullanimlarini hesaplama
    cpu_kullanim=$(cpu_kullanim_hesapla) || return 1
    ram_kullanim=$(ram_kullanim_hesapla) || return 1
    disk_kullanim=$(disk_kullanim_hesapla) || return 1

    #CPU kullanimini kontrol et
    kaynak_durumu_goster "CPU" "${cpu_kullanim}" "${CPU_UYARI}" "${CPU_KRITIK}" || return 1

    #RAM kullanimini kontrol et
    kaynak_durumu_goster "RAM" "${ram_kullanim}" "${RAM_UYARI}" "${RAM_KRITIK}" || return 1

    #Disk kullanimini kontrol et
    kaynak_durumu_goster "Disk" "${disk_kullanim}" "${DISK_UYARI}" "${DISK_KRITIK}" || return 1

    return 0
}