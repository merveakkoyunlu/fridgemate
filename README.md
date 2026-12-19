# 🏠 FridgeMate

### Smart Shared Living Assistant

**FridgeMate**, ortak ev yaşamını daha düzenli, kolay ve adil hâle getirmek amacıyla geliştirilmiş Flutter tabanlı bir mobil uygulamadır.

Ev arkadaşlarının günlük sorumluluklarını yönetmesini, ortak alışverişlerini planlamasını, giderlerini takip etmesini ve uyumlu ev arkadaşları bulmasını sağlar.

---

## 📱 Proje Hakkında

Ortak ev yaşamında görev paylaşımı, alışveriş organizasyonu, bütçe yönetimi ve iletişim gibi konularda yaşanan zorlukları azaltmayı hedefleyen FridgeMate, tüm bu süreçleri tek bir mobil platformda bir araya getirir.

Uygulama, Firebase altyapısı sayesinde kullanıcı verilerinin yönetilmesini ve ev arkadaşları arasında gerçek zamanlı etkileşimi destekler.

## ✨ Özellikler

### 🏡 Ev Yönetimi
- Ortak ev oluşturma ve ev üyelerini yönetme.
- Ev arkadaşlarının birlikte yaşam süreçlerini organize etme.
- Ev üyelerine ait bilgileri görüntüleme.

### ✅ Akıllı Görev Yönetimi
- Yeni görev oluşturma ve görev atama.
- Görevleri öncelik ve zorluk seviyesine göre düzenleme.
- Görevlerin tamamlanma durumunu takip etme.
- Son tarih ve gecikme takibi.
- Akıllı görev atama sistemi.

### 🛒 Alışveriş Listesi
- Ortak alışveriş listeleri oluşturma.
- Ürün ekleme ve silme.
- Alışveriş durumunu takip etme.

### 💰 Gider ve Bütçe Yönetimi
- Ortak harcamaları kaydetme ve takip etme.
- Aylık bütçe yönetimi.
- Ev arkadaşları arasındaki borç ve alacakları hesaplama.
- Borç paylaşımı ve ödeme takibi.
- Tekrarlayan faturaları yönetme.
- Yaklaşan ödeme tarihlerini takip etme.
- Gider analizlerini grafiklerle görüntüleme.

### 👥 Ev Arkadaşı Eşleştirme
- Yaşam tarzı tercihlerine göre ev arkadaşı arama.
- Kullanıcılar arasında uyum analizi gerçekleştirme.
- Uyum puanına göre adayları sıralama.
- Konum ve bütçe filtreleri.
- Tanışma isteği gönderme ve yönetme.

### 💬 Mesajlaşma
- Eşleşilen kullanıcılarla sohbet etme.
- Mesaj kutusundan konuşmaları görüntüleme.
- Kullanıcılar arasında iletişim kurma.

### 🔔 Bildirim Sistemi
- Firebase Cloud Messaging ile push bildirimleri.
- Görev ve ödeme hatırlatmaları.
- Bildirimleri uygulama içerisinde görüntüleme.

### 👤 Profil Yönetimi
- Kişisel bilgileri düzenleme.
- Profil fotoğrafı ekleme.
- Yaşam tarzı tercihlerini yönetme.
- Haftalık müsaitlik bilgilerini düzenleme.

---

## 🛠️ Kullanılan Teknolojiler

| Teknoloji | Kullanım Alanı |
|---|---|
| Flutter | Mobil uygulama geliştirme |
| Dart | Uygulama programlama dili |
| Firebase Authentication | Kullanıcı kimlik doğrulama |
| Cloud Firestore | Gerçek zamanlı veritabanı |
| Firebase Cloud Messaging | Push bildirimleri |
| Firebase Cloud Functions | Sunucu taraflı işlemler |
| Firebase Storage | Dosya ve görsel yönetimi |
| Git & GitHub | Versiyon kontrolü ve ekip çalışması |

---

## 🧠 Algoritmalar

FridgeMate içerisinde farklı ihtiyaçlara yönelik algoritmalar geliştirilmiştir.

