#!/bin/bash

#Ram kullanimini yuzde olarak hesaplayacak fonksiyon
ram_kullanim_hesapla() {
    local toplam_ram #toplam ram kapasitesi
    local kullanilabilir_ram #kullanilabilir ram miktari
    local kullanilan_ram #hesaplanan kullanilan ram miktari
    local ram_kullanim #hesaplanan ram kullani yuzdesi
    local bellek_dosyasi="${1:-/proc/meminfo}" #ram bilgilerinin alinacagi dosya (Varsayilan olarak /proc/meminfo dosyasini kullanir)

    #Bellek dosyasinin okunabilirligini kontrol icin
    if [[ ! -r "$bellek_dosyasi" ]]; then
        echo "Hata: Bellek dosyası okunamıyor: $bellek_dosyasi" >&2
        return 1
    fi

    #Toplam ram miktarini alma
    #Bellek bilgileri icinde MemTotal satirini grep ile bulur ve awk ile ikinci sutunu alir.
    #Sonuc degiskene atanir. Hata olursa return 1 ile fonksiyondan cikar.
    toplam_ram=$(grep '^MemTotal:' "$bellek_dosyasi" | awk '{print $2}') || {
        echo "Hata: MemTotal bilgisi okunamadı." >&2
        return 1
    }

    #Kullanilabilir ram miktarini alma
    kullanilabilir_ram=$(grep '^MemAvailable:' "$bellek_dosyasi" | awk '{print $2}') || {
        echo "Hata: MemAvailable bilgisi okunamadı." >&2
        return 1
    }
    #Degerlerin sayisal olmasini kontrol etme
    if ! [[ "$toplam_ram" =~ ^[0-9]+$ && "$kullanilabilir_ram" =~ ^[0-9]+$ ]]; then 
        echo "Hata: RAM değerleri geçersiz." >&2
        return 1
    fi

    #Toplam ram ve kullanilabilir ram degerlerinin matametiksel olarak gecerliligini kontrol etemk icin
    if ((10#$toplam_ram <= 0 || 10#$kullanilabilir_ram > 10#$toplam_ram )); then
        echo "Hata: Bellek değerleri geçersiz. Toplam RAM: $toplam_ram, Kullanılabilir RAM: $kullanilabilir_ram" >&2
        return 1
    fi

    #Kullanilan ram miktarini hesaplama
    kullanilan_ram=$((10#$toplam_ram - 10#$kullanilabilir_ram))

    #Ram kullanim yuzdesi hesaplama
    ram_kullanim=$((kullanilan_ram * 100 / 10#$toplam_ram))

    echo "$ram_kullanim" #olcum degeri dondurme
}