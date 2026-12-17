# uXBasic geliyor

Ranix 0.9.3 üzerinde ilk uXBasic uyumluluk testleri geçti. QEMU içinde önyüklenen Ranix, Linux x86-64 ortamında derlenen uXBasic'i ve ürettiği örnekleri çalıştırdı.

- AST ve MIR yorumlayıcıları aynı programı çalıştırdı.
- On iki temel ELF örneği geçti. Örnekler arasında altı argümanlı çağrı, BYREF ile aynı değişkene birden fazla başvuru, faktöriyel ve Fibonacci var.
- Paylaşımlı kütüphane testi libuxclz.so üzerinden 42 değerini döndürdü.

## REF denetimleri

Betik tests/iterators/expected/array_parity.list içinden inline_ref_
ile başlayan örnekleri seçer. Linux üzerinde üretilen ELF dosyasıyla
Ranix içinde çalışan AST ve MIR yorumlayıcıları aynı beklenen çıktıyı
kullanır. Böylece bir motordaki yanlış sonuç diğerine referans olmaz.

Bu grupta değişken alt sınırlar, üç boyutlu diziler, koşullu bağlama,
döngüde sahip değiştirme, STRING alanları ve kopyalanan başvurular
denetlenir. Her örneğin üç sonucu seri çıkışta ayrı satırlarda görünür.
QEMU süre sınırı varsayılan olarak 180 saniyedir. Daha yavaş bir
makinede UXB_RANIX_TIMEOUT değişkeniyle artırılabilir.

## Tekrar denemek için

[Derleme yönergesini](README.md) izleyerek Linux derleyicisini ve kitaplıkları oluşturun. Ranix 0.9.3 çekirdeğini ayrıca derleyin. Depo kökünde aşağıdaki komutları çalıştırın.

```sh
linux/test_elf64.sh
linux/test_ranix.sh /path/to/ranix.elf
```

[Betik](test_ranix.sh) geçici bir dosya sistemi oluşturur. QEMU seri çıktısının sonunda `UXB_RANIX_OK` aranır. Ayrıntılı kayıt `linux/out/ranix.log` dosyasındadır.

Derleyicinin Ranix içinde kaynak koddan kurulumu ve gerçek donanım üzerinde çalışması henüz doğrulanmadı. Ranix kaynak ağacında değişiklik gerekmiyor.

[Ranix projesi](https://github.com/RasifoX/ranix) · [uXBasic Linux](https://github.com/metedinler/uXBasiC-Linux)
