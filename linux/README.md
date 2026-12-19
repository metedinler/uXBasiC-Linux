# uXBasic • Linux x86-64 ve Ranix

[uXBasic geliyor — Ranix 0.9.3 uyumluluk sonuçları](RANIX_TR.md)

Ortak kaynak sürümü [UxBasic_Full 734abb8e](https://github.com/metedinler/UxBasic_Full/tree/734abb8e). Linux giriş noktaları src/main.bas ve src/main_program_entry.fbs içinde. Windows hedefi ayrı tutulur.

## Derleme ve sınama

Depo kökünden çalıştırın. FreeBASIC 1.10.1, flock (util-linux), GCC, G++, binutils, Python 3, ncurses, libquadmath, libffi, MPFR, GMP, GLib 2 (libglib2.0-dev ve pkg-config), PCRE2 ve Zstandard geliştirme dosyaları gerekir. Derleyicinin kendisini oluşturmak için Clang 19 kullanıldı. FBC değişkeni çalıştırılabilir dosyayı, FBC_PREFIX kurulum dizinini, UXB_HOST_CC ise FreeBASIC ara çıktısını derleyecek aracı seçer.

```sh
linux/build_linux.sh
linux/build_libraries.sh
linux/test_numeric_ir.sh
linux/run_tests.sh
linux/test_elf64.sh
linux/run_uxb.sh run linux/tests/product.uxb --interpreter-backend MIR
linux/run_uxb.sh elf64 linux/tests/product.uxb -o /tmp/product
/tmp/product
```

Son komut 42 yazdırır. Günlükler ve ikililer linux/out altında bulunur. run_uxb.sh, derleyiciye LD_PRELOAD ile yol uyarlaması sağlar. kernel32 uyumluluk katmanı sınırlıdır. Windows dosya eşleme işlevlerinin tümünü kapsamaz.

## Kapsam

* Linux genel regresyon koşusunda 725 kontrol geçti. ELF testleri programları beklenen çıktı, AST ve MIR ile karşılaştırır. Kesirli sayı örneği açıkça reddedilir.
* mir_elf64.fbs sayısal MIR komutlarından System V x86-64 assembly üretir. GCC bunu PIE olarak bağlar. MAIN, işaretli tamsayı fonksiyonları, I32, I64, BOOL, yazdırılan metin sabitleri, temel aritmetik, karşılaştırma, dallanma ve döngüler desteklenir. F64 desteği aşağıdaki dönüşüm işlemleriyle sınırlıdır. MIR üzerinden C üretilmez.
* build_libraries.sh 21 paylaşımlı kütüphaneyi derleyip örnek çağrılarla sınar. Matris ve grafik için yerleşik uygulamalar kullanılır. Wasmtime sınanmadı.

## Ranix 0.9.3

Önce yukarıdaki derleme ve ELF testlerini tamamlayın. Linux makinesinde statik BusyBox, cpio, GRUB i386-pc, grub-mkrescue, xorriso ve qemu-system-x86_64 gerekir. [Ranix](https://github.com/RasifoX/ranix) x86-64 çekirdeğinin Multiboot2 ELF dosyasını verin.

```sh
linux/test_ranix.sh /path/to/build/ranix.elf
```

Betik geçici bir initramfs oluşturur. Derleyici, örnekler ve gereken Linux dinamik kitaplıkları bu imaja kopyalanır. QEMU ağsız TCG ile açılır. Konukta 12 temel ELF örneği ve 14 REF örneği çalıştırılır. REF örneklerinde ELF, AST ve MIR aynı beklenen çıktıyla karşılaştırılır. QEMU için varsayılan 180 saniye sınırı UXB_RANIX_TIMEOUT ile değiştirilebilir. UXCLZ çağrısı ve product.uxb için AST ile MIR çalıştırılır. Başarı işareti linux/out/ranix.log içinde UXB_RANIX_OK satırıdır. Bu test konukta kaynak koddan derlemeyi veya diğer kütüphaneleri kapsamaz.

## Aralık ek testleri

Depo kökünden iki yorumlayıcı için çalıştırın. Python betiği her çalışma için reports/xtestx_expected altında ayrı bir rapor yazar.

```sh
for mode in AST MIR; do
    python3 xtestx/_runners/run_xtestx_expected_tests.py --root . \
        --uxb "$PWD/linux/run_uxb.sh" --backend "$mode" --jobs 3
done
```

Bu manifest 142 girdi içerir. Negatif örneklerde çalıştırıcı sıfırdan farklı dönüş kodunu denetler. linux/test_numeric_ir.sh ayrıca tüm kayıtları, x64 FFI çağrı planını ve iki anlamsal denetim programını çalıştırır. x64 testi Windows için üretilen assembly metnini sınar.

libuxffi.so yerel libffi çağrı sözleşmesini kullanır. Eski uxffi.dll ve uxb_bigfp.dll adları, derleyicinin yükleme katmanında Linux kitaplıklarına eşlenir. FFI örnekleri için uxmath.dll adı libuxmath.so yoluna yönlendirilir. Diğer Windows DLL dosyalarının Linux üzerinde yüklenmesi desteklenmez. FFI metin dönüşü için /proc/self/maps okunabilmelidir. Kontrol betiği hem gerçek metin dönüşünü hem de kullanılan tanıtıcının bırakıldığını sınar.

### Linux sistem çağrıları

AST ve MIR için `libuxffi.so`, açık yol içermeyen DLL adlarında şu
uyumlu imzaları eşler. Windows kitaplığı yüklenmez.

| Kaynak | Linux karşılığı |
| --- | --- |
| kernel32.dll GetTickCount() | CLOCK_BOOTTIME, milisaniyenin düşük 32 biti |
| kernel32.dll GetCurrentProcessId() | getpid() |
| kernel32.dll Sleep(I32 veya U32) | nanosleep, milisaniye |
| msvcrt.dll abs(I32) | libc abs |
| user32.dll MessageBeep(I32 veya U32) | Terminal BEL, ses biçimi dikkate alınmaz |

Sleep için VOID veya 32 bit sonuç kabul edilir. Diğer işlevler 32 bit
sonuç döndürür. Bu uyarlama FFI izin kararını değiştirmez. Konsolun
uyarı sesi ayarlara bağlıdır. `bash linux/test_ffi_platform.sh`
desteklenen örnekleri ve desteklenmeyen imzaların reddini denetler.

## ELF64 tamsayı işlemleri

`linux/tests/integer_ops.uxb` işaretli tamsayı bölme, MOD, NOT, SHL ve SHR
işlemlerini sınar. Bölüm sıfıra doğru kesilir. Kalan, bölünenin işaretini
taşır. SHR işaret bitini korur. 64 bit kaydırma sayısının altı düşük biti
kullanılır. Sıfır bölen veya I64 alt sınırının -1'e bölünmesi durumunda
program standart hataya tanı yazar ve 1 ile çıkar. Aynı sınırda MOD -1
sonucu sıfırdır. `linux/test_elf64.sh` bu üç hata yolunda çıkış kodunu,
standart çıktıyı ve tanıyı ayrı ayrı denetler.


## System V fonksiyon çağrıları

ELF64 üreticisi kanonik MIR içindeki fonksiyon etiketlerini ve parametre
bildirimlerini okur. Her çağrı kendi yerel değişkenleri ve geçici değerleri
için 16 bayta hizalı bir yığın alanı kullanır. İlk altı I32 veya I64
parametresi değer veya adres olarak RDI, RSI, RDX, RCX, R8 ve R9 üzerinden aktarılır.
I32 veya I64 dönüş değeri RAX üzerinden alınır.

`linux/test_elf64.sh` faktöriyel, Fibonacci, aynı adlı yerel ve global
değişkenler, altı argüman ve çağrılan fonksiyonda sıfıra bölme örneklerini
denetler. SUB çağrıları ve işaretli tamsayı BYREF parametreleri desteklenir.
Yerel değişkenler ve parametreler aynı adlı global değişkenlere göre önceliklidir.
Yordamlar global I32, I64 ve BOOL değerlerine RIP göreli adreslerle erişir.
BYREF parametresi başka bir yordama BYREF olarak aktarılırsa ilk değişkenin
adresi korunur. System V AMD64 düzeninde tamsayı ve adresler için altı,
F32 ve F64 değerleri için sekiz ayrı yazmaç (XMM0–XMM7) kullanılır.
Bir grubun dolması diğerini etkilemez. Yazmaca sığmayanlar bildirim
sırasıyla yığında sekizer bayt yer kaplar. Hizalama dolgusu son argümandan sonra gelir.
MIR CALL kaydının ilk alanı çağrı hedefidir. İlk sekiz alan kayıt içinde, kalanlar
yalnızca gerektiğinde ayrılan dizide saklanır. tests/long_calls altında
17, 24, 33, 64 ve 100 argümanlı FUNCTION ve SUB çağrıları sınanır. GCC ile derlenen C
yordamlarıyla çağrılar her iki yönde de sınanır. Değer olarak I8/U8, I16/U16 ve U32 de
aktarılabilir. Metin sabitleri salt okunur adresleriyle iletilir.

Skaler STRING için atama, PRINT, LEN, iki metni + ile birleştirme ve altı
karşılaştırma işlemi desteklenir. LEN UTF-8 baytlarını sayar. Değer
parametresi çağrı başında kopyalanır. BYREF parametresi çağıranın metin
yuvasına erişir. Dönüş değeri bağımsız bir kopyadır. Yerel kopyalar ve
geçici değerler yordam çıkışında serbest bırakılır.
linux/run_uxb.sh gerektiğinde elf64_text_runtime.c dosyasını bağlar.
Skaler metinler sekiz baytlık uzunluk alanından sonra gelen baytlardan
oluşur. Gömülü sıfırlar uzunluğu değiştirmez. Bu iç gösterim C char*
ile doğrudan uyumlu değildir. Eski assembly çıktısını yeni çalışma
zamanıyla bağlamadan önce kaynaktan yeniden üretin.
CHR 0–255 aralığından tek bayt oluşturur. ASC ilk baytı okur ve boş
metni reddeder. LEFT, RIGHT ve MID bayt sayar. MID başlangıcı 1'dir.
STRING ve SPACE en çok 65535 bayt üretir. UCASE ve LCASE ASCII harflerini
dönüştürür. TRIM, LTRIM ve RTRIM yalnız 32 kodlu boşlukları kırpar.
Tek boyutlu STRING dizilerinde her hücre kendi metin kopyasını saklar.
REDIM PRESERVE iki aralığın ortak indekslerini korur. Dizi parametresi
çağıranın dizisini kullanır. STR tamsayıları ondalık metne çevirir.
linux/tests/check_text.sh GCC AddressSanitizer ve UndefinedBehaviorSanitizer
ile skaler örnekleri çalıştırır, PRINT çıktısını bayt bayt karşılaştırır
ve web hedeflerinin yerel çağrı tanılarını sınar.

`byref_forward.uxb` yerel bir değişkenin iki çağrıdan sonra güncellenmesini,
`byref_pair.uxb` iki ayrı adresi, `byref_alias.uxb` iki parametrenin aynı
adresi paylaşmasını denetler. ELF üreticisi BYREF için aynı türde bir
değişken veya desteklenen tek boyutlu sayısal dizinin bir elemanını bekler.
Dizi elemanının değeri çağrıdan önce kopyalanır. Yordam döndüğünde
kaydedilen indis güncel dizi sınırlarıyla denetlenir ve sonuç o elemana
yazılır. Dizi küçüldüyse ve indis artık geçersizse program hata verir.
Sayı sabitleri ve hesaplanmış geçici değerler bu hedefte
reddedilir. Ortak semantik denetim aynı ad ve
argüman sayısındaki tüm adayların BYREF gerektirdiği konumlarda sayısal,
metinsel ve mantıksal sabitler ile tekli ve ikili ifadeleri reddeder.
`linux/run_tests.sh tests/byref_contract` bu tanıyı ve bileşik sol değerlerin
geri yazılmasını AST, MIR ve JS üzerinde sınar.

### Windows EVENT örneklerini Linux üzerinde sınama

`linux/test_event_win64.sh /mutlak/yol/runtime` aynı dizindeki
`uxb_runtime.dll` ve `libuxb_runtime.a` ile çalışır. Linux derleyicisi
beş örneği hem AST-x64 hem MIR-x64 ile üretir. NASM ve MinGW-w64
ile bağlanan her EXE Wine altında çalışır. Çıktı, satır sonundaki
CR temizlendikten sonra beklenen dosyayla karşılaştırılır.

Araç yolları için `NASM`, `CCWIN`, `WINE` ve derleyici için `UXB`
değişkenlerine mutlak yol verilebilir. Varsayılan araçlar `nasm`,
`x86_64-w64-mingw32-gcc` ve `wine` olarak seçilir. Bu testin Windows
çalışma zamanı girdileri Linux ELF dağıtımına dahil değildir.

Dizi sınırları için aynı komutu ikinci argüman olarak `--bounds` ile
çalıştırın. Sekiz örnek iki x64 yolunda sınanır. Kapsamda parametre
aktarımı, REDIM, ayrılmamış dizi ve sabit çok boyutlu diziler bulunur.

## Linux görev çalışma zamanı

`linux/build_runtime.sh` libuxb_runtime.so üretir. 11 ayrı süreçte ABI ve
çıktı denetimi yapıp runtime_calls.json yazar. Ayrıca PIPE ile 256
yuva testini çalıştırır. `linux/build_libraries.sh` aynı adımı içerir.
`linux/run_uxb.sh` kitaplığı linux/out/lib altında aramayı sağlar.
`linux/test_slot_contract.sh` ile kayıt değiştirme, tanı ve tek yürütme
kontrol edilir. `python3 linux/test_slot_ids.py` tüm numaraları tarar.
Eşzamanlı SHELL için libuxb_runtime.so ve /bin/sh kullanılır. Kitaplığı
derleyiciyle birlikte güncelleyin. TIMEOUT milisaniyedir ve süre dolunca
CODEVAR 124 alır. Yorumlayıcılarda ve ELF64 üzerinde her kanal en çok 65535 bayt metin döndürür.
Doğrulama için depo kökünde
`python3 tests/shell_linux/check.py linux/run_uxb.sh` çalıştırın.

NOWAIT için de güncel libuxb_runtime.so kullanılır. Göreli dosya yolları
RUNPATH dizininde açılır. CODEVAR yalnızca başlatma durumudur. Windows x64
karşılaştırması için Wine, NASM ve MinGW ile
`linux/test_shell_win64.sh /mutlak/yol/runtime` çalıştırın. Bu dizinde
uxb_runtime.dll ve libuxb_runtime.a bulunmalıdır.

### BIGI, BIGF, BIGD ve BALL için Windows x64 doğrulaması

Linux üzerinde MinGW-w64 ile aynı mimariye ait GMP ve MPFR geliştirme paketlerini kullanın.
Aşağıdaki örnekte MINGW_PREFIX altında include, lib ve bin dizinleri, RUNTIME altında
uxb_runtime.dll ve libuxb_runtime.a bulunur. Komutları depo kökünden çalıştırın.

```bash
out=$(mktemp -d)
x86_64-w64-mingw32-gcc -O2 -shared -DUXB_HAVE_GMP -I"$MINGW_PREFIX/include" \
  runtime_ext/bigfp/{uxb_bigfp_mpfr,uxb_bigi_gmp,uxb_biginit_bridge_adim44}.c \
  -L"$MINGW_PREFIX/lib" -lmpfr -lgmp -static-libgcc \
  -Wl,--out-implib,"$out/libuxb_bigfp.a" -o "$out/uxb_bigfp.dll"
cp "$MINGW_PREFIX/bin"/lib{mpfr,gmp}-*.dll "$out/"
cp "$(x86_64-w64-mingw32-gcc -print-file-name=libgcc_s_seh-1.dll)" "$out/"
cp "$(x86_64-w64-mingw32-gcc -print-file-name=libwinpthread-1.dll)" "$out/"
linux/test_big_win64.sh "$RUNTIME" "$out"
```

Bu koşu önce C arayüzünü denetler. Ardından tests/big_dispatch, tests/big_precision ve tests/big_lifetime altındaki 14 geçerli
programı AST ve MIR üzerinden üretir, NASM ve MinGW ile derler, Wine altında çalıştırır
ve çıktıları cases.json ile karşılaştırır. CCWIN, NASM ve WINE ile araç yolları seçilebilir.

### Büyük sayıların yorumlayıcılardaki yaşam süresi

Her komut yeni bir süreçte çalışır. Tepe RSS birimi KiB olup derlemeyi de kapsar.
Döngüde 100. adımda saklanan değer ve son değer ayrıca denetlenir.

```bash
for engine in AST MIR; do
    for kind in BIGI BIGF BIGD; do
        python3 linux/test_big_lifetime.py "$engine" 10000 --kind "$kind"
        python3 linux/test_big_lifetime.py "$engine" 100000 --kind "$kind"
    done
done
```

Basit skaler programlarda AST yorumlayıcısı FOR adımında, MIR yorumlayıcısı
geriye atlamalarda erişilen tutamaçları korur. Tarama 256 kayıtta başlar.
128 yuva sınırının aşılması veya desteklenmeyen komutlar görülmesi durumunda
kapanışta temizleme davranışı korunur.

## ELF64 görevleri ve EVENT yuvaları

TRIGGER, MIR tarafından çözülen EVENT, PIPE, THREAD veya PARALEL yordamını
eşzamanlı olarak çağırır. PIPE sonuçları TASKOUT üzerinden okunur. Bu yol
ayrı bir işletim sistemi iş parçacığı oluşturmaz. SPAWN ve TASKGROUP için
eşzamanlı çalışma garantisi vermez.

Her EVENT yordamının bağımsız bir etkinlik baytı vardır. Ortak MIR aynı
EVENT'e birden fazla kayıt bağlandığında ayrı yordamları üretir. ON ve OFF
bu baytı değiştirir. OFF kaydı korur. Aynı numaranın yeniden atanması ve
eski adın geçersizleşmesi semantik çözümlemede gerçekleşir.

`python3 linux/test_slot_ids.py` komutu 0–255 aralığını önce farklı EVENT
hedefleriyle, sonra tek bir EVENT'e bağlı 256 yuvayla sınar. İkinci denemede
çift numaralar açık başlar, bütün durumlar tersine çevrilir ve tek numaralar
çalışır. AST, MIR ve derlenen ELF64 programının çıktıları beklenen sırayla
karşılaştırılır.

## ELF64 dönüşümleri ve GLib çağrıları

Üretici MAIN ve EVENT girişlerinden doğrudan çağrılan yordamları izler.
Kullanılmayan bir bildirimde dizi parametresi bulunması artık bu programın
derlenmesini engellemez. Tek boyutlu I8, U8, I16, U16, I32, U32, I64, U64, F32 ve F64 dizileri aynı türdeki dizi parametrelerine adresle
aktarılır. LEN eleman sayısını döndürür. LBOUND ve UBOUND geçerli sınırları
okur. DIM a(), değişken sınırlar ve REDIM desteklenir. REDIM PRESERVE
eski ve yeni indis aralıklarının kesişimini korur. Yeni elemanlar sıfırdır.
Geçersiz aralık veya sınır dışı erişim stderr çıktısı ve çıkış kodu 1 üretir.

Sabit sınırlı çok boyutlu sayısal dizilerde her indis kendi boyutunda
denetlenir. Bitişik satır bellekte geçerli olsa bile satır sonunu aşan
bir indis hata verir. Örnekler tests/elf_arrays/README.md içindedir.

linux/run_uxb.sh dizi kullanan ELF64 programlarına elf64_array_runtime.c
dosyasını bağlar. Ayrı bir paylaşımlı kütüphane gerekmez. Elemanlar
calloc ile ayrılır. Sahip yordam dönüşte kendi dizilerini serbest bırakır.
Önceki 65.536 eleman sınırı kalktı. Sınırlar işaretli 32 bit aralığında
olmalıdır. REDIM sırasında eski ve yeni veriye birlikte yer gerekir.

CLNG ve FIX için MIR yordamları tek F64 parametreyi XMM0 ile alır. CLNG en
yakına yuvarlar ve eşit uzaklıkta çift tamsayıyı seçer. FIX sıfıra doğru
keser. Yakalanmayan hata kodu stderr üzerinden bildirilir.

F32 ve F64 için toplama, çıkarma, çarpma, bölme, işaret değiştirme, CSNG,
CDBL ve doğrudan PRINT desteklenir. F32 sonuçları tek duyarlığa yuvarlanır.
F32 ve F64 yordam dönüşleri XMM0 ile aktarılır. PRINT, F32 için 7 ve F64 için 16
anlamlı basamak kullanır. linux/run_uxb.sh gerektiğinde elf64_float_runtime.c
dosyasını bağlar. STR dönüşümü henüz desteklenmez.
BYREF F32 ve F64 skalerleri adres olarak tamsayı yazmaçlarından veya
yığından geçirilir. Yordamlar bellekteki F32 değerinin dört, F64 değerinin
sekiz baytını okur ve yazar. Aynı değişkene bağlı iki parametre değişiklikleri
anında görür. Dizi elemanı ve kayıt alanı aktarımları bu testin dışındadır.
`linux/tests/check_mixed_abi.sh` karma çağrıları GCC ile her iki yönde sınar.

`python3 linux/tests/check_float.py` dört işlem için 420 sonucu karşılaştırır.

### Sayısal C kitaplıkları

ELF64 üreticisi 28 uxcollections, 42 uxmath, 40 uxstats ve 56 uxstats2
imzasını kabul eder. Kütüphane adı, sembol, CDECL, dönüş ve parametre
türleri denetlenir. System V kurallarına göre tamsayı ve adresler ile
F64 değerleri ayrı yazmaç gruplarına yerleştirilir. İmza sınaması,
kullanıcının verdiği belleğin boyutunu veya adresin geçerliliğini doğrulamaz.

`python3 linux/generate_elf64_ffi.py --check` ile üç sayısal modülün
C başlıklarını ve üretilen tabloyu karşılaştırın. Bir bildirim değiştiyse
aynı komutu `--check` olmadan çalıştırıp tabloyu gözden geçirin.
`linux/test_elf64.sh` derlenen örneklerin içe aktardığı sembolleri
kitaplıkların dışa aktardığı sembollerle karşılaştırır ve çıktıları
AST ile MIR sonuçlarıyla birlikte denetler. Modül seçimi çağrıya bağlıdır.
Programı taşırken gereken .so dosyalarını çalıştırılabilirin yanındaki
`lib/` dizinine koyun. Derleme dizinindeki `linux/out/lib` de arama
yolundadır. uxcollections ayrıca sistemde GLib 2 gerektirir.

`linux/build_libraries.sh` sonunda `checked_calls.json` doğrudan ctypes
çağrılarını, `export_coverage.json` ise bu listeyle birlikte başarılı
uxclz ve BIGFP testlerindeki dinamik bağlantıları gösterir.
`native_imports` işlev bazında çağrı sayacı değildir. Karşılaştırma
`nm -D` çıktısındaki güçlü T sembollerini kapsar, C++ adlarını dışarıda
bırakır. uxb_runtime için ayrıca runtime_calls.json içindeki C++ çağrı
kayıtları kullanılır.
Tüm denetlenen kitaplıklarda eksik ya da bilinmeyen sembol hata verir.

### İşaretsiz 64 bit işlemler

`python3 linux/tests/check_u64.py` bir uXBasic programı üretir, ELF64 olarak
derler ve 688 sonucu Python ile karşılaştırır. Buna ek olarak
`linux/test_elf64.sh` işaretsiz sağa kaydırmayı, bit işlemlerini ve sıfır
bölende hata metni ile çıkış kodunu denetler.

### ELF64 üzerinde sınıf alanları

Hizalı STRING, I8/U8, I16/U16, I32/U32, I64/U64, F32 ve F64
alanları desteklenir. Aynı 8 bayt içinde bulunan sayısal alanlar kendi
genişliklerinde okunur ve yazılır. THIS ve ME aynı nesneye erişir.
F32 ve F64 yöntem sonuçları XMM0 üzerinden döner. Doğrudan yöntem çağrıları, NEW ile
kurucu ve DELETE ile yıkıcı desteklenir. Nesne kimliği süreç içinde
yeniden kullanılmaz. DELETE sırasında yıkıcı alanlara erişebilir. Aynı
nesneyi ikinci kez silmek yıkıcıyı tekrar çalıştırmaz. Alan okuma ve
yazma metni uzunluğuyla kopyalar. Nesne kimliği C adresi değildir.

Sanal çağrılar nesnenin gerçek sınıf kimliği ve MIR sanal yöntem
tablosundaki yuva numarasıyla çözülür. Doğrudan çağrılar MIR hedefini
korur. SUPER kurucuya aynı nesneyi geçirir. DELETE sırasında yıkıcılar
türev sınıftan tabana doğru çağrılır. Boş ya da silinmiş başvuru ile
sanal çağrı hata verir. Nesne oluşturma çağrısına sınıf kimliği eklendiği
için eski assembly dosyalarını bu çalışma zamanı ile kullanmadan önce
yeniden üretin.

`linux/tests/check_text.sh` bellek denetimli kopya ve silme
örneklerini ve silinmiş nesneye erişim hatasını sınar.

### Nesne başvuruları ve testler

Sınıf veya arayüz türündeki alanlar ve tek boyutlu dizi elemanları
nesnenin kimliğini tutar. Başvuruyu kopyalamak veya değiştirmek nesneyi
silmez. DELETE seçili alanı ya da elemanı boşaltır. Aynı nesneye kalan
başvurudan alan okumak hata verir. Yeniden DELETE yıkıcıyı tekrarlamaz.
Yıkıcı başka bir nesneyi silebilir. Bir yıkıcı çalışırken kendi nesnesini
yeniden silmeye çalışırsa ikinci silme etkisizdir.

`linux/test_elf64.sh`, `tests/oop_parity` içinde tam çıktı beklentisi
bulunan örnekleri AST, MIR ve ELF64 ile çalıştırır. Testi dosya adındaki
`neg_` önekine göre sınıflandırmaz. Örneğin `neg_delete_array_element`
boş bir elemanı siler ve çıktı üretmeden başarıyla sonlanır. Ayrı tanı
beklentilerinden seçilen örneklerde çıkış kodu ve hata metni de sınanır.

Olumsuz örneklerin tamamı için depo kökünden
`python3 linux/tests/check_oop_errors.py` çalıştırın. Her örneğin derleme
günlüğü ayrı bir geçici dizinde tutulur. Test, derleme veya yürütme
sırasında çıkış kodu 1 ve beklenen hata metnini arar. Tanı seçiminde
önce ELF64, sonra x64 ve MIR kayıtları kullanılır. Derleme günlüğü için
`UXB_ELF64_LOG` ayarlanmazsa varsayılan dosya `linux/out/elf64.log` olur.

Nesne alanlarının tür etiketleri ve yöntem hataları için kullanılan
çalışma zamanı değişti. ELF64 kaynaklarını ve çalışma zamanını aynı
sürümden kullanın.

### Dizi yineleyicileri

Node.js ve wat2wasm PATH üzerinde iken depo kökünden
`linux/test_iterator_web.sh` çalıştırın. 65 programın AST, MIR,
JS ve WASM çıktıları tests/iterators/expected ile karşılaştırılır.
inline_ref_branch, inline_ref_loop ve inline_ref_shift koşullu bağlamayı,
döngüde sahip değişimini ve yeni dizinin alt sınırını denetler.
inline_ref_text bir STRING hücresini okur ve yeni sahibine yazar.
inline_ref_multi ve inline_ref_cubeloop farklı eksenlerin sınırlarını,
inline_ref_copyone ve inline_ref_copymulti ise yeniden bağlama sonrası
kopyanın ilk diziyi göstermeye devam ettiğini denetler.
inline_ref_chain ve inline_ref_deepchain ara bağların değişmesinden sonra
son kopyanın doğru kayıt üzerinden okuma ve yazmasını denetler.
Altı sınır ihlali örneğinin her biri indis hatası vermelidir.
Windows x64 için `linux/test_event_win64.sh RUNTIME --iterator-bounds`
aynı altı örnekte hem çıkış kodunu hem de hata metnini denetler.
RUNTIME yerine Windows çalışma zamanı kitaplık dizinini yazın.
type_array_snapshot.uxb örneğinde ilk döngü eski ikinci alanı (22),
döngü sonrasında dizi 99, canlı döngü ise 88 göstermelidir.

ELF64 aynı 65 örneği ve sınır dışı alan erişimini
`linux/test_elf64.sh` içinde sınar. FOR EACH sayısal hücreleri, metin
içeriğini ve sayısal alanlı TYPE kayıtlarını başlangıçta kopyalar. DO EACH
her adımda dizi tanımlayıcısındaki güncel veri adresini kullanır. Her
döngünün konumu ve kopyası ayrıdır. İç içe sayısal alanlar ve STRING alanları desteklenir. Kayıt içindeki
diziler bu yolun kapsamı dışındadır. ELF64 programını elle bağlarken
`linux/run_uxb.sh` içindeki UXB_ELF_EACH seçeneği ve C dosyaları gerekir.

Üç test betiği de `tests/iterators/expected/array_parity.list` listesini
okur. Windows x64 karşılaştırması için NASM, MinGW ve Wine ile
`linux/test_event_win64.sh /mutlak/yol/runtime --iterators` çalıştırın.
Runtime dizininde uxb_runtime.dll, libuxb_runtime.a ve derlemenin
gerektirmesi halinde libwinpthread-1.dll bulunmalıdır. Her program için
Windows AST-x64 ve MIR-x64 çıktıları aynı beklenen dosyayla karşılaştırılır.

Dinamik TYPE dizilerinin Windows x64 çıktısı için derleyiciyle birlikte
`uxb_runtime.dll` dosyasını da yenileyin. Eski DLL 16 bayttan geniş bir
öğeyi reddedip döngüyü boş gösterebilir. `dynamic_each_wide` altı I32
içeren bir kaydın son alanını okur. Win64 AST yolu düz, sayısal ve aynı
türle bağlanan kayıtları destekler. Yönetilen alanlar ve iç içe kayıt
tanımları bu denetimin dışında kalır.

Yineleyici ömrünü izlemek için yalnızca test DLL'ini
`-DUXB_TRACE_ITERATOR_LIFETIME` ile derleyin ve
`linux/test_event_win64.sh /mutlak/yol/runtime --iterator-lifetime`
çalıştırın. Betik RETURN, EXIT FOR, THROW ve iç içe döngüleri iki
Windows yolunda da sınar. Her açılış ve kapanışta etkin tanıtıcı sayısını
kontrol eder. Normal DLL izleme satırı yazmaz.

`--iterator-lifetime` seçeneğiyle izlemeli Win64 çalışma zamanı on bir
örneği iki kod üreticisinde çalıştırır. dynamic_each_call_throw ve
dynamic_each_finally_throw örneklerinde dış döngü ikinci elemana
geçmeli ve her iç döngünün kaynağı bırakılmalıdır. dynamic_each_relay
örneğinde yakalayıcı çağıran yordamda bulunur. Her süreç sonunda
`remaining 0` beklenir.

Kayıt dizilerindeki STRING alanları için derleyiciyle aynı sürümdeki
çalışma zamanını kullanın. Win64 DLL'i, ARRAY tanımındaki hücre boyutunu
izleyen isteğe bağlı metin konumlarını okur. Örneğin
`ARRAY:ROW:24:8,16` iki metin alanını belirtir. Önceki DLL bu tanımı
tanımaz. ELF64 için eski ara assembly dosyalarını yeniden üretin.
`elf64_array_runtime.c` ile üreticinin kullandığı özel çağrı imzaları
birlikte değişti. Eski bağımsız ELF dosyaları kendi çalışma zamanı
kodlarını içerir.

`managed_record_each` boş satırı da karşılaştırır.
`static_managed_record` ve `dynamic_managed_record` metin kopyalarını,
`managed_record_exit` ise EXIT FOR ve THROW sonrasında bağlanan değeri sınar.

Sabit dizi alanları için inline_lower, inline_negative_lower ve
inline_index_once örneklerini çalıştırın. ELF64, aynı yordam içinde
tanımlanan kaydın tek boyutlu alanını mevcut dizi sınır kontrolleriyle
işler. Kayıt dizisinde rows(i).samples(4) biçimindeki sabit iç indis
ve değişken iç indisli rows(i).samples(k) erişimi desteklenir.
record_array_once ile record_array_update örnekleri, indis fonksiyonunun
her erişimde bir kere çağrıldığını denetler. record_array_bounds ise
alt sınırın altında yazma girişiminde hata bekler.
FOR EACH içinde item.samples(k) erişimi için record_array_copy örneği
döngü değişkenindeki değişikliğin kaynak diziyi etkilemediğini de sınar.

inline_large ve record_array_large 1.024 hücreli I32 alanları sınar.
Dizi alanı yerleşim tablosunda tek giriş kullanır. FOR EACH sırasında
kopya oluşturma maliyeti hücre sayısıyla artar. Üretilen kopyalama
döngüsü her hücre için ayrı kod üretmez.

record_array_grid ve record_array_cube çok boyutlu sayısal alanlara
rows(i).cells(j,k) biçiminde erişir. record_grid_bounds bir eksendeki
hatalı indisin geçerli bir düz konuma denk gelmesini sınar. Son eksenin
alt sınırı 3 olduğunda cells(0,2) önceki satırın sonuna erişemez.

inline_grid tek kayıt üzerinde, record_grid_each ise FOR EACH ile
alınan kopyada iki boyutlu hücreleri okur ve yazar. Boş bir sonraki
kayıt, önceki turda değiştirilen hücreyi devralmamalıdır.
inline_grid_bounds geçersiz bir sütun indisini denetler.

### Yerel REF ömrü

Depo kökünde `linux/test_ref_lifetime.sh` komutu yerel kayıt
dizisinin yordamdan kaçmasına ilişkin dört olumsuz programı sınar.
Her program için AST, MIR, Windows AST ve MIR, ELF64, JS ve WASM
yollarının ortak semantik hata ile durması beklenir. Örneğin derleme
aracının bulunamaması bu testi geçirmez. Geçerli yerel erişim ve
global diziye güvenli yeniden bağlama örnekleri `linux/run_tests.sh`
kapsamındadır.

### Adlandırılmış dizi başvuruları

Depo kökünden `linux/test_ref_generation.sh` çalıştırın. AST, MIR, JS,
WASM ve ELF64 için aynı on bir örneği kullanır. Node, WABT ve yerel C
araç zinciri gerekir. Windows AST ve MIR çıktılarını Wine ile sınamak için
`linux/test_event_win64.sh "$runtime" --ref-generation` çalıştırın.
`runtime` dizininde uxb_runtime.dll ve libuxb_runtime.a bulunmalıdır.
Eski Windows AST üreticisinin sınırları KAPSAM-174 kaydındadır.

### Bağımsız Linux derlemesi

Çalışma zamanı kitaplıklarını hazırladıktan sonra depo kökünde çalıştırın.

```bash
linux/build_linux.sh "$PWD/linux/out/uxbasic"
linux/test_ref_generation.sh
linux/test_elf64.sh
UXB_R2_COMPACT=1 python3 -B tests/r2_numeric_surface/run_tests.py linux/run_uxb.sh /tmp/uxb-r2-new --linux
```

R2 Linux profili AST, MIR, JS, WASM ve yerel ELF64 kullanır. Çıktı dizini yeni olmalıdır.

Dosya eşleme ve sayısal görevlerin iptal testleri için aşağıdaki komutlar kullanılabilir.

```bash
gcc -pthread linux/tests/check_file_mapping.c linux/shim/kernel32_shim.c -ldl -o /tmp/uxb-map-test
/tmp/uxb-map-test
gcc -std=gnu11 -pthread linux/tests/check_isolated_worker.c -o /tmp/uxb-worker-test
/tmp/uxb-worker-test
```

### Linux Daybreak

Temel derlemeden sonra libarchive, libcurl, libffi, libsqlite3 ve libzstd geliştirme
paketleriyle `linux/build_daybreak.sh` ve `tests/host_policy/run_linux.sh` çalıştırın.
İkinci komut 176–184 kontrollerini geçici dizinde çalıştırır. GLib geliştirme
dosyaları ayrı bir dizindeyse UXB_GLIB_FLAGS ile derleme ve bağlama seçenekleri verilebilir.
Linux R2 raporu için koşumdan sonra aynı çıktı dizinini kullanın.

```bash
python3 -B tests/r2_numeric_surface/coverage.py /tmp/uxb-r2-new --linux
```

### Yerel koleksiyonlar

`linux/test_collections.sh` aynı LIST, DICT ve SET örneklerini AST, MIR, JS,
WASM ve ELF64 ile çalıştırır. Derleyici ve çalışma zamanı birlikte güncellenmelidir.
`linux/build_runtime.sh` ile derlenen libuxb_runtime.so, uzunluğu verilen UTF-8
verisini geçici belleğe kopyalayan __uxb_rt_str_span işlevini sağlar. Böylece
sözlük anahtarları ve metin değerleri iç sıfır baytında kesilmez.

Kapsama tür belirtilen ve belirtilmeyen örnekler, sabit koleksiyon ifadeleri,
mantıksal dönüşler, geçersiz liste indisi ve eksik anahtar girer. Karma değerli
koleksiyonda doğrudan PRINT için çalışma anındaki tür kullanılır. Bu denetim
karma tür sonuçlarını başka ifadelere aktaran tüm dönüşümleri kapsamaz.

### RATIONAL ve LIBTYPE

`linux/build_runtime.sh` ve `linux/build_linux.sh` ile çalışma zamanını ve
derleyiciyi birlikte güncelleyin. `linux/test_rational.sh` aynı 14 programı
beş hedefte sınar. Son adımda G++ ile yerel taşma testi derlenir. Kesirlerin
sayısal hizmet kimlikleri `src/mir/mir_rational_catalog.bi` içinde tanımlıdır.
Bu dosya hem FreeBASIC hem de C++ derlemesi için gereklidir.

ELF64 kesirleri çalışma zamanı kayıtlarıyla taşır. Tam sayıdan kesre
atama yeni bir pay/payda çifti oluşturur. Yerel sağlayıcı hesap sırasında
işaretli 128 bit ara değerler kullanır. Bu sınırı aşan çarpım veya toplam,
sadeleşmiş sonuç daha küçük olsa bile taşma tanısı verebilir.

### Linux dosya kanalları

`linux/test_file_channels.sh` aynı çalışma dizinine yazan örnekleri her motor
için ayrı dizinde çalıştırır. Metin ve sayı okuma, birden çok hedef ve
kesirden I32'ye dönüşüm sınanır. Tam R2 koşusu ayrıca dosyaların baytlarını
`file_bytes.json` içinde beklenen içerikle karşılaştırır. `linux/test_elf64.sh`
BINARY, RANDOM ve bulunmayan giriş dosyası örneklerini de çalıştırır.

ELF64, `mir_file_service.bi` içindeki 50–60 numaralı hizmetleri kullanır.
GET ve PUT yerel çalışma zamanında en çok dört baytlık tamsayı aktarır.
INPUTF için dönen satır bir sonraki çağrıdan önce uXBasic metnine kopyalanır.
PRINT # için bu sürüm metin öğelerini destekler. C dizgisi kullanan bu
arayüzde gömülü NUL içeren veriler kayıpsız taşınamaz.

### Sayısal adresler

`linux/test_address.sh` ile adres kimliği, PEEK/POKE, MEMCOPY/MEMFILL
ve PTR TO T işlemleri beş yürütme yolunda karşılaştırılır. Ek Linux
testleri geçersiz adres, ömrü biten dizi, yanlış genişlik ve sınır aşımı
için tanıyı, çıkış kodunu ve standart çıktıyı denetler.

ELF64 sayısal değişkenleri ve sahipli tek boyutlu dizileri kaydeder.
Adresin üst 32 biti kayıt numarası, alt 32 biti kaynak türünün bayt
uzaklığıdır. Çalışma zamanı dizi sürümünü ve tüm aktarım aralığını
denetler. Aynı iş parçacığındaki kayıtlar yordamdan çıkışta kaldırılır.
Bu adresler C kütüphanelerine verilebilen gerçek adresler değildir.
NONE tabanlı işaretçi aritmetiğinde işaretli 32 bit uzaklık desteklenir,
bu uzaklıktan veri okunamaz. Birden çok iş parçacığı arasında adres
aktarma, ödünç alınan dizi ve BYREF parametrelerinin adresini alma
bu uygulamanın dışında kalır.

### VIRTUAL ve SETNEWOFFSET

`linux/test_virtual.sh` bellek genişliklerini, PEEKS/POKES, çakışmayan
blok işlemlerini, tekrarlı VIRTUAL ve özyinelemeli SETNEWOFFSET örneklerini
beş yürütme yolunda karşılaştırır. Linux'a özgü negatif örneklerde tanıyı,
çıkış kodunu ve sonraki PRINT komutuna ulaşılmadığını kontrol eder.

ELF64 sanal belleği Linux'ta önce sıfırlanmış bir RAM alanı, ardından
isteğe bağlı geçici dosya eşlemesiyle kurar. RAM en az 64 KiB, toplam
kapasite en çok 4 GiB'dir. Disk alanı başlatma sırasında ayrılır.
Yeniden başlatma önceki içeriği bırakır. AUTO ve VIRTUAL uzaklıkları
aynı alanda çalışır. NATIVE adresleri ayrı kayıtlarda tutulur.
Sanal metin ekranına otomatik yansıtma ve eşzamanlı yeniden başlatma
henüz desteklenmez.

Sayfa sınırına denk gelmeyen RAM, örtüşen aralıklar ve gömülü sıfır
içeren metinler için bağımsız Linux testi aşağıdaki gibi çalıştırılır.

```sh
gcc -std=c11 -O2 -ffunction-sections -Wl,--gc-sections \
  linux/tests/check_virtual_runtime.c linux/elf64_text_runtime.c -o /tmp/check_vm
/tmp/check_vm
```

### SADD, STRPTR ve WSTRPTR

`linux/test_text_address.sh` metin adreslerini beş yürütme yolunda sınar.
ELF64, SADD ve STRPTR için sonuna sıfır baytı eklenen UTF-8 verisini,
WSTRPTR için iki sıfır baytıyla biten UTF-16LE verisini saklar. Aynı
içerik ve kodlama aynı adresi verir. Değişken yeniden atandığında önceki
adres okunabilir. PEEK işlemleri sonlandırıcı dahil kayıt sınırını denetler.
Metin adreslerine POKE yazımı reddedilir.

Bu uygulamada farklı metinlerin kopyaları süreç boyunca tutulur.
Çok sayıda farklı metin için bellek kullanımı ve arama maliyeti büyür.
Yabancı kütüphanelere adres aktarma ve metni dışarıdan değiştirme bu
testlerin kapsamında değildir. Sayısal VARPTR kayıtları önceki bölümde
anlatılan ayrı adresleme modelini kullanır.

Gömülü NUL ve yeniden atama için ek Linux testi aşağıdaki gibi çalıştırılır.

```sh
gcc -std=c11 -O2 -pthread linux/tests/check_text_address.c -o /tmp/check_text_address
/tmp/check_text_address
```

### RND, RANDOMIZE, TIMER, ROUND ve INSTR

`linux/test_scalar_builtins.sh` bu işlevleri AST, MIR, JS, WASM ve ELF64
yollarında çalıştırır. RANDOMIZE tamsayı tohumunu doğrudan Linux çalışma
zamanına iletir. Böylece 9007199254740992 ve 9007199254740993 farklı
tohumlar olarak kalır. RND(0) son değeri döndürür. TIMER testi gün
içindeki saniye aralığını ve sabit iki zamanın milisaniye farkını sınar.

ROUND için ortak MIR kipleri kullanılır. Çift sayıya yuvarlama Linux
sürecinin varsayılan en yakına yuvarlama kipini kullanır. INSTR, S-292
uyarınca UTF-8 baytlarını birden başlayarak sayar. Boş arama metni,
gömülü NUL ve çalışma anında geçersiz başlangıç değeri pakette sınanır.

### Linux TASK workers

Run `linux/test_task_workers.sh` for AST, MIR, JS, WASM and ELF64. Set
`UXB_TASK_WORKERS` to select the worker count (test default 2). Native
SPAWN uses libuxb_runtime for isolated integer THREAD and PARALEL bodies
with up to eleven arguments. Running tasks observe cancellation at MIR
block boundaries. This does not provide preemption inside a blocking call.

### Explicit locks

Run `linux/test_locks.sh` for explicit LOCK on variables and MUTEX handles.
It checks repeated acquisition after normal and nonlocal exits and the
SELF_DEADLOCK diagnostic for recursive acquisition through a procedure.
The Linux backend calls the runtime lock stack for explicit lock groups.
This suite does not establish automatic synchronization of shared data.

### String iteration

Run `linux/test_text_each.sh` for UTF-8 FOR EACH and DO EACH, nested and
empty loops, BREAK VALUE and array regression coverage. Like the MIR
interpreter, ELF64 captures string bytes on entry and iterates by code point.

### GOSUB

Run `linux/test_gosub.sh` for labels, nested GOSUB and error 9301 after
an extra RETURN. Linux ELF64 uses a per-routine stack of continuation
numbers and checks a limit of 4096 active GOSUB calls per invocation.

### Console

Run `linux/test_console.sh` for cursor position, Unicode text, comma
zones and INKEY. Linux terminal controls are sent only on a terminal.
Redirected output retains logical row and column tracking. The extra
native input check uses two preloaded bytes to avoid a producer race.

### Atomic methods

Run `linux/test_atomic.sh` to compare the six atomic methods and signed
compound division across five engines. Native methods operate on aligned
scalar slots. This test checks method semantics in a single thread.

### Arbitrary precision

Run `linux/test_big.sh` for BIGI, BIGF, BIGD and BALL. ELF64 links
libuxb_bigfp.so for these programs. Keep the packaged runtime library
with the executable and install its GMP and MPFR dependencies. The native
runtime retains immutable values until shutdown. Long loops may accumulate
intermediate values. The scalar tests cover mixed precision and do not
establish arbitrary-precision array or foreign-call support.

### ELF64 geniş kayan nokta

`linux/test_extended.sh` F80, F128 ve DEFEXT örneklerini beş motorda,
ayrıca 2^53 ve 2^64 üzerindeki birim farklarını ELF64 üzerinde sınar.
Skaler işlemler x86-64 long double ve GCC __float128 kullanır.
Bu programlar için GCC quadmath başlıkları ve libquadmath gerekir.
Sonuç türünü MIR belirler. F64 sonuçlu işlemlerde değer F64'e yuvarlanır.
Diziler, harici çağrılar ve tüm motorlarda yüksek hassasiyet eşitliği
bu testlerin kapsamı dışındadır.

### Linux R2 koşusu ve IMPORT planları

Depo kökünde yeni bir sonuç dizini seçerek çalıştırın.

```sh
linux/test_r2_linux.sh /tmp/uxb-r2-run
```

Betik AST, MIR, JS, WAT üzerinden WASM ve ELF64 için gerçek çıktı ve
hata denetimlerini birleştirir. Derleyici için varsayılan yol
`linux/out/uxbasic` olup `UXB` ile değiştirilebilir. Node, wat2wasm, NASM,
C ve C++ derleyicileri PATH içinde olmalıdır. Sonuç dizinindeki `r2.tsv`
dosyasında SAMPLE_PASS örnek eşliğini, REMOVED_PASS kaldırılmış bir
biçimin reddini, TOOL_PASS dosyanın araç zincirindeki rolünü gösterir.
UNMAPPED öğelerin testi henüz bağlanmamıştır.

ELF64 yanıt dosyası için örnek kullanım aşağıdadır. Çıktı yolu yeni olmalıdır.

```sh
printf 'mir "program.uxb"\n' > compile.uxcli
linux/run_uxb.sh elf64 @compile.uxcli -o program
```

Linux derlemesinde `linux/run_uxb.sh ffi program.uxb --out-root plan`
komutu IMPORT girdileri için `import_build_manifest.csv`, `build_import.sh`
ve `import_link_args.rsp` üretir. Oluşan betiği ilk komutun çalıştığı
dizinden `sh` ile çalıştırın. Nesneler için bağlantı girdisi olarak
`@.../import_link_args.rsp` kullanılır. Linux planı PATH üzerindeki
`cc`, `c++` ve `nasm -f elf64` araçlarını kullanır. Bu adım tek başına
uXBasic ana programına otomatik bağlantı sağlamaz.

### S-076 kod adresleri

Linux ELF64, CODEPTR ile rutinin, LPTR ile yerel etiketin adresini
RIP göreli olarak üretir. Yalnız adresi alınan rutinler de çıktıya girer.
R2 tablosunda bu iki satırdaki PROFILE_REJECT, AST ve MIR yorumlayıcılarının,
Node üzerinde çalıştırılan JS çıktısının ve WASM üreticisinin yerel kod
adresini desteklemediklerini bildirdiğini gösterir. Bu durum başarılı
bir adres üretimi olarak sayılmaz. Örnekler için bağımsız kontrolü çalıştırın.

```sh
python3 -B tests/r2_numeric_surface/check_code_addresses.py /tmp/uxb-s076-new
```

### Node üzerinde SHELL izni

JS ve WAT'tan derlenen WASM, SHELL için açıkça yüklenen bir Linux
sağlayıcısı kullanır. Sağlayıcı yüklü değilse ilk SHELL işlemi
`UXB_SHELL_PROVIDER_REQUIRED` hatası verir. Tarayıcıya otomatik olarak
işletim sistemi erişimi verilmez.

Depo kökünde kaynak derlemesi için önce `linux/build_runtime.sh`, ardından
`linux/build_node_shell.sh` çalıştırın. Hazır pakette
`linux/out/uxb-shell` ve `linux/node_shell.cjs` bulunur. Yalnızca güvendiğiniz
programlara bu izni verin. Komutlar Node sürecinin kullanıcı yetkileriyle
çalışır. İzin tek Node çağrısına aittir.

```sh
node -r ./linux/node_shell.cjs program.js
node -r ./linux/node_shell.cjs run_wasm.js
```

Sağlayıcı, ELF64 ile aynı Linux çalışma zamanını kullanır. NOWAIT yalnızca
başlatmayı bekler. Diğer çağrılar tamamlanana veya TIMEOUT süresi dolana
kadar Node iş parçacığını bekletir. Çıktılar UTF-8 metin olarak taşınır.
`tests/shell_linux/check.py` beş motoru, sağlayıcısız çalışmayı ve gerçek
dosya etkilerini denetler. WASM testi için PATH üzerinde wat2wasm gerekir.

### uxmath ile yerinde hesaplama

`INCLUDE "include/modules/uxmath.uxbh"` ile açılan sağlayıcıda MatMul,
MatTranspose, MatVecMul, PolyDerivativeCoeff ve PolyIntegralCoeff
çıktısı girişle aynı tanıtıcı olabilir. Boyut koşulları değişmez.
MatMul iki girdiyle de aynı çıktıyı destekler. MatTranspose aynı
tanıtıcıyı yalnız kare matrislerde kabul eder.

```sh
python3 -B tests/elf_numeric/check_math.py linux/run_uxb.sh /tmp/uxmath-yeni
```

Yeni bir sonuç dizini seçin. Denetim, kitaplığın 42 dışa aktarımını
ELF64 programının kullandığı sembollerle karşılaştırır. AST, MIR ve
ELF64 çıktıları beklenen değerlerle sınanır. JS ve WASM için yerel DLL
çağrısının reddi ayrıca doğrulanır. Bu son iki kontrol matematik
işlevlerinin web hedeflerinde çalıştığını göstermez.

### Ad alanıyla modül yükleme

```basic
IMPORT "math" AS calc
PRINT calc.ReLU(-2.0)
PRINT calc.Sigmoid(0.0)
```

Bu örnek 0 ve 0.5 yazdırır. Tırnak içindeki modül adı ve AS sonrasındaki
ad birer tanımlayıcıdır. Ön işlemci modül adını küçük harfe çevirerek
`include/modules/<ad>.uxbh` başlığını mevcut INCLUDE yollarında arar.
Linux başlatıcısı son arama konumu olarak kendi paket kökünü sağlar.
Aynı modülü aynı adla yeniden yüklemek tek tanım üretir. Farklı takma
adlar ayrı ad alanları açar. Başlıkta doğrudan yürütülebilir ifadeler
ve döngüsel içe aktarmalar reddedilir.

Taşınabilir math modülü Version, ReLU, DReLU, Sigmoid,
DSigmoidFromOutput, Tanh ve DTanhFromOutput işlevlerini kapsar.
Vektör ve matris tanıtıcılarını kullanan yerel uxmath arayüzü ayrıdır.

### Lojistik büyüme

Taşınabilir math modülünde `ODE_Euler_Logistic` ve `ODE_RK4_Logistic`
aynı parametreleri alır. Sırasıyla başlangıç değeri, büyüme hızı, taşıma
kapasitesi, başlangıç zamanı, bitiş zamanı ve adım sayısı verilir.
Bitiş zamanı daha küçükse çözüm geriye doğru ilerler. Kapasite sıfırsa
veya adım sayısı birden küçükse sonuç NaN olur.

```basic
IMPORT "math" AS calc
PRINT calc.ODE_Euler_Logistic(1.0, 0.5, 4.0, 0.0, 1.0, 1)
PRINT calc.ODE_RK4_Logistic(1.0, 0.5, 4.0, 0.0, 2.0, 8)
```
