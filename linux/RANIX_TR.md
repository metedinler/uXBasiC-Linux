# uXBasic geliyor

Ranix 0.9.3 üzerinde ilk uXBasic uyumluluk testleri geçti. QEMU içinde önyüklenen Ranix, Linux x86-64 ortamında derlenen uXBasic'i ve ürettiği örnekleri çalıştırdı.

- AST ve MIR yorumlayıcıları aynı programı çalıştırdı.
- On iki ELF örneği geçti. Örnekler arasında altı argümanlı çağrı, BYREF ile aynı değişkene birden fazla başvuru, faktöriyel ve Fibonacci var.
- Paylaşımlı kütüphane testi libuxclz.so üzerinden 42 değerini döndürdü.

## Tekrar denemek için

[Derleme yönergesini](README.md) izleyerek Linux derleyicisini ve kitaplıkları oluşturun. Ranix 0.9.3 çekirdeğini ayrıca derleyin. Depo kökünde aşağıdaki komutları çalıştırın.

```sh
linux/test_elf64.sh
linux/test_ranix.sh /path/to/ranix.elf
```

[Betik](test_ranix.sh) geçici bir dosya sistemi oluşturur. QEMU seri çıktısının sonunda `UXB_RANIX_OK` aranır. Ayrıntılı kayıt `linux/out/ranix.log` dosyasındadır.

Derleyicinin Ranix içinde kaynak koddan kurulumu ve gerçek donanım üzerinde çalışması henüz doğrulanmadı. Ranix kaynak ağacında değişiklik gerekmiyor.

[Ranix projesi](https://github.com/RasifoX/ranix) · [uXBasic Linux](https://github.com/metedinler/uXBasiC-Linux)
