#!/bin/bash

#Crontab icinde bu araca ait satiri tanimak icin kullanilan etiket
CRON_ETIKET="#pardus-resource-monitor-cron"

#crontab komutunun sistemde olup olmadigini kontrol eder
cron_kontrol_et() {
    if ! command -v crontab > /dev/null 2>&1; then #Komtun sistemde kurulu olup olmadigini kontrol et
        echo "Hata: crontab komutu bulunamadı. Kurulum: sudo apt install cron" >&2
        return 1
    fi

    return 0
}

#CRON_ZAMANLAMA degerinin dakika bazli gecerli bir cron zamani olup olmadigini kontrol eder
cron_zamanlama_dogrula() {
    local zamanlama="${CRON_ZAMANLAMA:-}"
    local desen='^(\*|\*/([1-9]|[1-5][0-9])) \* \* \* \*$'

    #Bos deger, eksik alan, */0 ve */60+ gibi aralik disi degerleri reddet
    if ! [[ "$zamanlama" =~ $desen ]]; then
        echo "Hata: Geçersiz CRON_ZAMANLAMA: '$zamanlama' (örnek: * * * * * veya */5 * * * *)" >&2
        return 1
    fi
    return 0
}

#Crontab'a eklenecek satiri olusturur
cron_satiri_olustur() {
    local betik="$PROJECT_DIR/monitor.sh"
    local cron_log="$LOG_DIZIN/cron.log"

    # Ana betigin okunabilirligini kontrol et
    if [[ ! -r "$betik" ]]; then
        echo "Hata: Ana betik bulunamadı veya okunamıyor." >&2
        return 1
    fi

    # Log dizininin yazilabilirligini kontrol et
    if [[ ! -d "$LOG_DIZIN" || ! -w "$LOG_DIZIN" ]]; then
        echo "Hata: Log dizini hazır değil veya yazma yetkisi yok." >&2
        return 1
    fi

    #Cron ortaminda PATH kisitli oldugu icin bash tam yoluyla cagrilir
    echo "$CRON_ZAMANLAMA /bin/bash \"$betik\" --report >> \"$cron_log\" 2>&1 $CRON_ETIKET"
}

#Mevcut cron kayitlarini guvenli sekilde okur; kayit yoksa bos doner, gercek hatada 1 dondurur
cron_kayitlari_oku() {
    local cikti
    local durum

    #crontab -l komutunu calistir ve hata cikti vs varsa yakala
    cikti=$(LC_ALL=C crontab -l 2>&1)
    durum=$?

    #Crontab komutunun donus degeri 0 ise yani hata yoksa ciktiyi yazdir ve 0 don
    if (( durum == 0 )); then
        printf '%s\n' "$cikti"
        return 0
    fi

    #Kullanicinin hic crontab'i yoksa hata degil, bos liste olarak kabul edilir
    if [[ "$cikti" =~ [nN]o[[:space:]]crontab ]]; then
        return 0
    fi

    echo "Hata: Crontab okunamadı: $cikti" >&2
    return 1
}

#Rapor uretme gorevini crontab'a ekler
cron_ekle() {
    local mevcut
    local yeni_satir

    cron_kontrol_et || return 1
    cron_zamanlama_dogrula || return 1

    #Mevcut cron kayitlarini oku
    mevcut=$(cron_kayitlari_oku) || return 1

    #Araca ait cron kaydi varsa islem yapmadan geri don
    if printf '%s\n' "$mevcut" | grep -qF "$CRON_ETIKET"; then
        echo "Bilgi: Cron görevi zaten ekli. Önce --cron-remove ile kaldırabilirsiniz."
        return 0
    fi

    #Cron gorevi icin gerekli satiri olustur
    yeni_satir=$(cron_satiri_olustur) || return 1

    #Mevcut crontab icerigine yeni satiri ekler ve crontab'i gunceller
    if ! { [[ -n "$mevcut" ]] && printf '%s\n' "$mevcut"; printf '%s\n' "$yeni_satir"; } | crontab -; then
        echo "Hata: Cron görevi eklenemedi." >&2
        log_hata "Cron görevi eklenemedi."
        return 1
    fi

    log_bilgi "Cron görevi eklendi: $CRON_ZAMANLAMA" || {
        echo "Uyarı: Cron görevi eklendi, ancak log yazısı günlük dosyasına aktarılamadı."
    }
    echo "Cron görevi eklendi: $CRON_ZAMANLAMA"
    return 0
}

#Bu araca ait cron gorevini crontab'dan kaldirir
cron_kaldir() {
    local mevcut
    local kalan
    local filtre_durumu

    cron_kontrol_et || return 1

    #Mevcut cron kayitlarini oku
    mevcut=$(cron_kayitlari_oku) || return 1

    #Araca ait cron kaydi yoksa islem yapmadan geri don
    if ! printf '%s\n' "$mevcut" | grep -qF "$CRON_ETIKET"; then
        echo "Bilgi: Kaldırılacak cron görevi bulunamadı."
        return 0
    fi

    #Projeye ait satir disindaki tum kayitlari koru (hepsi silindiyse grep 1 doner)
    kalan=$(printf '%s\n' "$mevcut" | grep -vF "$CRON_ETIKET")
    filtre_durumu=$?

    #grep cikis kodu 1'den buyukse gercek bir filtreleme hatasi olusmustur (0: satir kaldi, 1: tum satirlar silindi)
    if (( filtre_durumu > 1 )); then
        echo "Hata: Cron kayıtları filtrelenemedi." >&2
        log_hata "Cron kayıtları filtrelenemedi."
        return 1
    fi

    #crontab -r yerine bos veya kalan listeyi yazdirarak cikis kodunu kontrol et
    if ! { [[ -n "$kalan" ]] && printf '%s\n' "$kalan" || true; } | crontab -; then
        echo "Hata: Cron görevi kaldırılamadı." >&2
        log_hata "Cron görevi kaldırılamadı."
        return 1
    fi

    log_bilgi "Cron görevi kaldırıldı." || {
        echo "Uyarı: Cron görevi kaldırıldı, ancak log kaydı yazılamadı."
    }
    echo "Cron görevi kaldırıldı."
    return 0
}

#Cron gorevinin durumunu gosterir
cron_durum_goster() {
    local mevcut
    local zamanlama

    cron_kontrol_et || return 1
    mevcut=$(cron_kayitlari_oku) || return 1

    #Kullanicinin crontab'inda araca ait cron kaydi var mi diye kontrol eder.
    if printf '%s\n' "$mevcut" | grep -qF "$CRON_ETIKET"; then

        #Araca ait cron kaydinin zamanlamasini alir
        zamanlama=$(printf '%s\n' "$mevcut" |
            grep -F "$CRON_ETIKET" |
            awk '{print $1, $2, $3, $4, $5}') || return 1

        echo "Cron görevi aktif."
        echo "Zamanlama: $zamanlama"
        echo "İşlem: Otomatik CSV rapor oluşturma"
        echo "Log dosyası: $LOG_DIZIN/cron.log"

    else
        echo "Cron görevi aktif değil."
    fi

    return 0
} 