# FridgeMate - Firebase Entegrasyon Testleri

## 1. Amaç

Bu klasör, FridgeMate uygulamasının ev yönetimi modülünün
Firebase ile entegrasyonunu doğrulamak için hazırlanmıştır.

Testler, ortak Firebase projesini ve gerçek kullanıcı
verilerini etkilememek amacıyla Firebase Local Emulator
Suite üzerinde gerçekleştirilmiştir.

## 2. Test Ortamı

- Flutter
- Dart
- Android Studio
- Android Emulator
- Firebase CLI
- Firebase Authentication Emulator
- Cloud Firestore Emulator
- Node.js
- Java

### Firebase proje bilgileri

| Ortam | Proje |
|---|---|
| Ortak Firebase | fridgemate-a0ad7 |
| Yerel test Firebase | demo-fridgemate |

### Yerel servis adresleri

| Servis | Adres |
|---|---|
| Emulator Suite UI | http://127.0.0.1:4000 |
| Authentication | 127.0.0.1:9099 |
| Firestore | 127.0.0.1:8080 |

Android emülatöründen bilgisayardaki yerel servislere
erişmek için 10.0.2.2 adresi kullanılır.

## 3. Test Dosyaları

### main_emulator.dart

Ev oluşturma entegrasyon testlerini gerçekleştirir.

- Ev oluşturma
- Ev bilgilerinin doğrulanması
- Yönetici üyeliğinin oluşturulması
- Davet kodunun doğrulanması
- Kullanıcı profilinin güncellenmesi

Sonuç: 5/5 başarılı.

### main_emulator_join.dart

Davet koduyla mevcut bir eve katılmayı test eder.

- Davet koduyla doğru eve katılma
- Normal üye rolünün doğrulanması
- Kullanıcı profilinin güncellenmesi
- Ev bilgilerine erişim
- Ev üyelerinin listelenmesi

Sonuç: 5/5 başarılı.

Bu test, daha önce oluşturulan bir test evine ihtiyaç duyar.
Yeniden çalıştırmadan önce dosyadaki testInviteCode
değeri, mevcut yerel test evinin davet koduyla
değiştirilmelidir.

### main_emulator_update.dart

Ev bilgilerinin güncellenmesini ve kullanıcı
yetkilerinin uygulanmasını test eder.

- Yöneticinin ev adını değiştirmesi
- Normal üyenin ev adını değiştirememesi
- Kullanıcının kendi müsaitliğini güncellemesi
- Tutarsız müsaitlik güncellemelerinin engellenmesi
- Başka üyelerin bilgilerinin korunması
- Ev dışındaki kullanıcının erişiminin engellenmesi

Sonuç: 6/6 başarılı.

Bu test bağımsız bir test evi ve üç test kullanıcısı
oluşturur. Önceden oluşturulmuş bir eve ihtiyaç duymaz.

### main_emulator_app.dart

Normal FridgeMate arayüzünün yerel Firebase ortamında
çalıştırılması için hazırlanmıştır.

Manuel olarak doğrulanan işlemler:

- Kullanıcı kaydı
- Kullanıcı girişi
- Ev yönetimi ekranına erişim
- Yeni ev oluşturma
- Ev adını değiştirme
- Davet koduyla eve katılma
- Yönetici ve normal üye rollerinin kontrolü
- Müsaitlik günlerinin güncellenmesi
- Hesaptan çıkış yapma
- Yeniden giriş sonrasında verilerin korunması

Davet kodunu kopyalama bildirimi görüntülenmiştir.
Ancak emülatör pano uyarısı nedeniyle gerçek
yapıştırma işlemi kesin olarak doğrulanmamıştır.

## 4. Firebase Emulator Suite Başlatma

Projenin ana klasöründe bir terminal açılır.

```powershell
firebase emulators:start --only auth,firestore --project demo-fridgemate
```

Firebase Emulator Suite çalışırken bu terminal
açık bırakılmalıdır.

Tarayıcıdan aşağıdaki adrese erişilebilir:

http://127.0.0.1:4000/

Yerel test verileri, dışa aktarma yapılmadığı sürece
emülatör kapatıldığında kaybolabilir.

## 5. Geçici Android Test Yapılandırması

Aşağıdaki ayarlar yalnızca yerel entegrasyon testleri
için uygulanmalıdır.

Değişikliklerden önce ilgili Android dosyalarının
mevcut halleri yedeklenmelidir.

### 5.1. Debug ağ güvenliği yapılandırması

Dosya yolu:

android/app/src/debug/res/xml/network_security_config.xml

Dosya içeriği:

```xml
<?xml version="1.0" encoding="utf-8"?>
<network-security-config>
    <base-config cleartextTrafficPermitted="false" />
    <domain-config cleartextTrafficPermitted="true">
        <domain includeSubdomains="false">10.0.2.2</domain>
    </domain-config>
</network-security-config>
```

