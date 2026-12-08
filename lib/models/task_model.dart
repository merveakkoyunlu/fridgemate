import 'package:cloud_firestore/cloud_firestore.dart';

// Gorevin sahip olabilecegi durumlar.
enum TaskStatus { pending, completed }

class TaskModel {
  // Temel gorev bilgileri.
  final String id;
  final String houseId;
  final String title;
  final String description;
  final int weight;
  final DateTime dueDate;

  // Gorev atama bilgileri.
  final String? assignedTo;
  final DateTime? assignedAt;

  // Gorevi olusturan kullanici.
  final String createdBy;

  // Gorevin mevcut durumu.
  final TaskStatus status;

  // Tarih bilgileri.
  final DateTime? createdAt;
  final DateTime? updatedAt;

  // Gorev tamamlama bilgileri.
  final DateTime? completedAt;
  final String? completedBy;

  // Model genelinde kullanilacak sinirlar.
  static const int minWeight = 1;
  static const int maxWeight = 5;
  static const int maxTitleLength = 100;
  static const int maxDescriptionLength = 500;

  static const Object _unset = Object();

  TaskModel({
    required String id,
    required String houseId,
    required String title,
    String description = '',
    required int weight,
    required this.dueDate,
    String? assignedTo,
    this.assignedAt,
    required String createdBy,
    this.status = TaskStatus.pending,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
    String? completedBy,
  }) : id = _requiredString(id, 'id'),
       houseId = _requiredString(houseId, 'houseId'),
       title = _validateTitle(title),
       description = _validateDescription(description),
       weight = _validateWeight(weight),
       assignedTo = _optionalString(assignedTo, 'assignedTo'),
       createdBy = _requiredString(createdBy, 'createdBy'),
       completedBy = _optionalString(completedBy, 'completedBy') {
    _validateState();
  }

  // =========================================
  // 1. GOREV DURUMU KONTROLLERI
  // =========================================

  // Gorevin bir ev uyesine atanip atanmadigini kontrol eder.
  bool get isAssigned => assignedTo != null;

  // Gorevin bekleme durumunda olup olmadigini kontrol eder.
  bool get isPending => status == TaskStatus.pending;

  // Gorevin tamamlanip tamamlanmadigini kontrol eder.
  bool get isCompleted => status == TaskStatus.completed;

  // Gorevin atama bekleyip beklemedigini kontrol eder.
  bool get isUnassigned => !isAssigned;

  // Gorevin belirtilen kullaniciya ait olup olmadigini kontrol eder.
  bool isAssignedTo(String userId) {
    return assignedTo == userId;
  }

  // Gorevi belirtilen kullanicinin olusturup olusturmadigini kontrol eder.
  bool isCreatedBy(String userId) {
    return createdBy == userId;
  }

  // Gorevin belirtilen zamana gore gecikip gecikmedigini kontrol eder.
  bool isOverdueAt(DateTime referenceTime) {
    return isPending && dueDate.isBefore(referenceTime);
  }

  // Gorevin su an gecikmis olup olmadigini kontrol eder.
  bool get isOverdue => isOverdueAt(DateTime.now());

  // Gorev agirliginin Turkce aciklamasini verir.
  String get weightLabel {
    switch (weight) {
      case 1:
        return 'Çok kolay';
      case 2:
        return 'Kolay';
      case 3:
        return 'Orta';
      case 4:
        return 'Zor';
      case 5:
        return 'Çok zor';
      default:
        throw StateError('Geçersiz görev ağırlığı.');
    }
  }

  // Gorev durumunun Turkce aciklamasini verir.
  String get statusLabel {
    switch (status) {
      case TaskStatus.pending:
        return 'Bekliyor';
      case TaskStatus.completed:
        return 'Tamamlandı';
    }
  }

  // =========================================
  // 2. FIRESTORE VERISINDEN MODEL OLUSTURMA
  // =========================================

  factory TaskModel.fromMap(
    Map<String, dynamic> map, {
    required String id,
    required String houseId,
  }) {
    return TaskModel(
      id: id,
      houseId: houseId,
      title: _requiredString(map['title'], 'title'),
      description: _parseDescription(map['description']),
      weight: _validateWeight(map['weight']),
      dueDate: _requiredDateTime(map['dueDate'], 'dueDate'),
      assignedTo: _optionalString(map['assignedTo'], 'assignedTo'),
      assignedAt: _parseDateTime(map['assignedAt'], 'assignedAt'),
      createdBy: _requiredString(map['createdBy'], 'createdBy'),
      status: _parseStatus(map['status']),
      createdAt: _parseDateTime(map['createdAt'], 'createdAt'),
      updatedAt: _parseDateTime(map['updatedAt'], 'updatedAt'),
      completedAt: _parseDateTime(map['completedAt'], 'completedAt'),
      completedBy: _optionalString(map['completedBy'], 'completedBy'),
    );
  }