- **Smart Task Assignment:** Ev işlerinin kullanıcılar arasında akıllı şekilde dağıtılması.
- **Compatibility Scoring:** Ev arkadaşı adayları arasında yaşam tarzı uyumunun hesaplanması.
- **Budget Calculation:** Ortak bütçe ve harcama hesaplamaları.
- **Debt Calculation:** Ev arkadaşları arasındaki borç ve alacakların hesaplanması.
- **Expense Analysis:** Aylık harcama verilerinin analiz edilmesi.
- **Bill Reminder:** Yaklaşan ödeme tarihleri için hatırlatma mekanizması.

---

## 📂 Proje Yapısı

```text
fridgemate-team/
│
├── android/
│
├── assets/
│   └── icons/
│
├── functions/
│   └── index.js
│
├── integration_tests/
│
├── lib/
│   ├── algorithms/
│   ├── core/
│   │   └── navigation/
│   │
│   ├── models/
│   │
│   ├── screens/
│   │   ├── expenses/
│   │   ├── home/
│   │   ├── notifications/
│   │   ├── profile/
│   │   ├── roommate/
│   │   ├── shopping/
│   │   └── tasks/
│   │
│   ├── services/
│   │
│   ├── widgets/
│   │
│   └── main.dart
│
├── scripts/
│
├── test/
│   ├── algorithms/
│   ├── models/
│   ├── services/
│   └── widgets/
│
├── firebase.json
├── firestore.rules
├── pubspec.yaml
└── README.md
```

---

## ⚙️ Kurulum

### Gereksinimler

Projeyi çalıştırabilmek için aşağıdaki araçların kurulu olması gerekir:

- Flutter SDK
- Dart SDK
- Android Studio veya Visual Studio Code
- Git
- Firebase projesi

### 1. Projeyi klonlayın

```bash
git clone https://github.com/merveakkoyunlu/fridgemate.git
```

### 2. Proje dizinine gidin

```bash
cd fridgemate
```

### 3. Bağımlılıkları yükleyin

```bash
flutter pub get
```

### 4. Firebase yapılandırmasını gerçekleştirin

Projeyi kendi Firebase projenizle çalıştırmak için Firebase yapılandırma dosyalarını eklemeniz gerekir.

FlutterFire CLI kullanarak yapılandırma:

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Firebase Authentication, Cloud Firestore ve kullanılan diğer Firebase servislerinin ilgili konsolda etkinleştirilmesi gerekir.

**Not:** Firebase yapılandırma dosyaları ve gerekli servis izinleri tamamlanmadan uygulamanın bütün özellikleri çalışmayabilir.

### 5. Uygulamayı çalıştırın

```bash
flutter run
```

---

## 🧪 Test ve Kod Analizi

Projedeki kod kalitesini kontrol etmek için:

```bash
flutter analyze
```

Birim ve widget testlerini çalıştırmak için:

```bash
flutter test
```

---

## 🔐 Güvenlik

- Firebase Authentication ile kullanıcı kimlik doğrulama.
- Firestore Security Rules ile veritabanı erişim kontrolü.
- Kullanıcı ve ev üyeliğine dayalı veri erişim yönetimi.
- Hassas yapılandırma dosyalarının Git deposuna eklenmemesi.

---

## 🎯 Projenin Amacı

FridgeMate'in temel amacı, ortak ev yaşamında karşılaşılan günlük organizasyon problemlerini teknolojiyle çözmek ve ev arkadaşları arasındaki iş birliğini artırmaktır.

Görev yönetiminden bütçe takibine, alışveriş organizasyonundan ev arkadaşı eşleştirmeye kadar birçok ihtiyacı tek bir platformda birleştirerek daha düzenli ve sürdürülebilir bir ortak yaşam deneyimi sunmayı hedefler.

---

## 👩‍💻 Geliştirme

**FridgeMate**, Flutter ve Firebase teknolojileri kullanılarak ekip çalışması kapsamında geliştirilmektedir.

Proje geliştirme sürecinde Git ve GitHub üzerinden versiyon kontrolü ve ekip içi kod paylaşımı kullanılmaktadır.

---

**FridgeMate – Making Shared Living Easier! 💜**
