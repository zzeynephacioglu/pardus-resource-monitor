#!/bin/bash

#Disk kullanimini yuzde olarak hesaplayacak fonksiyon
disk_kullanim_hesapla() {
    local disk_kullanim #Yerel degisken

    #Disk hedefinin gecerliligini kontrol icin
    if [[ -z "$DISK_HEDEF" || ! -e "$DISK_HEDEF" ]]; then
        echo "Hata: Geçersiz disk hedefi: $DISK_HEDEF" >&2
        return 1
    fi

    #Disk kullanimi icin ciktiyi degiskene atar, hata alirsa mesaj firlatir
    disk_kullanim=$(df -P "$DISK_HEDEF" | awk 'NR==2 {print $5}' | tr -d '%') || {
        echo "Hata: Disk bilgileri alınamadı." >&2
        return 1
     } 

    if ! [[ "$disk_kullanim" =~ ^[0-9]+$ ]]; then #sonucun rakamlardan olusmasini kontrol etme
        echo "Hata: Disk kullanımı ölçülemedi." >&2
        return 1
    fi

    echo "$disk_kullanim" #olcum degeri sonucu
}