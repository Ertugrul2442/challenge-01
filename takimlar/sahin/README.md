# Şahin: GNSS'siz Görsel Konum

Aşağı bakan kameranın görüntüsünü kartta saklı hava fotoğrafı haritasıyla eşleştirip, uydu konum sinyali (GNSS) olmadan İHA'nın haritadaki yerini metre düzeyinde bulan, tamamen T3 Gemstone O1 üzerinde çalışan sistem.

## Problem ve kullanım senaryosu

İHA'lar konumlarını çoğunlukla GNSS (GPS vb.) ile bulur. GNSS sinyali karıştırılabilir (jamming), aldatılabilir (spoofing) ya da vadide, bina arasında zayıflayabilir; bu durumda İHA yerini kaybeder. Bu proje, İHA'nın altındaki araziyi kamerayla görüp önceden yüklenmiş ortofoto haritayla karşılaştırarak konumunu bağımsız olarak bulur.

İşin kart üzerinde (uçta) yapılması zorunludur: uçuş sırasında internet bağlantısı yoktur ya da güvenilmezdir, konum her an gerekir (gecikme kabul edilmez) ve görüntüyü dışarı göndermek hem bant genişliği hem gizlilik açısından uygun değildir. O1 kartı uçuş kartı sınıfında, hızlandırıcılı (2×2 TOPS) ve kart üstünde yön (IMU) ve irtifa (barometre) sensörleri bulunan bir karttır; yöntem bu sensörlerden gelen kaba yön ve yükseklik bilgisini kullanır.

Sistem yalnızca konum kestirimi (seyrüsefer) yapar; hedef tespiti, hedefleme ya da zarar verme amacı taşımaz.

## Donanım düzeneği

- **Kart:** T3 Gemstone O1 (TI AM67A).
- **Kamera:** [seçilecek; belgede kaplaması bulunan IMX219 (MIPI CSI)] aşağı bakacak şekilde.
- **Kart üstü sensörler:** ICM-20948 IMU (yön), LPS22DF barometre (irtifa → görüntünün yerdeki genişliği).
- **Harita:** SWISSIMAGE ortofotosu, 2×2 km, 0,5 m/piksel; haritanın noktaları bilgisayarda bir kez çıkarılıp karta dosya olarak yüklenir.

![Düzenek](docs/duzenek.jpg)

## Kurulum ve çalıştırma

Referans ortam: T3 Gemstone OS Minimal v2026.1 (Ubuntu 22.04) + t3-gem-o1-edgeai 11.0.

Kurulum tamamlandıktan sonra uygulama internet bağlantısı olmadan çalışmalıdır.

```bash
# Kurulum (requirements.txt, apt.txt, varsa model dosyalarının indirilmesi ve kurulum.sh)
[komutlar]

# Uygulamayı çalıştırma
[komut]

# test-seti/ ile değerlendirme (repo kök dizininden; degerlendir.sh'ı çalıştırır)
sudo python3 olcum/calistir.py --takim sahin
```

## Model

- **Mimari:** XFeat (öğrenilmiş nokta bulucu ve tanımlayıcı), giriş 1×1×1024×1024 gri görüntü. Çıktılar: her 8×8 hücre için 64 boyutlu tanım, nokta olasılıkları (65 kanal) ve güvenilirlik haritası.
- **Model biçimi:** ONNX → TIDL (8 bit) derlenmiş çıktı.
- **Model dosyaları:** [`model/` altında]
- **Görev türü:** Görsel konum kestirimi (regresyon: haritadaki x, y konumu, metre).
- **Başarım metriği ve gerekçesi:** **10 m içinde bulma oranı** (%). Bir İHA için önemli olan konumun ne kadar sıklıkla güvenilir doğrulukta bulunduğudur. Ek metrik olarak **"yanlış ama emin" oranı** (sistemin kabul ettiği ama 20 m'den fazla hatalı sonuçlar) ve medyan hata raporlanır: seyrüsefer için yanlış bir konumu güvenle vermek, "bilmiyorum" demekten çok daha tehlikelidir.
- **Eğitim verisi:** [hazır ağırlıklar ya da ince ayar]
- **Test verisi:** SWISSIMAGE'ın 2018 ve 2024 yıllarına ait görüntülerinden üretilmiş 640×480 kamera kareleri; harita ise 2021 yılı. Kareler rastgele konum, yön ve yükseklikte, hafif eğiklik, gürültü ve JPEG sıkıştırmasıyla üretildi; yön ±10°, yükseklik (yer izi) ±%10, önceki konum ±75 m hatalı verilir. Yıllar farklı olduğu için mevsim, bitki örtüsü, inşaat ve gölge değişiklikleri gerçektir.
- **Eğitim süreci:** [ ]
- **Hızlandırıcıya derleme:** edgeai-tidl-tools 11_00_06_00, `c7x_firmware_version=11_00_00_00`, 8 bit, 16 kalibrasyon karesi (harita yılından; test yıllarından değil). Ağ TIDL'e uygun hale getirildi: girişteki örnek normalizasyonu CPU'ya alındı, 4×4 ortalama havuzlama iki adet 2×2'ye, `unfold` işlemi `pixel_unshuffle`'a çevrildi; dönüşümün sonucu değiştirmediği ölçüldü (en büyük fark ≤ 5·10⁻⁵).
- **Hızlandırıcıda / CPU'da çalışan kısım:** Ağın 61 düğümünün tamamı tek alt çizge olarak hızlandırıcıda (C7x). CPU'da: görüntünün yön ve ölçeğe göre döndürülmesi, normalizasyon, nokta seçimi (softmax, yerel tepe bastırma, tanım örnekleme), haritayla eşleştirme (karşılıklı en yakın komşu), geometrik oylama (MAGSAC++ homografi) ve güven denetimi.
- **Hazır model kullanıldıysa:** XFeat ağırlıkları (verlab/accelerated_features, Apache-2.0).

## Sonuçlar

[`olcum/calistir.py` ile `test-seti/` üzerinde elde edilen sonuçlar (`sonuc.json`).]

| | Değer |
|---|---|
| 10 m içinde bulma oranı | |
| FPS | |
| Gecikme ortalama / p95 (ms) | |

[Varsa hızlandırıcılı ve yalnız CPU çalışmanın karşılaştırması: hız kazanımı, doğruluk farkı ve nedenleri.]

## Demo videosu

[YouTube bağlantısı]

## Bu yarışmadaki katkı

Proje bu yarışma için geliştirilmiştir.

## Kullanılan yapay zekâ araçları

Claude Code (Anthropic): şartname ve forum incelemesi, deney düzeneğinin ve kart kodunun yazılması, ölçümlerin yürütülmesi.

## Takım ve lisans

- **Takım:** Şahin
- **Takım Kaptanı:** Ertugrul2442
- **Üyeler:** Ertugrul2442
- **Danışman:** yok
- **Lisans:** Bu repodaki çalışmalar referans repodaki lisans koşullarına tabidir; [LICENSE](LICENSE) dosyasına bakın.
- **Üçüncü taraf model, veri seti ve kütüphaneler:**
  - XFeat, verlab/accelerated_features — Apache-2.0
  - SWISSIMAGE ortofotoları — © swisstopo, açık veri (kaynak belirtilerek serbest kullanım)
  - ONNX Runtime (MIT), OpenCV (Apache-2.0), NumPy (BSD-3-Clause)
  - TI edgeai-tidl-tools 11_00_06_00 — yalnız derleme için kullanıldı, repoda dağıtılmaz
