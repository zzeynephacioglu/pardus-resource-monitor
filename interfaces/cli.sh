#!/bin/bash

# CLI modunda kullanilabilecek tum komutlari listeler
cli_yardim_goster() {
    echo "=========================================="
    echo " PARDUS KAYNAK IZLEYICI - CLI"
    echo "=========================================="
    echo ""
    echo "Kullanım: ./monitor.sh --cli [komut]"
    echo ""
    echo "KAYNAK IZLEME:"
    echo "  status          Tüm kaynak durumları (CPU, RAM, Disk)"
    echo "  cpu             Sadece CPU kullanımı ve durumu"
    echo "  ram             Sadece RAM kullanımı ve durumu"
    echo "  disk            Sadece Disk kullanımı ve durumu"
    echo ""
    echo "SUREC YONETIMI:"
    echo "  processes cpu   CPU'ya göre en çok kullanan süreçler"
    echo "  processes ram   RAM'e göre en çok kullanan süreçler"
    echo "  stop PID        Süreci duraklat"
    echo "  continue PID    Duraklatılmış süreci devam ettir"
    echo "  kill PID        Süreci onay alarak sonlandır"
    echo "  renice PID N    Süreç önceliğini değiştir (-20 ile 19)"
    echo ""
    echo "RAPORLAMA VE LOG:"
    echo "  report          Tek seferlik CSV rapor oluştur"
    echo "  monitor [N]     Periyodik izleme (N=0 sonsuz)"
    echo "  log [N]         Son N log kaydını göster (varsayılan 20)"
    echo ""
    echo "CRON YONETIMI:"
    echo "  cron-add        Cron görevi ekle"
    echo "  cron-remove     Cron görevi kaldır"
    echo "  cron-status     Cron durumunu göster"
    echo ""
    echo "DIGER:"
    echo "  config          Mevcut ayarları göster"
    echo "  help            Bu yardım menüsünü göster"
    echo "=========================================="

    return 0
}

# Komutun beklenen parametre sayisini kontrol eder
cli_parametre_kontrol() {
    local beklenen="$1"
    local mevcut="$2"
    local kullanim="$3"

    # Eksik veya fazla parametre varsa ayri anlasilir mesaj doner
    if (( mevcut < beklenen )); then
        echo "Hata: '$kullanim' komutu için eksik parametre ($beklenen parametre gerekir, $mevcut verildi)." >&2
        echo "Kullanım: ./monitor.sh --cli $kullanim" >&2
        return 1
    elif (( mevcut > beklenen )); then
        echo "Hata: '$kullanim' komutu için fazla parametre ($beklenen parametre gerekir, $mevcut verildi)." >&2
        echo "Kullanım: ./monitor.sh --cli $kullanim" >&2
        return 1
    fi

    return 0
}

# Secilen tek bir kaynagin (cpu, ram veya disk) kullanimini ve esik durumunu gosterir
cli_kaynak_goster() {
    local kaynak="${1:-}"
    local kullanim

    alerts_modulu_yukle || return 1

    # Kaynağa göre CPU, RAM veya Disk kullanımını hesapla ve göster
    case "$kaynak" in
        cpu)
            cpu_modulu_yukle || return 1
            kullanim=$(cpu_kullanim_hesapla) || return 1
            kaynak_durumu_goster "CPU" "$kullanim" "$CPU_UYARI" "$CPU_KRITIK" || return 1
            ;;
        ram)
            memory_modulu_yukle || return 1
            kullanim=$(ram_kullanim_hesapla) || return 1
            kaynak_durumu_goster "RAM" "$kullanim" "$RAM_UYARI" "$RAM_KRITIK" || return 1
            ;;
        disk)
            disk_modulu_yukle || return 1
            kullanim=$(disk_kullanim_hesapla) || return 1
            kaynak_durumu_goster "Disk" "$kullanim" "$DISK_UYARI" "$DISK_KRITIK" || return 1
            ;;
        *)
            echo "Hata: Geçersiz kaynak türü: '$kaynak' (cpu, ram veya disk olmalı)." >&2
            return 1
            ;;
    esac

    return 0
}

# Surecleri secilen siralamaya (cpu veya ram) gore listeler
cli_surecleri_goster() {
    local tur="${1:-}"

    process_modulu_yukle || return 1

    # Sıralama türüne göre CPU veya RAM yüzdelerine göre listele
    case "$tur" in
        cpu)
            cpu_surecleri_listele || return 1
            ;;
        ram)
            ram_surecleri_listele || return 1
            ;;
        *)
            echo "Hata: Geçersiz sıralama türü: '$tur' (cpu veya ram olmalı)." >&2
            return 1
            ;;
    esac

    return 0
}

