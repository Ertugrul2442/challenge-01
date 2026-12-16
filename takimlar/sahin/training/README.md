# training/

Kartta değil, **geliştirme bilgisayarında** (x86, Ubuntu 24.04) çalışan hazırlık betikleri. Kartın kullandığı her dosya
(`model/` altındakiler ve `test-seti/`) bunlarla üretildi. Betikler geliştirme klasör düzenini varsayar
(proje kökünde `veri/`, `model/`, `harici/accelerated_features` = XFeat deposu, commit e92685f); yollar betiklerin başındadır.

| Sıra | Betik | Ne yapar | Ortam |
|---|---|---|---|
| 1 | `harita_indir.py` | SWISSIMAGE 10 cm karolarını swisstopo'nun açık veri servisinden (data.geo.admin.ch) indirir, 0,25 m/piksel mozaik yapar (2018, 2021, 2024) | Python 3.12, OpenCV |
| 2 | `xfeat_onnx.py` | XFeat ağını TIDL'e uygun hale getirip ONNX'e çevirir ve PyTorch ile eşdeğerliğini ölçer (fark ≤ 5·10⁻⁵) | PyTorch |
| 3 | `tidl_derle.py` | ONNX modeli AM67A hızlandırıcısı için derler (edgeai-tidl-tools 11_00_06_00, `c7x_firmware_version=11_00_00_00`, 8 bit, 2021 harita yılından 16 kalibrasyon karesi) → `model/tidl_xfeat_1024/` | Python 3.10, onnxruntime-tidl 1.15 |
| 4 | `harita_ozellik.py` | 2021 haritasının (0,5 m/piksel) noktalarını ve tanımlarını tam hassasiyetle **bir kez** çıkarır → `model/harita_2021_0.5m.npz` (383 443 nokta) | PyTorch |
| 5 | `sinav_uret.py` (+ `konum_olcum.py`) | Başka yıllardan sınav kareleri üretir (tohum 1 = test seti) | Python 3.12, OpenCV |
| 6 | `test_seti_kur.py` | Sınav klasörlerini `test-seti/` biçimine kopyalar (dosya adına yıl öneki) | Python 3 |

Eğitim: XFeat'in hazır ağırlıkları (verlab/accelerated_features, Apache-2.0) kullanıldı; bu projede yeniden eğitilmedi.
Harita dosyası kayıpsız sıkıştırılmıştır (`np.savez_compressed`; içerik ilk çıkarılanla bit bit aynı, sha256 ile doğrulandı).
