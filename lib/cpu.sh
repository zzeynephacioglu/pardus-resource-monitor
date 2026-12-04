#!/bin/bash

#Verilen stat dosyasindan toplam ve bosta CPU sayaclarini okur ("toplam bosta" seklinde yazar)
cpu_sayac_oku() {
    local stat_dosyasi="${1:-/proc/stat}" #okunacak dosya
    local satir #ilk "cpu" satiri
    local -a alanlar #satirdaki sayilar
    local toplam=0 #ilk 8 CPU alani toplami
    local bosta #idle + iowait
    local alan #dongu degiskeni

    #Dosyanin okunabilir olup olmadigini kontrol etmek icin
    if [[ ! -r "$stat_dosyasi" ]]; then
        echo "Hata: CPU dosyası okunamıyor: $stat_dosyasi" >&2
        return 1
    fi

    #Sadece toplam CPU satirini (cpu0, cpu1 degil) al
    satir=$(grep -m1 '^cpu[[:space:]]' "$stat_dosyasi") || {
        echo "Hata: CPU satırı bulunamadı: $stat_dosyasi" >&2
        return 1
    }

    #Ilk kelime (cpu) atilir, kalan sayilar diziye yazilir
    read -r -a alanlar <<< "${satir#cpu}"

    #user - nice - system - idle - iowait - irq - softirq - steal icin en az 8 alan gerekir
    if (( ${#alanlar[@]} < 8 )); then
        echo "Hata: CPU satırı eksik alan içeriyor." >&2
        return 1
    fi

    #Ilk 8 alanin sayisal oldugunu kontrol edip toplama
    for alan in "${alanlar[@]:0:8}"; do
        if ! [[ "$alan" =~ ^[0-9]+$ ]]; then
            echo "Hata: CPU değerleri geçersiz." >&2
            return 1
        fi
        #user+nice+system+idle+iowait+irq+softirq+steal alanlarindaki degerleri toplar
        toplam=$((toplam + 10#$alan)) 
    done

    #idle + iowait alanlarindaki degerleri toplar
    bosta=$((10#${alanlar[3]} + 10#${alanlar[4]})) 

    echo "$toplam $bosta"
}

#CPU kullanimini yuzde olarak hesaplar
#Iki dosya verilirse: ilk dosya onceki, ikinci dosya sonraki olcum sayilir (test icin)
cpu_kullanim_hesapla() {
    local dosya1="${1:-/proc/stat}" #cpu sayaclarinin bulundugu dosya
    local dosya2="${2:-}" #ikinci cpu sayaclarinin bulundugu dosya
    local sayac1 sayac2 #"toplam bosta" ciftleri
    local toplam1 bosta1 toplam2 bosta2 #onceki ve sonraki sayilar icin degisken tanimlar
    local fark_toplam fark_bosta cpu_kullanim #farkli hesaplamalar icin degisken tanimlar

    #dosya1'den okunan degerleri sayac1 degiskenine atar
    sayac1=$(cpu_sayac_oku "$dosya1") || return 1 

    if [[ -n "$dosya2" ]]; then #ikinci dosya varsa
        sayac2=$(cpu_sayac_oku "$dosya2") || return 1 #sayac2 degiskenine dosya2'den okunan degerleri atar
    else #ikinci dosya yoksa
        sleep 1 || return 1 #ikinci olcum icin bekle ve bekleme isi basarisiz olursa hata dondur
        sayac2=$(cpu_sayac_oku "$dosya1") || return 1 #sayac2 degiskenine dosya1'den okunan degerleri atar
    fi

    #sayac1 dosyasindan toplam1 ve bosta1 bolumlerini okur
    read -r toplam1 bosta1 <<< "$sayac1" 
    #sayac2 dosyasindan toplam2 ve bosta2 bolumlerini okur
    read -r toplam2 bosta2 <<< "$sayac2" 


    #toplam1 ve toplam2 farkini hesaplar
    fark_toplam=$((toplam2 - toplam1)) 
    #bosta1 ve bosta2 farkini hesaplar
    fark_bosta=$((bosta2 - bosta1)) 

    #Sayaclar geriye gitmemeli, aralik sifir olmamali
    if (( fark_toplam <= 0 || fark_bosta < 0 || fark_bosta > fark_toplam )); then 
        echo "Hata: CPU ölçüm farkı geçersiz (toplam: $fark_toplam, boşta: $fark_bosta)." >&2
        return 1
    fi

    cpu_kullanim=$(( (fark_toplam - fark_bosta) * 100 / fark_toplam )) #cpu kullanim yuzdesini hesaplar

    echo "$cpu_kullanim"
}
