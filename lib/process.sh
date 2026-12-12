#!/bin/bash

#Surecleri belirtilen kaynag gore listeleme
surec_listele() {
    local kaynak="${1:-cpu}" #Fonksiyona ilk arguman verilemzse varsayilan cpu olarak atanir
    local surec_sayisi="$EN_COK_SUREC_SAYISI" #Listelenecek maksimum surec sayisi
    local sutun
    local sonuc

    #Surec sayisini dogrulama
    if ! [[ "$surec_sayisi" =~ ^[1-9][0-9]{0,5}$ ]]; then #1-999999 araliginda pozitif tam sayi kontrolu
        echo "Hata: Süreç sayısı geçerli değil." >&2
        return 1
    fi

    #Siralama icin sutun belrileme
    case "$kaynak" in
        cpu)
            sutun=2
            ;;
        ram)
            sutun=3
            ;;
        *)
            echo "Hata: Geçersiz sıralama türü: '$kaynak' " >&2
            return 1
            ;;
    esac

    #LC_ALL=C kullanarak ps ve sort komutlarinin dil ve yerel ayarlarini degistirir, bu sayede surecler dogru siralanir
    #Surecleri listeleme ve siralama
    sonuc=$(
        LC_ALL=C ps -A -o pid=,pcpu=,pmem=,comm= | # Süreçleri listele
        LC_ALL=C sort -k"$sutun","$sutun"nr | # Süreçleri belirtilen sutuna gore sirala buyukten kucuge
        awk -v n="$surec_sayisi" 'NR <= n' # Sadece belirtilen sayida sureci al
    ) || {
        echo "Hata: Süreçler listelenemedi." >&2
        return 1
    }
    
    #Ciktinin bos olup olmadigini degerlendirir
    if [[ -z "$sonuc" ]]; then
        echo "Hata: Süreç bulunamadı." >&2
        return 1
    fi

    printf "%5s %5s %5s %s\n" "PID" "CPU%" "MEM%" "COMMAND"
    printf "%s\n" "$sonuc"
}

#CPU kullanimina gore listeleme
cpu_surecleri_listele() {
    surec_listele cpu
}

#RAM kullanimina gore listeleme
ram_surecleri_listele() {
    surec_listele ram
}
