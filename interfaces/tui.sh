#!/bin/bash

# TUI pencere boyutlari
TUI_YUKSEKLIK=20
TUI_GENISLIK=75

# whiptail aracinin kurulu olup olmadigini kontrol eder
tui_bagimlilik_kontrol() {
    if ! command -v whiptail > /dev/null 2>&1; then
        echo "Hata: whiptail bulunamadı. Kurulum: sudo apt install whiptail" >&2
        return 1
    fi

    return 0
}

# Metin uzunsa kaydirilabilir (scrolltext), kisa ise normal msgbox gosterir
tui_mesaj_goster() {
    local baslik="${1:-Bilgi}"
    local icerik="${2:-}"
    local satir_sayisi

    #Metin uzunsa kaydirilabilir (scrolltext), kisa ise normal msgbox gosterir
    satir_sayisi=$(printf '%s\n' "$icerik" | wc -l)
    if (( satir_sayisi > 8 )); then
        whiptail --title "$baslik" --scrolltext --msgbox "$icerik" "$TUI_YUKSEKLIK" "$TUI_GENISLIK"
    else
        whiptail --title "$baslik" --msgbox "$icerik" 14 68
    fi
}

#Hata pencerisini gosterir
tui_hata_goster() {
    local mesaj="${1:-Bilinmeyen hata}"

    whiptail --title "HATA" --msgbox "$mesaj" 12 65
}

# Kullanicidan metin/sayi girisi alir; iptal edilirse 1 doner
tui_girdi_al() {
    local baslik="${1:-Giriş}"
    local mesaj="${2:-Değer giriniz:}"
    local varsayilan="${3:-}"

    whiptail --title "$baslik" --inputbox "$mesaj" 12 65 "$varsayilan" 3>&1 1>&2 2>&3
}

# Kullanicidan evet/hayir onayi alir
tui_onay_al() {
    local baslik="${1:-Onay}"
    local mesaj="${2:-Devam edilsin mi?}"

    whiptail --title "$baslik" --defaultno --yes-button "Evet" --no-button "Hayır" --yesno "$mesaj" 12 65
}

#Verilen fonksiyonu calistirir ve ciktisini pencerede gosterir
tui_cikti_goster() {
    local baslik="$1"
    local cikti

    shift

    # Verilen komutu calistirir ve ciktisini whiptail msgbox icinde gosterir
    if cikti=$("$@" 2>&1); then
        tui_mesaj_goster "$baslik" "${cikti:-İşlem başarıyla tamamlandı.}"
    else
        tui_hata_goster "${cikti:-İşlem başarısız oldu.}"
        return 1
    fi
    return 0 
}

# Sistem kaynak durumunu (CPU, RAM, Disk) olcup ekranda gosterir
tui_kaynak_durumu() {
    local cikti

    cpu_modulu_yukle || return 1
    memory_modulu_yukle || return 1
    disk_modulu_yukle || return 1
    alerts_modulu_yukle || return 1

    if ! cikti=$(kaynaklari_kontrol_et 2>&1); then
        tui_mesaj_goster "Hata" "$cikti"
        return 1
    fi

    tui_mesaj_goster "Sistem Kaynak Durumu" "$cikti"
}

# En cok CPU veya RAM kullanan surecleri listeler
tui_surec_listele() {
    local tur="${1:-cpu}"
    local baslik="En Çok CPU Kullanan Süreçler"
    local cikti

    process_modulu_yukle || return 1

    # RAM ya da CPU'ya göre surecleri listeler
    if [[ "$tur" == "ram" ]]; then
        baslik="En Çok RAM Kullanan Süreçler"
        cikti=$(ram_surecleri_listele 2>&1) || {
            tui_mesaj_goster "Hata" "$cikti"
            return 1
        }
    else
        cikti=$(cpu_surecleri_listele 2>&1) || {
            tui_mesaj_goster "Hata" "$cikti"
            return 1
        }
    fi

    tui_mesaj_goster "$baslik" "$cikti"
}

# Secilen surec islemini (stop, continue, kill, renice) ortak akista calistirir
tui_surec_islemi() {
    local islem="${1:-}"
    local pid nice_degeri cikti
    local basari_msg hata_msg
    local durum

    # Kullanicidan PID alir
    pid=$(tui_girdi_al "PID Girişi" "İşlem yapılacak sürecin PID değerini girin:") || return 0

    if ! cikti=$(pid_dogrula "$pid" 2>&1); then
        tui_hata_goster "$cikti"
        return 1
    fi

    # Yapilacak islemi belirler
    case "$islem" in
        stop) #Sureci duraklatir
            cikti=$(surec_duraklat "$pid" 2>&1)
            durum=$?
            basari_msg="TUI: PID $pid duraklatıldı."
            hata_msg="TUI: PID $pid duraklatılamadı."
            ;;
        continue) #Sureci devam ettirir
            cikti=$(surec_devam_ettir "$pid" 2>&1)
            durum=$?
            basari_msg="TUI: PID $pid devam ettirildi."
            hata_msg="TUI: PID $pid devam ettirilemedi."
            ;;
        kill) #Sureci sonlandirir
            if ! tui_onay_al "Sonlandırma Onayı" "PID $pid sonlandırılsın mı?"; then
                log_bilgi "TUI: PID $pid sonlandırma işlemi iptal edildi."
                tui_mesaj_goster "İptal" "PID $pid sonlandırma işlemi iptal edildi."
                return 0
            fi
            cikti=$(surec_sonlandir "$pid" 2>&1)
            durum=$?
            basari_msg="TUI: PID $pid sonlandırıldı."
            hata_msg="TUI: PID $pid sonlandırılamadı."
            ;;
        renice) #Surecin onceligini degistirir
            nice_degeri=$(tui_girdi_al "Öncelik (Nice)" "Yeni nice değerini girin (-20 ile 19 arası):" "10") || return 0
            cikti=$(surec_oncelik_degistir "$pid" "$nice_degeri" 2>&1)
            durum=$?
            basari_msg="TUI: PID $pid önceliği $nice_degeri olarak değiştirildi."
            hata_msg="TUI: PID $pid önceliği $nice_degeri olarak değiştirilemedi."
            ;;
        *)
        tui_hata_goster "Geçersiz süreç işlemi: $islem"
        return 1
        ;;
    esac

    # Islem basarili ya da basarisiz ise ilgili mesajlari gosterir
    if (( durum == 0 )); then
        log_bilgi "$basari_msg"
        tui_mesaj_goster "Başarılı" "$cikti"
    else
        log_hata "$hata_msg"
        tui_hata_goster "$cikti"
        return 1
    fi

    return 0
}

