# Şahin: GNSS'siz Görsel Konum

Aşağı bakan kameranın görüntüsünü kartta saklı hava fotoğrafı haritasıyla eşleştirip, uydu konum sinyali (GNSS) olmadan İHA'nın haritadaki yerini metre düzeyinde bulan, tamamen T3 Gemstone O1 üzerinde çalışan sistem.

## Problem ve kullanım senaryosu

İHA'lar konumlarını çoğunlukla GNSS (GPS vb.) ile bulur. GNSS sinyali karıştırılabilir (jamming), aldatılabilir (spoofing) ya da vadide, bina arasında zayıflayabilir; bu durumda İHA yerini kaybeder. Bu proje, İHA'nın altındaki araziyi kamerayla görüp önceden yüklenmiş ortofoto haritayla karşılaştırarak konumunu bağımsız olarak bulur.

İşin kart üzerinde (uçta) yapılması zorunludur: uçuş sırasında internet bağlantısı yoktur ya da güvenilmezdir, konum her an gerekir (gecikme kabul edilmez) ve görüntüyü dışarı göndermek hem bant genişliği hem gizlilik açısından uygun değildir. O1 kartı uçuş kartı sınıfında, hızlandırıcılı (2×2 TOPS) ve kart üstünde yön (IMU) ve irtifa (barometre) sensörleri bulunan bir karttır; yöntem bu sensörlerden gelen kaba yön ve yükseklik bilgisini kullanır.

Sistem yalnızca konum kestirimi (seyrüsefer) yapar; hedef tespiti, hedefleme ya da zarar verme amacı taşımaz.

## Donanım düzeneği

- **Kart:** T3 Gemstone O1 (TI AM67A).
- **Kamera:** aşağı bakan kamera (canlı demo düzeneği için). `test-seti/` ile değerlendirme kamera gerektirmez.
- **Kart üstü sensörler:** ICM-20948 IMU (yön), LPS22DF barometre (irtifa → görüntünün yerdeki genişliği).
- **Harita:** SWISSIMAGE ortofotosu, 2×2 km, 0,5 m/piksel; haritanın noktaları bilgisayarda bir kez çıkarılıp karta dosya olarak yüklenir.

## Kurulum ve çalıştırma

Referans ortam: T3 Gemstone OS Minimal v2026.1 (Ubuntu 22.04) + t3-gem-o1-edgeai 11.0.

Kurulum tamamlandıktan sonra uygulama internet bağlantısı olmadan çalışmalıdır.

```bash
# Kurulum: yalnız OpenCV kurulur. numpy ve onnxruntime (TIDL sağlayıcılı) referans ortamda hazırdır ve bilerek
# değiştirilmez. Model, derlenmiş hızlandırıcı dosyaları ve harita noktaları model/ altında, indirme gerekmez.
pip install -r requirements.txt

# Uygulamayı çalıştırma (kartta, takım klasöründe; hızlandırıcı için root + Edge AI ortamı gerekir)
sudo su
source /opt/t3-edgeai-env
python3 src/konum.py --test-seti test-seti --cikti /tmp/sahin      # -> /tmp/sahin/tahminler.csv
python3 src/puanla.py --test-seti test-seti --cikti /tmp/sahin     # -> /tmp/sahin/sonuc.json

# test-seti/ ile değerlendirme (repo kök dizininden; degerlendir.sh'ı çalıştırır)
sudo python3 olcum/calistir.py --takim sahin

# Canlı masa demosu (kartta, aşağı bakan kamera; ekran tarayıcıda http://<kart-adresi>:8080/)
python3 src/demo.py --kaynak /dev/video2 --yer-izi 350 --goster web:8080 --kayit /tmp/demo
```

## Model

- **Mimari:** XFeat (öğrenilmiş nokta bulucu ve tanımlayıcı), giriş 1×1×1024×1024 gri görüntü. Çıktılar: her 8×8 hücre için 64 boyutlu tanım, nokta olasılıkları (65 kanal) ve güvenilirlik haritası.
- **Model biçimi:** ONNX → TIDL (8 bit) derlenmiş çıktı.
- **Model dosyaları:** `model/xfeat_1024.onnx` (ağ, 2,7 MB), `model/tidl_xfeat_1024/` (hızlandırıcı için derlenmiş ağ, 2,3 MB),
  `model/harita_2021_0.5m.npz` (haritanın bilgisayarda bir kez çıkarılmış 383 443 noktası ve 64 sayılık tanımları, 47,7 MB, kayıpsız sıkıştırılmış).