# CLI komutlarini yoneten ana fonksiyon
cli_baslat() {
    local komut="${1:-help}"

    # Ilk parametreyi (alt komutu) ayir, kalan argumanlar $1, $2... olarak kalsin
    if (( $# > 0 )); then
        shift
    fi

    # Yardim komutu disinda ayar dosyasini yukle ve dogrula
    if [[ "$komut" != "help" && "$komut" != "-h" && "$komut" != "--help" ]]; then
        load_config || return 1
        validate_config || return 1
    fi

    # CLI komutlarini yonet
    case "$komut" in
        help|-h|--help) # Kullanici yardim istediyse
            cli_parametre_kontrol 0 "$#" "help|-h|--help" || return 1
            cli_yardim_goster
            ;;

        status) # Tum kaynak durumlarini goster
            cli_parametre_kontrol 0 "$#" "status" || return 1
            cpu_modulu_yukle || return 1
            memory_modulu_yukle || return 1
            disk_modulu_yukle || return 1
            alerts_modulu_yukle || return 1
            kaynaklari_kontrol_et || return 1
            ;;

        cpu|ram|disk) # Secilen kaynagin durumunu goster
            cli_parametre_kontrol 0 "$#" "$komut" || return 1
            cli_kaynak_goster "$komut" || return 1
            ;;

        processes) # Surecleri secilen siralamaya gore listeler
            cli_parametre_kontrol 1 "$#" "processes cpu|ram" || return 1
            cli_surecleri_goster "$1" || return 1
            ;;

        kill) # Secilen sureci sonlandirir
            cli_parametre_kontrol 1 "$#" "kill PID" || return 1
            process_control_modulu_yukle || return 1
            log_modulu_yukle || return 1

            # Onay sormadan once PID'in gecerli ve canli oldugunu dogrula
            pid_dogrula "$1" || return 1

            if onay_al "PID $1 sonlandırılsın mı?"; then
                if surec_sonlandir "$1"; then
                    log_bilgi "CLI: PID $1 sonlandırıldı."
                else
                    log_hata "CLI: PID $1 sonlandırılamadı."
                    return 1
                fi
            else
                echo "PID $1 sonlandırma işlemi iptal edildi."
                log_bilgi "CLI: PID $1 sonlandırma işlemi iptal edildi."
            fi
            ;;

        stop) # Secilen sureci duraklatir
            cli_parametre_kontrol 1 "$#" "stop PID" || return 1
            process_control_modulu_yukle || return 1
            log_modulu_yukle || return 1

            if surec_duraklat "$1"; then
                log_bilgi "CLI: PID $1 duraklatıldı."
            else
                log_hata "CLI: PID $1 duraklatılamadı."
                return 1
            fi
            ;;

        continue) # Secilen sureci devam ettirir
            cli_parametre_kontrol 1 "$#" "continue PID" || return 1
            process_control_modulu_yukle || return 1
            log_modulu_yukle || return 1

            if surec_devam_ettir "$1"; then
                log_bilgi "CLI: PID $1 devam ettirildi."
            else
                log_hata "CLI: PID $1 devam ettirilemedi."
                return 1
            fi
            ;;

        renice) # Surecin onceligini degistirir
            cli_parametre_kontrol 2 "$#" "renice PID NICE" || return 1
            process_control_modulu_yukle || return 1
            log_modulu_yukle || return 1

            if surec_oncelik_degistir "$1" "$2"; then
                log_bilgi "CLI: PID $1 önceliği $2 olarak değiştirildi."
            else
                log_hata "CLI: PID $1 önceliği $2 olarak değiştirilemedi."
                return 1
            fi
            ;;

        report) # Rapor uretir
            cli_parametre_kontrol 0 "$#" "report" || return 1
            rapor_sistemini_hazirla || return 1
            kaynaklar_izleme_dongusu 1 || return 1
            ;;

        monitor) # Olcum yapar
            if (( $# > 1 )); then
                echo "Hata: 'monitor' komutu en fazla 1 parametre alır ($# verildi)." >&2
                echo "Kullanım: ./monitor.sh --cli monitor [ölçüm sayısı]" >&2
                return 1
            fi
            rapor_sistemini_hazirla || return 1
            kaynaklar_izleme_dongusu "${1:-0}" || return 1
            ;;

        log) # Loglari gosterir
            if (( $# > 1 )); then
                echo "Hata: 'log' komutu en fazla 1 parametre alır ($# verildi)." >&2
                echo "Kullanım: ./monitor.sh --cli log [satır sayısı]" >&2
                return 1
            fi

            local satir_sayisi="${1:-20}"

            if ! [[ "$satir_sayisi" =~ ^[1-9][0-9]{0,5}$ ]]; then
                echo "Hata: Log satır sayısı pozitif tam sayı olmalıdır: $satir_sayisi" >&2
                return 1
            fi

            log_modulu_yukle || return 1
            log_goruntule "$satir_sayisi" || return 1
            ;;

        cron-add) # Cron'a ekler
            cli_parametre_kontrol 0 "$#" "cron-add" || return 1
            log_modulu_yukle || return 1
            cron_modulu_yukle || return 1
            cron_ekle || return 1
            ;;

        cron-remove) # Cron'dan kaldirir
            cli_parametre_kontrol 0 "$#" "cron-remove" || return 1
            log_modulu_yukle || return 1
            cron_modulu_yukle || return 1
            cron_kaldir || return 1
            ;;

        cron-status) # Cron'un durumunu gosterir
            cli_parametre_kontrol 0 "$#" "cron-status" || return 1
            cron_modulu_yukle || return 1
            cron_durum_goster || return 1
            ;;

        config) # Konfigürasyonu gosterir
            cli_parametre_kontrol 0 "$#" "config" || return 1
            show_config || return 1
            ;;

        *) # Gecersiz komut
            echo "Hata: Geçersiz CLI komutu: '$komut'" >&2
            cli_yardim_goster
            return 1
            ;;
    esac
    return 0
}