  // Firestore belgesinden gorev modeli olusturur.
  factory TaskModel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    required String houseId,
  }) {
    return TaskModel.fromDocumentData(
      documentId: document.id,
      houseId: houseId,
      data: document.exists ? document.data() : null,
    );
  }

  // Firebase baglantisi olmadan belge verisini donusturur.
  // Birim testlerinde de kullanilabilir.
  factory TaskModel.fromDocumentData({
    required String documentId,
    required String houseId,
    required Map<String, dynamic>? data,
  }) {
    if (data == null) {
      throw FormatException('Görev belgesi bulunamadı: $documentId');
    }

    return TaskModel.fromMap(data, id: documentId, houseId: houseId);
  }

  // =========================================
  // 3. MODELI FIRESTORE VERISINE DONUSTURME
  // =========================================

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'weight': weight,
      'dueDate': Timestamp.fromDate(dueDate),
      'assignedTo': assignedTo,
      'assignedAt': _toTimestamp(assignedAt),
      'createdBy': createdBy,
      'status': status.name,
      'createdAt': _toTimestamp(createdAt),
      'updatedAt': _toTimestamp(updatedAt),
      'completedAt': _toTimestamp(completedAt),
      'completedBy': completedBy,
    };
  }

  // =========================================
  // 4. GUNCELLENMIS MODEL KOPYASI OLUSTURMA
  // =========================================

  // Mevcut nesneyi degistirmeden yeni bir kopya olusturur.
  // Gorev kimligi, ev kimligi ve olusturan kullanici korunur.
  TaskModel copyWith({
    String? title,
    String? description,
    int? weight,
    DateTime? dueDate,
    Object? assignedTo = _unset,
    Object? assignedAt = _unset,
    TaskStatus? status,
    Object? createdAt = _unset,
    Object? updatedAt = _unset,
    Object? completedAt = _unset,
    Object? completedBy = _unset,
  }) {
    return TaskModel(
      id: id,
      houseId: houseId,
      title: title ?? this.title,
      description: description ?? this.description,
      weight: weight ?? this.weight,
      dueDate: dueDate ?? this.dueDate,
      assignedTo: identical(assignedTo, _unset)
          ? this.assignedTo
          : assignedTo as String?,
      assignedAt: identical(assignedAt, _unset)
          ? this.assignedAt
          : assignedAt as DateTime?,
      createdBy: createdBy,
      status: status ?? this.status,
      createdAt: identical(createdAt, _unset)
          ? this.createdAt
          : createdAt as DateTime?,
      updatedAt: identical(updatedAt, _unset)
          ? this.updatedAt
          : updatedAt as DateTime?,
      completedAt: identical(completedAt, _unset)
          ? this.completedAt
          : completedAt as DateTime?,
      completedBy: identical(completedBy, _unset)
          ? this.completedBy
          : completedBy as String?,
    );
  }

  // =========================================
  // 5. VERI DOGRULAMA ISLEMLERI
  // =========================================

  static String _requiredString(Object? value, String fieldName) {
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Geçersiz veya eksik görev alanı: $fieldName');
    }

    return value.trim();
  }

  static String? _optionalString(Object? value, String fieldName) {
    if (value == null) {
      return null;
    }

    return _requiredString(value, fieldName);
  }

  static String _validateTitle(String value) {
    final title = _requiredString(value, 'title');

    if (title.length > maxTitleLength) {
      throw const FormatException(
        'Görev başlığı en fazla 100 karakter olabilir.',
      );
    }

    return title;
  }

  static String _validateDescription(String value) {
    final description = value.trim();

    if (description.length > maxDescriptionLength) {
      throw const FormatException(
        'Görev açıklaması en fazla 500 karakter olabilir.',
      );
    }

    return description;
  }

  static String _parseDescription(Object? value) {
    if (value == null) {
      return '';
    }

    if (value is! String) {
      throw const FormatException('Geçersiz görev açıklaması.');
    }

    return _validateDescription(value);
  }

  static int _validateWeight(Object? value) {
    if (value is! int || value < minWeight || value > maxWeight) {
      throw const FormatException('Görev ağırlığı 1 ile 5 arasında olmalıdır.');
    }

    return value;
  }

  static TaskStatus _parseStatus(Object? value) {
    if (value == 'pending') {
      return TaskStatus.pending;
    }

    if (value == 'completed') {
      return TaskStatus.completed;
    }

    throw const FormatException('Geçersiz görev durumu.');
  }

  static DateTime? _parseDateTime(Object? value, String fieldName) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    if (value == null) {
      return null;
    }

    throw FormatException('Geçersiz görev tarih bilgisi: $fieldName');
  }

  static DateTime _requiredDateTime(Object? value, String fieldName) {
    final date = _parseDateTime(value, fieldName);

    if (date == null) {
      throw FormatException('Zorunlu görev tarih bilgisi eksik: $fieldName');
    }

    return date;
  }

  static Timestamp? _toTimestamp(DateTime? value) {
    return value == null ? null : Timestamp.fromDate(value);
  }

  // =========================================
  // 6. GOREV DURUMU TUTARLILIGI
  // =========================================

  void _validateState() {
    // Atanan kullanici ve atama tarihi birlikte bulunmalidir.
    if ((assignedTo == null) != (assignedAt == null)) {
      throw const FormatException('Atanan kullanıcı ve atama tarihi tutarsız.');
    }

    // Bekleyen gorevde tamamlama bilgileri bulunmamali.
    if (isPending) {
      if (completedAt != null || completedBy != null) {
        throw const FormatException(
          'Bekleyen görevde tamamlama bilgisi bulunamaz.',
        );
      }
    }

    // Tamamlanan gorevin atama ve tamamlama bilgileri zorunlu.
    if (isCompleted) {
      if (!isAssigned) {
        throw const FormatException('Atanmamış görev tamamlanamaz.');
      }

      if (completedAt == null || completedBy == null) {
        throw const FormatException(
          'Tamamlanan görevin tamamlama bilgileri eksik.',
        );
      }

      // Gorevi yalnizca atandigi kullanici tamamlayabilir.
      if (completedBy != assignedTo) {
        throw const FormatException(
          'Görevi yalnızca atandığı kullanıcı tamamlayabilir.',
        );
      }

      if (completedAt!.isBefore(assignedAt!)) {
        throw const FormatException(
          'Tamamlanma tarihi atama tarihinden önce olamaz.',
        );
      }
    }
  }
}
