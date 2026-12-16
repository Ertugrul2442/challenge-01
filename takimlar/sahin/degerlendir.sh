#!/usr/bin/env bash
# Sahin degerlendirme betigi. olcum/calistir.py bu dosyayi takim klasorunde, internetsiz calistirir.
# Tanimli ortam degiskenleri: TAKIM_DIZINI, TEST_SETI, CIKTI_DIZINI (olcum/README.md).
#
# 1) src/konum.py : test-seti/ornekler'deki her kareyi kartta isler. etiketler.csv'den YALNIZ ipucu sutunlarini
#                   (pusula yonu, barometre yer izi, onceki konum) okur -> $CIKTI_DIZINI/tahminler.csv
# 2) src/puanla.py: tahminleri gercek konumlarla karsilastirir -> $CIKTI_DIZINI/sonuc.json
set -euo pipefail
cd "$TAKIM_DIZINI"

export OPENCV_LOG_LEVEL=ERROR
# Kartin 4 cekirdegi. Kucuk matris carpimlarinda gereginden fazla is parcacigi isi yavaslatiyor (16.12 olculdu).
export OPENBLAS_NUM_THREADS="${OPENBLAS_NUM_THREADS:-4}"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"

python3 src/konum.py --test-seti "$TEST_SETI" --cikti "$CIKTI_DIZINI"
python3 src/puanla.py --test-seti "$TEST_SETI" --cikti "$CIKTI_DIZINI"