### 5.2. Debug AndroidManifest.xml

Dosya yolu:

android/app/src/debug/AndroidManifest.xml

Test sırasında kullanılan içerik:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET"/>

    <application
        android:networkSecurityConfig="@xml/network_security_config" />

</manifest>
```

### 5.3. Debug uygulama paket adı

Normal FridgeMate arayüzünü ortak Firebase uygulamasından
ayrı çalıştırmak için aşağıdaki geçici ayar kullanılır.

Dosya yolu:

android/app/build.gradle.kts

Mevcut buildTypes bloğuna debug yapılandırması eklenir:

```kotlin
debug {
    applicationIdSuffix = ".emulator"
}
```

Normal uygulama paket adı:

com.fridgemate.fridgemate

Yerel test uygulaması paket adı:

com.fridgemate.fridgemate.emulator

### 5.4. Debug Firebase yapılandırması

Dosya yolu:

android/app/src/debug/google-services.json

Dosya içeriği:

```json
{
  "project_info": {
    "project_number": "1234567890",
    "project_id": "demo-fridgemate"
  },
  "client": [
    {
      "client_info": {
        "mobilesdk_app_id": "1:1234567890:android:1234567890abcdef",
        "android_client_info": {
          "package_name": "com.fridgemate.fridgemate.emulator"
        }
      },
      "api_key": [
        {
          "current_key": "AIzaSyAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"
        }
      ]
    }
  ],
  "configuration_version": "1"
}
```

Bu dosyadaki değerler yerel test amacıyla kullanılan
örnek Firebase yapılandırma bilgileridir.

Ortak Firebase yapılandırmasını içeren
android/app/google-services.json dosyası
değiştirilmemelidir.

## 6. Entegrasyon Testlerini Çalıştırma

Firebase Emulator Suite çalışırken ikinci bir
terminal açılır.

Öncelikle cihaz listesi kontrol edilir:

```powershell
flutter devices
```

Aşağıdaki komutlarda kullanılan emulator-5554
değeri, mevcut Android emülatörünün cihaz kimliğiyle
eşleşmelidir.

### Ev oluşturma testi

```powershell
flutter run -d emulator-5554 -t integration_tests/main_emulator.dart
```

### Eve katılma testi

Önce mevcut test evinin davet kodu,
main_emulator_join.dart dosyasındaki
testInviteCode alanına yazılmalıdır.

```powershell
flutter run -d emulator-5554 -t integration_tests/main_emulator_join.dart
```

### Ev güncelleme testi

```powershell
flutter run -d emulator-5554 -t integration_tests/main_emulator_update.dart
```

### Normal uygulama arayüzü testi

Bu test için debug paket adı ve debug Firebase
yapılandırması da hazırlanmış olmalıdır.

```powershell
flutter run -d emulator-5554 -t integration_tests/main_emulator_app.dart
```

Bir test tamamlandığında Flutter uygulaması,
çalıştırıldığı terminalde q tuşuna basılarak durdurulur.

Diğer teste geçerken Firebase Emulator Suite
çalışmaya devam etmelidir.

## 7. Firestore Güvenlik Kuralları Testleri

Güvenlik kurallarının otomatik testleri
firebase-tests klasöründe bulunmaktadır.

Dosyalar:

- firestore.rules.test.mjs
- package.json
- package-lock.json
- .gitignore

Bağımlılıkları yüklemek için:

```powershell
cd firebase-tests
npm ci
```

Firestore emülatörü çalışırken testler:

```powershell
node --test firestore.rules.test.mjs
```

Projenin ana klasörüne dönmek için:

```powershell
cd ..
```

Son doğrulanan sonuç: 26/26 başarılı.

Dikkat: Güvenlik testleri yerel Firestore verilerini
temizleyebilir. Bu nedenle saklanması gereken manuel
test verilerinin bulunduğu emülatör oturumunda
çalıştırılmamalıdır.

## 8. Genel Flutter Testleri

Projenin ana klasöründe:

```powershell
flutter analyze
flutter test
```

Son doğrulanan sonuçlar:

- Flutter Analyze: No issues found!
- Flutter Test: 179/179 başarılı.

## 9. Test Sonuçları

Test tarihi: 6 Aralık 2026

| Test grubu | Başarılı | Toplam |
|---|---:|---:|
| Flutter birim ve widget testleri | 179 | 179 |
| Firestore güvenlik testleri | 26 | 26 |
| Firebase bağlantı kontrolleri | 4 | 4 |
| Ev oluşturma entegrasyonu | 5 | 5 |
| Eve katılma entegrasyonu | 5 | 5 |
| Ev güncelleme entegrasyonu | 6 | 6 |
| Toplam | 225 | 225 |

Bu tablo farklı çalıştırmalarda elde edilen
başarılı test ve kontrol sonuçlarının toplamıdır.

Normal uygulama arayüzü üzerinden gerçekleştirilen
manuel testler bu sayıya dahil edilmemiştir.

Entegrasyon testleri ilk olarak lib klasöründe
çalıştırılmıştır. Daha sonra integration_tests
klasörüne taşınmış ve import yolları güncellenmiştir.

Taşıma sonrasında flutter analyze ve flutter test
başarıyla tamamlanmıştır.

Entegrasyon testleri yeni konumlarından henüz
tekrar çalıştırılmamıştır.

İlk dört Firebase bağlantı kontrolünün eski bağımsız
test kodu ayrıca saklanmamıştır.

## 10. Test Sonrası Temizlik

Yerel testler tamamlandıktan sonra:

1. Flutter test uygulaması durdurulur.
2. Gerekli test verileri saklanacaksa dışa aktarılır.
3. Firebase Emulator Suite durdurulur.
4. build.gradle.kts dosyası test öncesindeki
   haline döndürülür.
5. Debug AndroidManifest.xml dosyası test
   öncesindeki haline döndürülür.
6. Yalnızca test için oluşturulan debug
   google-services.json dosyası kaldırılır.
7. Yalnızca test için oluşturulan
   network_security_config.xml dosyası kaldırılır.
8. git status ile geçici değişiklikler kontrol edilir.
9. flutter analyze ve flutter test çalıştırılır.

Başka geliştiricilere ait değişiklikler silinmemelidir.

## 11. Güvenlik ve Ekip Çalışması

- Entegrasyon testleri demo-fridgemate projesinde yapılır.
- Gerçek kullanıcı hesapları kullanılmaz.
- Ortak Firebase veritabanına test verisi yazılmaz.
- Geçici Android yapılandırmaları GitHub'a gönderilmez.
- node_modules ve günlük dosyaları Git dışında tutulur.
- Firestore güvenlik kuralları ekip kontrolü olmadan
  ortak Firebase projesine yayınlanmaz.
- Test sırasında normal lib/main.dart yerine ilgili
  entegrasyon testinin başlangıç dosyası kullanılır.

## 12. Mevcut Durum

Ev yönetimi modülünün temel servisleri, arayüzleri,
yetkilendirme kuralları ve entegrasyon testleri
yerel ortamda başarıyla doğrulanmıştır.

Firestore güvenlik kuralları ortak Firebase ortamına
yayınlanmış ve temel ev yönetimi işlemleri başarıyla
doğrulanmıştır.

Sonraki geliştirme aşamaları:

- Görev yönetimi
- Akıllı görev dağıtım algoritması
- Haftalık iş yükü hesaplama
- Adalet skoru
- Yerel bildirimler

## 13. Ortak Firebase Entegrasyon Testleri

Test tarihi: 6 Aralık 2026

Firebase projesi: fridgemate-a0ad7

Yerel entegrasyon testlerinin başarıyla tamamlanmasının
ardından ortak Firebase ortamında da testler yapılmıştır.

Mevcut Firestore güvenlik kuralları yedeklenmiş,
yeni kurallar başarıyla derlenmiş ve yayınlanmıştır.

### Test Sonuçları

| Test | Sonuç |
|---|---|
| Ortak Firebase bağlantısı | Başarılı |
| Kullanıcı kaydı | Başarılı |
| Ev oluşturma | Başarılı |
| Davet kodu oluşturma | Başarılı |
| Yönetici üyeliği oluşturma | Başarılı |
| Davet koduyla eve katılma | Başarılı |
| Yönetici ve normal üye ayrımı | Başarılı |
| Müsaitlik günlerini güncelleme | Başarılı |
| Ev adını değiştirme | Başarılı |
| Profil ve üyelik tutarlılığı | Başarılı |
| Çıkış ve yeniden giriş | Başarılı |
| Uygulama yeniden açıldığında verilerin korunması | Başarılı |

### Firestore Doğrulaması

Aşağıdaki koleksiyon ve belgelerin ortak Firebase
Console üzerinden kayıtları doğrulanmıştır:

- users
- houses
- houseInvites
- houses/{houseId}/members

İki farklı test kullanıcısının aynı eve katılması,
rollerinin ve müsaitlik günlerinin doğru şekilde
kaydedilmesi başarıyla doğrulanmıştır.

### Sonuç

Ev yönetimi modülünün temel işlemleri hem yerel
Firebase Emulator Suite hem de ortak Firebase
ortamında başarıyla gerçekleştirilmiştir.

### Kalan Kontroller ve Sınırlamalar

- Mevcut ev arkadaşı eşleştirme modülünün yeni
  kurallar sonrası ortak ortam testi tekrarlanmamıştır.
- Davet kodunun panodan yapıştırılması kesin olarak
  doğrulanmamıştır.
- Ortak Firebase test hesaplarının güvenliği ve
  test verilerinin temizliği henüz tamamlanmamıştır.
- Evden ayrılma ve ev silme henüz desteklenmemektedir.