- **Görev türü:** Görsel konum kestirimi (regresyon: haritadaki x, y konumu, metre).
- **Başarım metriği ve gerekçesi:** **10 m içinde bulma oranı** (%). Bir İHA için önemli olan konumun ne kadar sıklıkla güvenilir doğrulukta bulunduğudur. Ek metrik olarak **"yanlış ama emin" oranı** (sistemin kabul ettiği ama 20 m'den fazla hatalı sonuçlar) ve medyan hata raporlanır: seyrüsefer için yanlış bir konumu güvenle vermek, "bilmiyorum" demekten çok daha tehlikelidir.
- **Eğitim verisi:** Bu projede ağ yeniden eğitilmedi. XFeat'in yayımlanmış ağırlıkları kullanıldı (yazarlarca MegaDepth ve COCO
  görüntülerinden üretilmiş sentetik çiftlerle eğitilmiş; bu bölgeyle ilişkisi yok).
- **Test verisi:** SWISSIMAGE'ın 2018 ve 2024 yıllarına ait görüntülerinden üretilmiş 640×480 kamera kareleri; harita ise 2021 yılı. Kareler rastgele konum, yön ve yükseklikte, hafif eğiklik, gürültü ve JPEG sıkıştırmasıyla üretildi; yön ±10°, yükseklik (yer izi) ±%10, önceki konum ±75 m hatalı verilir. Yıllar farklı olduğu için mevsim, bitki örtüsü, inşaat ve gölge değişiklikleri gerçektir.
- **Eğitim süreci:** Eğitim yok. Hazırlık adımları (harita indirme, ONNX'e çevirme, TIDL derlemesi, harita noktalarının çıkarılması,
  test karelerinin üretilmesi) `training/` altındaki betiklerle geliştirme bilgisayarında yapıldı; ayrıntı [training/README.md](training/README.md).
- **Hızlandırıcıya derleme:** edgeai-tidl-tools 11_00_06_00, `c7x_firmware_version=11_00_00_00`, 8 bit, 16 kalibrasyon karesi (harita yılından; test yıllarından değil). Ağ TIDL'e uygun hale getirildi: girişteki örnek normalizasyonu CPU'ya alındı, 4×4 ortalama havuzlama iki adet 2×2'ye, `unfold` işlemi `pixel_unshuffle`'a çevrildi; dönüşümün sonucu değiştirmediği ölçüldü (en büyük fark ≤ 5·10⁻⁵).
- **Hızlandırıcıda / CPU'da çalışan kısım:** Ağın 61 düğümünün tamamı tek alt çizge olarak hızlandırıcıda (C7x). CPU'da (numpy + OpenCV,
  torch yok): görüntünün pusulaya göre kuzey-yukarı döndürülmesi ve barometreye göre harita ölçeğine getirilmesi, normalizasyon, nokta seçimi
  (softmax, yerel tepe bastırma, tanım örnekleme; PyTorch sürümüyle 4096 noktanın %100'ü aynı), haritayla eşleştirme (karşılıklı en yakın
  komşu), geometrik oylama ve güven denetimi (en az 60 birbirini doğrulayan eş).
- **İki aşamalı oylama:** Kare kuzey-yukarı ve harita ölçeğinde olduğu için kare ile harita arasındaki dönüşüm, kaydırma ile küçük bir
  dönme ve ölçek farkından (benzerlik dönüşümü) ve biraz eğiklikten oluşur. Önce 2 eşten kurulan benzerlik dönüşümü RANSAC ile aranır
  (32 piksel eşik, kamera eğikliğinin kare kenarında yaptığı sapmayı kapsar), sonra yalnız onu destekleyen eşlerden MAGSAC++ ile homografi
  kurulur ve oylar tüm eşler üzerinde 4 piksel eşikle sayılır. Gerekçe: doğru eşlerin oranı %5 civarındayken 4 eşlik rastgele bir örneğin
  tamamen doğru olma olasılığı ~6·10⁻⁶, 2 eşlik örneğin ~2,5·10⁻³'tür; doğrudan homografi aramak 5000 denemede doğru yeri kaçırabiliyordu
  (bağımsız doğrulama karelerinde ölçüldü; aşağıda "Sonuçlar").
