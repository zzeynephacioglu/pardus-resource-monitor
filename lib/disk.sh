#!/bin/bash

#Disk kullanimini yuzde olarak hesaplayacak fonksiyon
disk_kullanim_hesapla() {
    local disk_kullanim #Yerel degisken

    disk_kullanim=$(df -P "$DISK_HEDEF" | awk 'NR==2 {print $5}' | tr -d '%') || return 1 #ciktiyi degiskene atar, hata alırsa fonksiyon sonlanir

    if ! [[ "$disk_kullanim" =~ ^[0-9]+$ ]]; then #sonucun rakamlardan olusmasini kontrol etme
        echo "Hata: Disk kullanımı ölçülemedi." >&2
        return 1
    fi

    echo "$disk_kullanim" #olcum degeri sonucu
}