#!/bin/bash

#GUI pencere boyutlari
GUI_GENISLIK=650
GUI_YUKSEKLIK=450

#Zenity kurulu olup olmadigini kontrol eder
gui_bagimlilik_kontrol () {
    if ! command -v zenity >/dev/null 2>&1; then
        echo "HATA: Zenity kurulu degil. Kurulum: sudo apt install zenity"
        return 1
    fi

    #GUI ortamini kontrol eder
    if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
        echo "HATA: Grafik ortam algilanamadi."
        return 1
    fi
    return 0
}

# Bilgilendirme penceresi gosterir
gui_mesaj_goster() {
    local baslik="${1:-Bilgi}"
    local icerik="${2:-}"

    zenity --info --title="$baslik" --text="$icerik" --no-markup --width=500
}

#Hata pencerisini gosterir
gui_hata_goster() {
    local mesaj="${1:-Bilinmeyen hata}"

    zenity --error --title="HATA" --text="$mesaj" --no-markup --width=500
}

#Uyari penceresi gosterir
gui_uyari_goster() {
    local mesaj="${1:-Uyarı}"

    zenity --warning --title="Uyarı" --text="$mesaj" --no-markup --width=500
}

# Kullanicidan metin/sayi girisi alir; iptal edilirse 1 doner
gui_girdi_al() {
    local baslik="${1:-Giriş}"
    local mesaj="${2:-Değer giriniz:}"
    local varsayilan="${3:-}"

    zenity --entry --title="$baslik" --text="$mesaj" --entry-text="$varsayilan" --width=500
}

# Kullanicidan islem onayi alir
gui_onay_al() {
    local baslik="${1:-Onay}"
    local mesaj="${2:-Devam edilsin mi?}"

    zenity --question --title="$baslik" --text="$mesaj" --no-markup --ok-label="Evet" --cancel-label="Hayır" --default-cancel --width=500
}

#Uzun metinleri kaydirilabilir pencerede gosterir
gui_metin_goster() {
    local baslik="${1:-Bilgi}"
    local icerik="${2:-}"

    printf '%s\n' "$icerik" | zenity --text-info --title="$baslik" --font="Monospace 10" --width="$GUI_GENISLIK" --height="$GUI_YUKSEKLIK"
}

#Verilen fonksiyonu calistirir ve sonucunu gosterir
gui_cikti_goster() {
    local baslik="$1"
    local cikti

    shift

    #ciktiyi al
    if cikti=$("$@" 2>&1); then
        gui_metin_goster "$baslik" "${cikti:-İşlem başarıyla tamamlandı.}"
    else
        gui_hata_goster "${cikti:-İşlem başarısız oldu.}"
        return 1
    fi
    return 0 
}

# Sistem kaynak durumunu (CPU, RAM, Disk) olcup ekranda gosterir
gui_kaynak_durumu() {
    local cikti

    cpu_modulu_yukle || return 1
    memory_modulu_yukle || return 1
    disk_modulu_yukle || return 1
    alerts_modulu_yukle || return 1

    #kaynaklari kontrol et
    if ! cikti=$(kaynaklari_kontrol_et 2>&1); then
        gui_hata_goster "$cikti"
        return 1
    fi

    #kritik ve uyari durumlarina gore uyari veya bilgi mesajı gosterir
    if [[ "$cikti" == *"KRİTİK"* || "$cikti" == *"KRITIK"* || "$cikti" == *"UYARI"* ]]; then
       gui_uyari_goster "$cikti"
    else
        gui_mesaj_goster "Sistem Kaynak Durumu" "$cikti"
    fi
    return 0
}

# CPU veya RAM kullanimina gore surecleri listeler
gui_surec_listele() {
    local tur="${1:-cpu}"

    process_modulu_yukle || return 1

    case "$tur" in
        cpu)
            gui_cikti_goster "En Çok CPU Kullanan Süreçler" cpu_surecleri_listele
            ;;

        ram)
            gui_cikti_goster "En Çok RAM Kullanan Süreçler" ram_surecleri_listele
            ;;

        *)
            gui_hata_goster "Geçersiz süreç listeleme türü."
            return 1
            ;;
    esac
}

# Secilen surec islemini (stop, continue, kill, renice) ortak akista calistirir
gui_surec_islemi() {
    local islem="${1:-}"
    local pid nice_degeri cikti
    local basari_msg hata_msg
    local durum

    pid=$(gui_girdi_al "PID Girişi" "İşlem yapılacak sürecin PID değerini girin:") || return 0

    if ! cikti=$(pid_dogrula "$pid" 2>&1); then
        gui_hata_goster "$cikti"
        return 1
    fi

    case "$islem" in
        stop) #sureci duraklat
            cikti=$(surec_duraklat "$pid" 2>&1)
            durum=$?
            basari_msg="GUI: PID $pid duraklatıldı."
            hata_msg="GUI: PID $pid duraklatılamadı."
            ;;
        continue) #sureci devam ettir
            cikti=$(surec_devam_ettir "$pid" 2>&1)
            durum=$?
            basari_msg="GUI: PID $pid devam ettirildi."
            hata_msg="GUI: PID $pid devam ettirilemedi."
            ;;

        kill) #sureci sonlandir
            if ! gui_onay_al "Sonlandırma Onayı" "PID $pid sonlandırılsın mı?"; then
                log_bilgi "GUI: PID $pid sonlandırma işlemi iptal edildi."
                gui_mesaj_goster "İptal" "PID $pid sonlandırma işlemi iptal edildi."
                return 0
            fi
            cikti=$(surec_sonlandir "$pid" 2>&1)
            durum=$?
            basari_msg="GUI: PID $pid sonlandırıldı."
            hata_msg="GUI: PID $pid sonlandırılamadı."
            ;;

        renice) #surecin onceligini degistir
            nice_degeri=$(gui_girdi_al "Öncelik (Nice)" "Yeni nice değerini girin (-20 ile 19 arası):" "10") || return 0
            cikti=$(surec_oncelik_degistir "$pid" "$nice_degeri" 2>&1)
            durum=$?
            basari_msg="GUI: PID $pid önceliği $nice_degeri olarak değiştirildi."
            hata_msg="GUI: PID $pid önceliği $nice_degeri olarak değiştirilemedi."
            ;;

        *)
            gui_hata_goster "Geçersiz süreç işlemi: $islem"
            return 1
            ;;
    esac

    if (( durum == 0 )); then
        log_bilgi "$basari_msg" || gui_uyari_goster "İşlem başarılı ancak log kaydı alınamadı."
        gui_mesaj_goster "Başarılı" "$cikti"
    else
        log_hata "$hata_msg"
        gui_hata_goster "$cikti"
        return 1
    fi

    return 0
}