- **Sensör destekli ön eleme:** Kare kuzey-yukarı ve harita ölçeğinde olduğu için her kare noktasının haritada nereye düşmesi gerektiği önceki
  konumdan bellidir. Her nokta yalnız bu beklenen yerin çevresindeki harita noktalarıyla karşılaştırılır. Yarıçap sensör hatalarından hesaplanır:
  önceki konum hatası (75 m) + pusula (±10°) ve ölçek (±%10) hatasının karenin en uzak noktasını kaydırdığı mesafe + eğiklik (30 m) ve
  güvenlik (25 m) payı → kare başına ≈ 160–200 m. İsteğe bağlı yedek (`--yedek acik`): bu yarıçapla bulunamazsa 1 km'lik pencerenin
  tamamıyla yeniden denenir. Değerlendirmede kapalıdır: iki aşamalı oylamayla 500 doğrulama karesinde (önceki konumu 150 m hatalı
  kareler dahil) hiç ek kare bulmadı, işlemcide en pahalı adımdır. Konum uzun süre bulunamayıp önceki konum bayatladığında açılır.
- **Hazır model kullanıldıysa:** XFeat ağırlıkları (verlab/accelerated_features, Apache-2.0).

## Sonuçlar

> **Kartta ölçüldü (17.12.2026):** T3 Gemstone O1, Minimal v2026.1 + Edge AI 11.0, `degerlendir.sh` (ağ hızlandırıcıda, TIDL 8 bit).
> Kartın sonucu, geliştirme bilgisayarındaki TIDL taklidiyle 300 karenin 300'ünde birebir aynı çıktı.