# Surec yonetimi alt menusu (sonlandir, duraklat, devam ettir, oncelik)
tui_surec_yonetimi() {
    local secim

    process_control_modulu_yukle || return 1
    log_modulu_yukle || return 1

    #Islem secim menusu
    while true; do
        secim=$(whiptail --title "Süreç Yönetimi" --menu "Yapmak istediğiniz işlemi seçin:" 18 70 5 \
            "1" "Süreci Sonlandır (TERM - Onaylı)" \
            "2" "Süreci Duraklat (STOP)" \
            "3" "Süreci Devam Ettir (CONT)" \
            "4" "Süreç Önceliği Değiştir (renice)" \
            "0" "Ana Menüye Dön" \
            3>&1 1>&2 2>&3) || return 0

        [[ "$secim" == "0" ]] && return 0

        case "$secim" in
            1)
                tui_surec_islemi kill
                ;;
            2)
                tui_surec_islemi stop
                ;;
            3)
                tui_surec_islemi continue
                ;;
            4)
                tui_surec_islemi renice
                ;;
        esac
    done
}

# Cron zamanlama alt menusu
tui_cron_yonetimi() {
    local secim cikti

    log_modulu_yukle || return 1
    cron_modulu_yukle || return 1

    #Cron secim menusu
    while true; do
        secim=$(whiptail --title "Cron Zamanlama Yönetimi" --menu "İşlem seçin (Ayar: $CRON_ZAMANLAMA):" 15 64 4 \
            "1" "Cron Görevi Durumunu Göster" \
            "2" "Rapor Görevini Crontab'a Ekle" \
            "3" "Rapor Görevini Crontab'dan Kaldır" \
            "0" "Ana Menüye Dön" \
            3>&1 1>&2 2>&3) || return 0

        case "$secim" in
            1)
                tui_cikti_goster "Cron Durumu" cron_durum_goster
                ;;
            2)
                if cikti=$(cron_ekle 2>&1); then
                    tui_mesaj_goster "Cron Ekleme" "$cikti"
                else
                    tui_mesaj_goster "Hata" "$cikti"
                fi
                ;;
            3)
                if cikti=$(cron_kaldir 2>&1); then
                    tui_mesaj_goster "Cron Kaldırma" "$cikti"
                else
                    tui_mesaj_goster "Hata" "$cikti"
                fi
                ;;
            0)
                return 0
                ;;
        esac
    done
}

# Tek seferlik CSV rapor olusturur ve sonucu gosterir
tui_rapor_olustur() {
    local cikti

    #Rapor sistemini hazirla ve raporu olustur
    if ! cikti=$(rapor_sistemini_hazirla 2>&1 && kaynaklar_izleme_dongusu 1 2>&1); then
        tui_mesaj_goster "Rapor Hatası" "$cikti"
        return 1
    fi

    tui_mesaj_goster "Rapor Oluşturuldu" "$cikti"
}

# Son log kayitlarini gosterir
tui_loglari_goster() {
    local cikti

    log_modulu_yukle || return 1
    cikti=$(log_goruntule 30 2>&1) || {
        tui_mesaj_goster "Log Hatası" "$cikti"
        return 1
    }

    tui_mesaj_goster "Son Log Kayıtları (Son 30 Satır)" "$cikti"
}

#Mevcut config ayarlarini gosterir
tui_config_goster() {
    tui_cikti_goster "Mevcut Ayarlar" show_config
}

# TUI ana menusunu baslatir
tui_baslat() {
    local secim

    tui_bagimlilik_kontrol || return 1
    load_config || return 1
    validate_config || return 1

    #Tui ana menusu
    while true; do
        secim=$(whiptail --title "Pardus Kaynak İzleyici - TUI" --menu "Bir işlem seçin:" 21 75 9 \
            "1" "Sistem Kaynak Durumu (CPU / RAM / Disk)" \
            "2" "En Çok CPU Kullanan Süreçler" \
            "3" "En Çok RAM Kullanan Süreçler" \
            "4" "Süreç Yönetimi (Sonlandır / Duraklat / Öncelik)" \
            "5" "Tek Seferlik Rapor Oluştur (CSV)" \
            "6" "Log Kayıtlarını Görüntüle" \
            "7" "Cron Zamanlama Yönetimi" \
            "8" "Mevcut Ayarları Göster" \
            "0" "Çıkış" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) tui_kaynak_durumu ;;
            2) tui_surec_listele cpu ;;
            3) tui_surec_listele ram ;;
            4) tui_surec_yonetimi ;;
            5) tui_rapor_olustur ;;
            6) tui_loglari_goster ;;
            7) tui_cron_yonetimi ;;
            8) tui_config_goster ;;
            0) break ;;
        esac
    done

    return 0
}