# Surec yonetimi alt menusu
gui_surec_yonetimi() {
    local secim

    process_control_modulu_yukle || return 1
    log_modulu_yukle || return 1

    while true; do
        secim=$(zenity --list \
            --title="Süreç Yönetimi" \
            --text="Yapmak istediğiniz işlemi seçiniz:" \
            --column="No" \
            --column="İşlem" \
            --width=550 \
            --height=350 \
            "1" "Süreci Sonlandır" \
            "2" "Süreci Duraklat" \
            "3" "Süreci Devam Ettir" \
            "4" "Süreç Önceliğini Değiştir" \
            "0" "Ana Menüye Dön") || return 0

        case "$secim" in
            1) gui_surec_islemi kill ;;
            2) gui_surec_islemi stop ;;
            3) gui_surec_islemi continue ;;
            4) gui_surec_islemi renice ;;
            0) return 0 ;;
        esac
    done
}

# Tek seferlik CSV rapor olusturur ve sonucu gosterir
gui_rapor_olustur() {
    local cikti

    #Rapor sistemini hazirla ve raporu olustur
    if ! cikti=$(rapor_sistemini_hazirla 2>&1 && kaynaklar_izleme_dongusu 1 2>&1); then
        gui_hata_goster "$cikti"
        return 1
    fi

    gui_mesaj_goster "Rapor Oluşturuldu" "$cikti"
    return 0
}

# Son log kayitlarini gosterir
gui_loglari_goster() {
    log_modulu_yukle || return 1

    gui_cikti_goster "Son Log Kayıtları (Son 30 Satır)" log_goruntule 30
}

#Mevcut config ayarlarini gosterir
gui_config_goster() {
    gui_cikti_goster "Mevcut Ayarlar" show_config
}

# Cron yonetimi alt menusu
gui_cron_yonetimi() {
    local secim

    log_modulu_yukle || return 1
    cron_modulu_yukle || return 1

    while true; do
        secim=$(zenity --list \
            --title="Cron Zamanlama Yönetimi" \
            --text="Mevcut zamanlama: $CRON_ZAMANLAMA" \
            --column="No" \
            --column="İşlem" \
            --width=550 \
            --height=300 \
            "1" "Cron Görevi Durumunu Göster" \
            "2" "Rapor Görevini Ekle" \
            "3" "Rapor Görevini Kaldır" \
            "0" "Ana Menüye Dön") || return 0

        case "$secim" in
            1)
                gui_cikti_goster "Cron Durumu" cron_durum_goster ;;

            2)
                if gui_onay_al "Cron Ekleme" "Otomatik rapor görevi eklensin mi?"; then
                    gui_cikti_goster "Cron Ekleme" cron_ekle
                fi
                ;;

            3)
                if gui_onay_al "Cron Kaldırma" "Otomatik rapor görevi kaldırılsın mı?"; then
                    gui_cikti_goster "Cron Kaldırma" cron_kaldir
                fi
                ;;

            0)
                return 0
                ;;
        esac
    done
}

# GUI ana menusunu baslatir
gui_baslat() {
    local secim

    gui_bagimlilik_kontrol || return 1
    load_config || return 1
    validate_config || return 1

    while true; do
        secim=$(zenity --list \
            --title="Pardus Kaynak İzleyici - GUI" \
            --text="Yapmak istediğiniz işlemi seçiniz:" \
            --column="No" \
            --column="İşlem" \
            --width="$GUI_GENISLIK" \
            --height="$GUI_YUKSEKLIK" \
            "1" "Sistem Kaynak Durumu" \
            "2" "En Çok CPU Kullanan Süreçler" \
            "3" "En Çok RAM Kullanan Süreçler" \
            "4" "Süreç Yönetimi" \
            "5" "Tek Seferlik CSV Rapor Oluştur" \
            "6" "Log Kayıtlarını Görüntüle" \
            "7" "Cron Zamanlama Yönetimi" \
            "8" "Mevcut Ayarları Göster" \
            "0" "Çıkış") || break

        case "$secim" in
            1) gui_kaynak_durumu ;;
            2) gui_surec_listele cpu ;;
            3) gui_surec_listele ram ;;
            4) gui_surec_yonetimi ;;
            5) gui_rapor_olustur ;;
            6) gui_loglari_goster ;;
            7) gui_cron_yonetimi ;;
            8) gui_config_goster ;;
            0) break ;;
        esac
    done
    return 0
}
    