| | Değer |
|---|---|
| 10 m içinde bulma oranı | **%77,3** (300 kare, kartta) |
| "Yanlış ama emin" oranı | **%0** (kabul edilen hiçbir sonuç 20 m'den fazla hatalı değil) |
| Medyan hata (bulunan karelerde) | 1,43 m |
| Toplam süre (300 kare) | 568 sn (4 çekirdekte 4 kare aynı anda → saniyede ~0,53 kare) |
| FPS (tek kare, `sonuc.json`) | 0,136 |
| Gecikme ortalama / p95 (ms) | 7337 / 9938 (bir karenin süresi; çoğu eşleştirme adımı, işlemcide) |

**Yöntemin adım adım katkısı** (test-seti, 300 kare, tam hassas ağ, eşik 60 oy):

| Yöntem | 10 m içinde | Yanlış ama emin | Medyan hata |
|---|---|---|---|
| 1 km pencerenin tamamıyla eşleştirme + doğrudan homografi | %58,0 | %0,3 | 1,47 m |
| + sensör destekli ön eleme | %71,3 | %0 | 1,46 m |
| + iki aşamalı oylama (son hâl) | **%80,3** | **%0** | 1,41 m |

Yöntem kararları test setine bakılmadan, ayrı tohumla üretilmiş doğrulama (300 kare) ve sensör hatalarının varsayılanın iki katı
olduğu zor şart setlerinde (200 kare: önceki konum ±150 m; pusula ±20° ve ölçek ±%20) verildi; ayrıntı [training/README.md](training/README.md).
İki aşamalı oylama bu setlerde de bulma oranını artırdı (%66,0 → %74,0 ve %67,5 → %73,0) ve "yanlış ama emin" sonucu sıfırladı.

**Hızlandırıcı (8 bit) ve tam hassas karşılaştırması:** 8 bit ağ ile 10 m içinde bulma %77,3, tam hassas (float32) ağ ile %80,3;
"yanlış ama emin" ikisinde de %0, medyan hata 1,43 / 1,41 m. Farkın nedeni ölçüldü: 8 bitte değişen 11 karenin 10'u tam hassasta
61–80 oyla eşiğin hemen üstündeydi. 8 bitin yuvarlaması tanımları biraz bozuyor (640×640 girişte 12 karede tam hassasla kosinüs
benzerliği medyan 0,9965); bu karelerin 9'unda birbirini doğrulayan eş sayısı eşiğin altına indi ve sistem yanlış bir konum vermek
yerine "bulunamadı" dedi, 1'inde hata 1,7 m'den 11,7 m'ye çıktı. Ters yönde 1 kare (14,2 m → 2,3 m) 10 m içine girdi. Hız karşılaştırması
(hızlandırıcı ve yalnız CPU) kartta ölçülecek; bilgisayarda yalnız CPU ile kare başına medyan 368 ms (ağ 107 ms, son işlem 59 ms,
eşleştirme 169 ms, oylama 3 ms).

**Eşleştirmeyi hızlandırıcıya taşıma denendi, kullanılmadı (kartta ölçüldü):** kartta bir karenin süresinin çoğu eşleştirme
(işlemcide ~3,1 sn). Tarif çarpımı + karşılıklı en iyi eş, iki değişken girişli MatMul + ArgMax modeli olarak derlendi
(`training/esle_tidl_deneme.py`). Bulgular: (1) bütün düğümler hızlandırıcıya gidiyor, ama ArgMax yalnız kanal ekseninde çalıştığı için
tablo döndürülmeden, yayınlı MatMul ile kurulmalı (Transpose reddedildi); (2) 8 bit çıkışta en iyinin yeri 255'te taşıyor
(256'ya bölümünden kalan %100 doğru), çıkışı 16 bit derleyince taklitte karşılıklı en iyi eşler numpy ile birebir aynı; (3) **kartta**
64×256'lık blok çalışıyor ama hızlandırıcı 2,04 ms, numpy 0,48 ms (veri gidip gelme bedeli işten büyük); 64×2048'lik blok ise kartta
ilk çalıştırmada takıldı (8 ve 16 bitte; bilgisayardaki taklitte çalışıyor). Kazanç olmadığı için eşleştirme işlemcide kaldı.

## Demo videosu

[YouTube bağlantısı]

**Düzenek:** Haritanın SWISSIMAGE **2024** görüntüsü 1:2500 ölçekle A3 kâğıda basılır (`training/demo_harita_bas.py`); kartta saklı harita
**2021** yılına aittir, yani kart kâğıttaki görüntüyü daha önce hiç görmemiştir. Aşağı bakan kamera kâğıdın üstünde elle gezdirilir.
`src/demo.py` her kareyi değerlendirmedeki hattın aynısıyla (`src/konum.py`) kartta konumlar ve ekrana canlı çizer: solda kamera, sağda
kartın haritası üstünde iz, son konum ve karenin yer izi. Oylar 60'ın altındaysa konum uydurmaz, "bilmiyorum" der.

**Gerçek uçuştan farkları:** Masada kartın pusulası kâğıdın kuzeyini bilemez; bu yüzden yön, bir önceki kabul edilen karenin görüntüden
bulunan yönünden alınır (başta kamera kâğıdın üst kenarına bakar). Yükseklik elle yaklaşık sabit tutulur ve bulunan ölçekten güncellenir.
GPS olmadığı için "önceki konum" programın kendi son bulduğu konumdur; bulamadıkça belirsizlik zamanla büyür, sınırı aşınca basılı alanın
tamamında yeniden arar (ilk kare de böyle başlar).

**Bilgisayarda prova (taklit, gerçek kamera değil):** `training/demo_simule.py` 120 karelik bir el uçuşu üretir (baskı soluklaşması, masa,
lamba ışığı, eğiklik, bulanıklık; rota kâğıttan çıkıp geri döner). 8 bit hızlandırıcı taklidiyle: kâğıdın üstündeki 93 karenin 88'i
10 m içinde (medyan hata 1,2 m), kâğıdın tamamen dışındaki 9 karenin hiçbirinde konum verilmedi, "yanlış ama emin" 0. Gerçek kâğıt ve
kamerayla sonuç bundan kötü olabilir (parlama, renk, odak); asıl sonuç videodaki canlı çekimdir.

## Bu yarışmadaki katkı

Proje bu yarışma için geliştirilmiştir (Aralık 2026). Hazır olarak yalnız XFeat ağının ağırlıkları ve SWISSIMAGE ortofotoları kullanıldı.
Bu yarışmada yapılanlar: XFeat'in TIDL hızlandırıcısına uyarlanması (desteklenmeyen işlemlerin eşdeğerleriyle değiştirilmesi, eşdeğerliğin ölçülmesi,
8 bit derleme ve doğruluk kaybının uçtan uca ölçülmesi); torch'suz numpy son işlem hattı; harita noktalarının önceden çıkarılıp kartta saklanması;
kartın pusula/barometre bilgisini kullanan kuzey-yukarı hazırlık, sensör destekli ön eleme ve iki aşamalı oylama; "yanlış ama emin"
sonuçları önleyen güven eşiği; son işlemin sonucu bit bit aynı kalacak şekilde hızlandırılması (yerel tepe bastırma ~6 kat);
farklı yılların ortofotolarıyla gerçek değişim içeren test düzeneği.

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
