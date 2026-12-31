class PharmacyRxLine {
  final String catalogItemId;
  final String prescribedText;
  final String dispensedName;
  final int qtyPrescribed;
  int qtyDispensed;
  final String batchNumber;
  final DateTime? expiryDate;
  final double unitPrice;
  final String directions;
  final bool isControlled;
  PharmacyRxLine({
    this.catalogItemId = '',
    required this.prescribedText,
    this.dispensedName = '',
    required this.qtyPrescribed,
    this.qtyDispensed = 0,
    this.batchNumber = '',
    this.expiryDate,
    this.unitPrice = 0,
    this.directions = '',
    this.isControlled = false,
  });
  double get lineTotal => qtyDispensed * unitPrice;
  bool get isComplete => qtyDispensed >= qtyPrescribed;
  Map<String, dynamic> toMap() => {
    'catalogItemId': catalogItemId,
    'prescribedText': prescribedText,
    'dispensedName': dispensedName,
    'qtyPrescribed': qtyPrescribed,
    'qtyDispensed': qtyDispensed,
    'batchNumber': batchNumber,
    'expiryDate': expiryDate?.toIso8601String(),
    'unitPrice': unitPrice,
    'directions': directions,
    'isControlled': isControlled,
  };
  factory PharmacyRxLine.fromMap(Map<String, dynamic> m) => PharmacyRxLine(
    catalogItemId: (m['catalogItemId'] as String?) ?? '',
    prescribedText: (m['prescribedText'] as String?) ?? '',
    dispensedName: (m['dispensedName'] as String?) ?? '',
    qtyPrescribed: (m['qtyPrescribed'] as num?)?.toInt() ?? 0,
    qtyDispensed: (m['qtyDispensed'] as num?)?.toInt() ?? 0,
    batchNumber: (m['batchNumber'] as String?) ?? '',
    expiryDate: m['expiryDate'] != null
        ? DateTime.tryParse(m['expiryDate'] as String)
        : null,
    unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0,
    directions: (m['directions'] as String?) ?? '',
    isControlled: (m['isControlled'] as bool?) ?? false,
  );
}

class SectorTenantValidator {
  static String requireBusinessId(String businessId, String modelName) {
    final clean = businessId.trim();
    if (clean.isEmpty) {
      throw ArgumentError.value(
        businessId,
        'businessId',
        '$modelName requires an explicit non-empty tenant businessId.',
      );
    }
    return clean;
  }

  static String resolveBusinessId(
    dynamic rawBusinessId, {
    String? fallbackBusinessId,
    required String modelName,
  }) {
    final explicit = (rawBusinessId as String?)?.trim() ?? '';
    if (explicit.isNotEmpty) return explicit;
    final fallback = (fallbackBusinessId ?? '').trim();
    if (fallback.isNotEmpty) return fallback;
    throw FormatException(
      '$modelName missing required tenant businessId during deserialization.',
    );
  }
}

class SectorCurrencyValidator {
  static final RegExp _iso4217 = RegExp(r'^[A-Z]{3}$');

  static String normalize(String? rawCurrency, {String fallback = 'USD'}) {
    final clean = (rawCurrency ?? '').trim().toUpperCase();
    if (_iso4217.hasMatch(clean)) return clean;
    final cleanFallback = fallback.trim().toUpperCase();
    if (_iso4217.hasMatch(cleanFallback)) return cleanFallback;
    return 'USD';
  }
}

enum RxStatus {
  received,
  verified,
  prepared,
  checked,
  dispensed,
  partial,
  unfilled,
  cancelled,
}

class PharmacyPrescriptionModel {
  final String id;
  final String businessId;
  final String patientName;
  final String patientPhone;
  final String allergiesOrNotes;
  final String doctorName;
  final String medicinesSummary;
  final String dosageInstructions;
  final double totalFeeUGX;
  final String currencyCode;
  bool isDispensed;
  final DateTime createdAt;
  String status;
  final String prescriberRegNo;
  final String facility;
  final int? patientAge;
  final String patientSex;
  final DateTime? rxDate;
  final String payer;
  final String memberNo;
  double amountPaid;
  String dispenserName;
  String checkerName;
  bool counselled;
  String cancelReason;
  final List<PharmacyRxLine> lines;
  RxStatus get rxStatus => RxStatus.values.firstWhere(
    (e) => e.name == status,
    orElse: () => isDispensed ? RxStatus.dispensed : RxStatus.received,
  );
  bool get rxExpired =>
      rxDate != null && DateTime.now().difference(rxDate!).inDays > 7;
  double get totalFeeAmount => totalFeeUGX;
  double get balance => totalFeeUGX - amountPaid;
  bool get hasControlled => lines.any((l) => l.isControlled);

  PharmacyPrescriptionModel({
    required this.id,
    required String businessId,
    required this.patientName,
    this.patientPhone = '',
    this.allergiesOrNotes = '',
    this.doctorName = 'Duty Clinician',
    required this.medicinesSummary,
    this.dosageInstructions = '1x2 after meals',
    required this.totalFeeUGX,
    this.currencyCode = 'USD',
    this.isDispensed = false,
    DateTime? createdAt,
    this.status = '',
    this.prescriberRegNo = '',
    this.facility = '',
    this.patientAge,
    this.patientSex = '',
    this.rxDate,
    this.payer = 'cash',
    this.memberNo = '',
    this.amountPaid = 0,
    this.dispenserName = '',
    this.checkerName = '',
    this.counselled = false,
    this.cancelReason = '',
    List<PharmacyRxLine>? lines,
  }) : businessId = SectorTenantValidator.requireBusinessId(
         businessId,
         'PharmacyPrescriptionModel',
       ),
       createdAt = createdAt ?? DateTime.now(),
       lines = lines ?? [];

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'patientName': patientName,
    'patientPhone': patientPhone,
    'allergiesOrNotes': allergiesOrNotes,
    'doctorName': doctorName,
    'medicinesSummary': medicinesSummary,
    'dosageInstructions': dosageInstructions,
    'totalFeeUGX': totalFeeUGX,
    'currencyCode': currencyCode,
    'isDispensed': isDispensed,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    'prescriberRegNo': prescriberRegNo,
    'facility': facility,
    'patientAge': patientAge,
    'patientSex': patientSex,
    'rxDate': rxDate?.toIso8601String(),
    'payer': payer,
    'memberNo': memberNo,
    'amountPaid': amountPaid,
    'dispenserName': dispenserName,
    'checkerName': checkerName,
    'counselled': counselled,
    'cancelReason': cancelReason,
    'lines': lines.map((l) => l.toMap()).toList(),
  };

  factory PharmacyPrescriptionModel.fromMap(
    Map<String, dynamic> m, {
    String? fallbackBusinessId,
    String? fallbackCurrencyCode,
  }) => PharmacyPrescriptionModel(
    id: m['id'] as String,
    businessId: SectorTenantValidator.resolveBusinessId(
      m['businessId'],
      fallbackBusinessId: fallbackBusinessId,
      modelName: 'PharmacyPrescriptionModel',
    ),
    patientName: (m['patientName'] as String?) ?? 'Patient',
    patientPhone: (m['patientPhone'] as String?) ?? '',
    allergiesOrNotes: (m['allergiesOrNotes'] as String?) ?? '',
    doctorName: (m['doctorName'] as String?) ?? 'Duty Clinician',
    medicinesSummary: (m['medicinesSummary'] as String?) ?? '',
    dosageInstructions: (m['dosageInstructions'] as String?) ?? '',
    totalFeeUGX: (m['totalFeeUGX'] as num?)?.toDouble() ?? 0,
    currencyCode: SectorCurrencyValidator.normalize(
      m['currencyCode'] as String?,
      fallback: fallbackCurrencyCode ?? 'USD',
    ),
    isDispensed: (m['isDispensed'] as bool?) ?? false,
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
    status: (m['status'] as String?) ?? '',
    prescriberRegNo: (m['prescriberRegNo'] as String?) ?? '',
    facility: (m['facility'] as String?) ?? '',
    patientAge: (m['patientAge'] as num?)?.toInt(),
    patientSex: (m['patientSex'] as String?) ?? '',
    rxDate: m['rxDate'] != null
        ? DateTime.tryParse(m['rxDate'] as String)
        : null,
    payer: (m['payer'] as String?) ?? 'cash',
    memberNo: (m['memberNo'] as String?) ?? '',
    amountPaid: (m['amountPaid'] as num?)?.toDouble() ?? 0,
    dispenserName: (m['dispenserName'] as String?) ?? '',
    checkerName: (m['checkerName'] as String?) ?? '',
    counselled: (m['counselled'] as bool?) ?? false,
    cancelReason: (m['cancelReason'] as String?) ?? '',
    lines: ((m['lines'] as List?) ?? [])
        .map((e) => PharmacyRxLine.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

class SchoolFeeCharge {
  final String term;
  final String label;
  final double amount;
  final DateTime chargedAt;
  SchoolFeeCharge({
    required this.term,
    required this.label,
    required this.amount,
    DateTime? chargedAt,
  }) : chargedAt = chargedAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'term': term,
    'label': label,
    'amount': amount,
    'chargedAt': chargedAt.toIso8601String(),
  };
  factory SchoolFeeCharge.fromMap(Map<String, dynamic> m) => SchoolFeeCharge(
    term: (m['term'] as String?) ?? '',
    label: (m['label'] as String?) ?? '',
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
    chargedAt: m['chargedAt'] != null
        ? DateTime.tryParse(m['chargedAt'] as String)
        : null,
  );
}

class SchoolFeePayment {
  final double amount;
  final String method;
  final String reference;
  final String receiptNo;
  final DateTime paidAt;
  SchoolFeePayment({
    required this.amount,
    this.method = 'cash',
    this.reference = '',
    this.receiptNo = '',
    DateTime? paidAt,
  }) : paidAt = paidAt ?? DateTime.now();
  Map<String, dynamic> toMap() => {
    'amount': amount,
    'method': method,
    'reference': reference,
    'receiptNo': receiptNo,
    'paidAt': paidAt.toIso8601String(),
  };
  factory SchoolFeePayment.fromMap(Map<String, dynamic> m) => SchoolFeePayment(
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
    method: (m['method'] as String?) ?? 'cash',
    reference: (m['reference'] as String?) ?? '',
    receiptNo: (m['receiptNo'] as String?) ?? '',
    paidAt: m['paidAt'] != null
        ? DateTime.tryParse(m['paidAt'] as String)
        : null,
  );
}

class SchoolStudentModel {
  final String id;
  final String businessId;
  final String admissionNumber;
  final String studentName;
  final String className;
  final String guardianPhone;
  double termFeesBilledUGX;
  double termFeesPaidUGX;
  final String currencyCode;
  final DateTime enrolledAt;
  final String guardianName;
  final String gender;
  final String stream;
  final bool isBoarding;
  String studentStatus;
  double bursaryUGX;
  final List<SchoolFeeCharge> charges;
  final List<SchoolFeePayment> payments;
  double get netBilledUGX =>
      (termFeesBilledUGX - bursaryUGX).clamp(0, double.infinity);
  double get collectionPct => netBilledUGX <= 0
      ? 100
      : (termFeesPaidUGX / netBilledUGX * 100).clamp(0, 100);

  SchoolStudentModel({
    required this.id,
    required String businessId,
    required this.admissionNumber,
    required this.studentName,
    required this.className,
    this.guardianPhone = '',
    required this.termFeesBilledUGX,
    this.termFeesPaidUGX = 0,
    this.currencyCode = 'USD',
    DateTime? enrolledAt,
    this.guardianName = '',
    this.gender = '',
    this.stream = '',
    this.isBoarding = false,
    this.studentStatus = 'active',
    this.bursaryUGX = 0,
    List<SchoolFeeCharge>? charges,
    List<SchoolFeePayment>? payments,
  }) : businessId = SectorTenantValidator.requireBusinessId(
         businessId,
         'SchoolStudentModel',
       ),
       enrolledAt = enrolledAt ?? DateTime.now(),
       charges = charges ?? [],
       payments = payments ?? [];

  double get termFeesBilledAmount => termFeesBilledUGX;
  double get feeBalanceUGX =>
      (netBilledUGX - termFeesPaidUGX).clamp(0, double.infinity);

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'admissionNumber': admissionNumber,
    'studentName': studentName,
    'className': className,
    'guardianPhone': guardianPhone,
    'termFeesBilledUGX': termFeesBilledUGX,
    'termFeesPaidUGX': termFeesPaidUGX,
    'currencyCode': currencyCode,
    'enrolledAt': enrolledAt.toIso8601String(),
    'guardianName': guardianName,
    'gender': gender,
    'stream': stream,
    'isBoarding': isBoarding,
    'studentStatus': studentStatus,
    'bursaryUGX': bursaryUGX,
    'charges': charges.map((c) => c.toMap()).toList(),
    'payments': payments.map((c) => c.toMap()).toList(),
  };

  factory SchoolStudentModel.fromMap(
    Map<String, dynamic> m, {
    String? fallbackBusinessId,
    String? fallbackCurrencyCode,
  }) => SchoolStudentModel(
    id: m['id'] as String,
    businessId: SectorTenantValidator.resolveBusinessId(
      m['businessId'],
      fallbackBusinessId: fallbackBusinessId,
      modelName: 'SchoolStudentModel',
    ),
    admissionNumber: (m['admissionNumber'] as String?) ?? 'STD-001',
    studentName: (m['studentName'] as String?) ?? 'Student',
    className: (m['className'] as String?) ?? 'P.1',
    guardianPhone: (m['guardianPhone'] as String?) ?? '',
    termFeesBilledUGX: (m['termFeesBilledUGX'] as num?)?.toDouble() ?? 0,
    termFeesPaidUGX: (m['termFeesPaidUGX'] as num?)?.toDouble() ?? 0,
    currencyCode: SectorCurrencyValidator.normalize(
      m['currencyCode'] as String?,
      fallback: fallbackCurrencyCode ?? 'USD',
    ),
    enrolledAt: m['enrolledAt'] != null
        ? DateTime.tryParse(m['enrolledAt'] as String)
        : null,
    guardianName: (m['guardianName'] as String?) ?? '',
    gender: (m['gender'] as String?) ?? '',
    stream: (m['stream'] as String?) ?? '',
    isBoarding: (m['isBoarding'] as bool?) ?? false,
    studentStatus: (m['studentStatus'] as String?) ?? 'active',
    bursaryUGX: (m['bursaryUGX'] as num?)?.toDouble() ?? 0,
    charges: ((m['charges'] as List?) ?? [])
        .map(
          (e) => SchoolFeeCharge.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
    payments: ((m['payments'] as List?) ?? [])
        .map(
          (e) => SchoolFeePayment.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
  );
}

class RestaurantOrderLine {
  final String catalogItemId;
  final String name;
  int qty;
  final double unitPrice;
  final String modifiers;
  final double modifierDelta;
  final String note;
  final String course;
  final String station;
  String lineStatus;
  DateTime? firedAt;
  RestaurantOrderLine({
    this.catalogItemId = '',
    required this.name,
    this.qty = 1,
    required this.unitPrice,
    this.modifiers = '',
    this.modifierDelta = 0,
    this.note = '',
    this.course = 'main',
    this.station = 'kitchen',
    this.lineStatus = 'held',
    this.firedAt,
  });
  double get lineTotal => qty * (unitPrice + modifierDelta);
  Map<String, dynamic> toMap() => {
    'catalogItemId': catalogItemId,
    'name': name,
    'qty': qty,
    'unitPrice': unitPrice,
    'modifiers': modifiers,
    'modifierDelta': modifierDelta,
    'note': note,
    'course': course,
    'station': station,
    'lineStatus': lineStatus,
    'firedAt': firedAt?.toIso8601String(),
  };
  factory RestaurantOrderLine.fromMap(Map<String, dynamic> m) =>
      RestaurantOrderLine(
        catalogItemId: (m['catalogItemId'] as String?) ?? '',
        name: (m['name'] as String?) ?? '',
        qty: (m['qty'] as num?)?.toInt() ?? 1,
        unitPrice: (m['unitPrice'] as num?)?.toDouble() ?? 0,
        modifiers: (m['modifiers'] as String?) ?? '',
        modifierDelta: (m['modifierDelta'] as num?)?.toDouble() ?? 0,
        note: (m['note'] as String?) ?? '',
        course: (m['course'] as String?) ?? 'main',
        station: (m['station'] as String?) ?? 'kitchen',
        lineStatus: (m['lineStatus'] as String?) ?? 'held',
        firedAt: m['firedAt'] != null
            ? DateTime.tryParse(m['firedAt'] as String)
            : null,
      );
}

class RestaurantOrderModel {
  final String id;
  final String businessId;
  final String orderNumber;
  final String orderType; // Dine In, Takeaway, Delivery
  final String tableOrCustomer;
  final String itemsSummary;
  final double totalUGX;
  final String currencyCode;
  String status; // Pending, Preparing, Ready, Served
  final DateTime createdAt;
  final int covers;
  final String serverName;
  final String channel;
  final String customerPhone;
  double amountPaid;
  double discount;
  double serviceChargePct;
  double tip;
  String voidReason;
  final List<RestaurantOrderLine> lines;
  double get orderBaseAmount => totalUGX;
  double get linesTotal => lines
      .where((l) => l.lineStatus != 'void')
      .fold(0.0, (a, l) => a + l.lineTotal);
  double get grandTotal =>
      (lines.isEmpty ? totalUGX : linesTotal) -
      discount +
      (lines.isEmpty ? totalUGX : linesTotal) * serviceChargePct / 100 +
      tip;
  double get balance => grandTotal - amountPaid;
  bool get isOpen => !['Settled', 'Void', 'Served'].contains(status);

  RestaurantOrderModel({
    required this.id,
    required String businessId,
    required this.orderNumber,
    this.orderType = 'Dine In',
    required this.tableOrCustomer,
    required this.itemsSummary,
    required this.totalUGX,
    this.currencyCode = 'USD',
    this.status = 'Pending',
    DateTime? createdAt,
    this.covers = 1,
    this.serverName = '',
    this.channel = 'walk-in',
    this.customerPhone = '',
    this.amountPaid = 0,
    this.discount = 0,
    this.serviceChargePct = 0,
    this.tip = 0,
    this.voidReason = '',
    List<RestaurantOrderLine>? lines,
  }) : businessId = SectorTenantValidator.requireBusinessId(
         businessId,
         'PharmacyPrescriptionModel',
       ),
       createdAt = createdAt ?? DateTime.now(),
       lines = lines ?? [];

  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'orderNumber': orderNumber,
    'orderType': orderType,
    'tableOrCustomer': tableOrCustomer,
    'itemsSummary': itemsSummary,
    'totalUGX': totalUGX,
    'currencyCode': currencyCode,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
    'covers': covers,
    'serverName': serverName,
    'channel': channel,
    'customerPhone': customerPhone,
    'amountPaid': amountPaid,
    'discount': discount,
    'serviceChargePct': serviceChargePct,
    'tip': tip,
    'voidReason': voidReason,
    'lines': lines.map((l) => l.toMap()).toList(),
  };

  factory RestaurantOrderModel.fromMap(
    Map<String, dynamic> m, {
    String? fallbackBusinessId,
    String? fallbackCurrencyCode,
  }) => RestaurantOrderModel(
    id: m['id'] as String,
    businessId: SectorTenantValidator.resolveBusinessId(
      m['businessId'],
      fallbackBusinessId: fallbackBusinessId,
      modelName: 'RestaurantOrderModel',
    ),
    orderNumber: (m['orderNumber'] as String?) ?? 'ORD-001',
    orderType: (m['orderType'] as String?) ?? 'Dine In',
    tableOrCustomer: (m['tableOrCustomer'] as String?) ?? 'Table 1',
    itemsSummary: (m['itemsSummary'] as String?) ?? '',
    totalUGX: (m['totalUGX'] as num?)?.toDouble() ?? 0,
    currencyCode: SectorCurrencyValidator.normalize(
      m['currencyCode'] as String?,
      fallback: fallbackCurrencyCode ?? 'USD',
    ),
    status: (m['status'] as String?) ?? 'Pending',
    createdAt: m['createdAt'] != null
        ? DateTime.tryParse(m['createdAt'] as String)
        : null,
    covers: (m['covers'] as num?)?.toInt() ?? 1,
    serverName: (m['serverName'] as String?) ?? '',
    channel: (m['channel'] as String?) ?? 'walk-in',
    customerPhone: (m['customerPhone'] as String?) ?? '',
    amountPaid: (m['amountPaid'] as num?)?.toDouble() ?? 0,
    discount: (m['discount'] as num?)?.toDouble() ?? 0,
    serviceChargePct: (m['serviceChargePct'] as num?)?.toDouble() ?? 0,
    tip: (m['tip'] as num?)?.toDouble() ?? 0,
    voidReason: (m['voidReason'] as String?) ?? '',
    lines: ((m['lines'] as List?) ?? [])
        .map(
          (e) =>
              RestaurantOrderLine.fromMap(Map<String, dynamic>.from(e as Map)),
        )
        .toList(),
  );
}

class FuelPumpModel {
  final String id;
  final String businessId;
  String name;
  String product;
  double pricePerLitre;
  double currentMeter;
  double tankCapacityLitres;
  double tankLevelLitres;
  FuelPumpModel({
    required this.id,
    this.businessId = '',
    required this.name,
    this.product = 'Petrol',
    this.pricePerLitre = 0,
    this.currentMeter = 0,
    this.tankCapacityLitres = 0,
    this.tankLevelLitres = 0,
  });
  double get tankPct =>
      tankCapacityLitres <= 0 ? 0 : tankLevelLitres / tankCapacityLitres * 100;
  bool get isLowTank => tankCapacityLitres > 0 && tankPct < 15;
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'name': name,
    'product': product,
    'pricePerLitre': pricePerLitre,
    'currentMeter': currentMeter,
    'tankCapacityLitres': tankCapacityLitres,
    'tankLevelLitres': tankLevelLitres,
  };
  factory FuelPumpModel.fromMap(Map<String, dynamic> m) => FuelPumpModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    name: m['name']?.toString() ?? '',
    product: m['product']?.toString() ?? 'Petrol',
    pricePerLitre: (m['pricePerLitre'] as num?)?.toDouble() ?? 0,
    currentMeter: (m['currentMeter'] as num?)?.toDouble() ?? 0,
    tankCapacityLitres: (m['tankCapacityLitres'] as num?)?.toDouble() ?? 0,
    tankLevelLitres: (m['tankLevelLitres'] as num?)?.toDouble() ?? 0,
  );
}

class FuelShiftModel {
  final String id;
  final String businessId;
  final String pumpId;
  final String pumpName;
  final String product;
  final String attendant;
  final double openingMeter;
  final double closingMeter;
  final double pricePerLitre;
  final double cashCollected;
  final double mobileCollected;
  final double creditGiven;
  final DateTime createdAt;
  FuelShiftModel({
    required this.id,
    this.businessId = '',
    required this.pumpId,
    this.pumpName = '',
    this.product = 'Petrol',
    this.attendant = '',
    required this.openingMeter,
    required this.closingMeter,
    this.pricePerLitre = 0,
    this.cashCollected = 0,
    this.mobileCollected = 0,
    this.creditGiven = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  double get litresSold =>
      closingMeter > openingMeter ? closingMeter - openingMeter : 0;
  double get expectedSales => litresSold * pricePerLitre;
  double get totalCollected => cashCollected + mobileCollected + creditGiven;
  double get variance => totalCollected - expectedSales;
  bool get isShort => variance < -0.01;
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'pumpId': pumpId,
    'pumpName': pumpName,
    'product': product,
    'attendant': attendant,
    'openingMeter': openingMeter,
    'closingMeter': closingMeter,
    'pricePerLitre': pricePerLitre,
    'cashCollected': cashCollected,
    'mobileCollected': mobileCollected,
    'creditGiven': creditGiven,
    'createdAt': createdAt.toIso8601String(),
  };
  factory FuelShiftModel.fromMap(Map<String, dynamic> m) => FuelShiftModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    pumpId: m['pumpId']?.toString() ?? '',
    pumpName: m['pumpName']?.toString() ?? '',
    product: m['product']?.toString() ?? 'Petrol',
    attendant: m['attendant']?.toString() ?? '',
    openingMeter: (m['openingMeter'] as num?)?.toDouble() ?? 0,
    closingMeter: (m['closingMeter'] as num?)?.toDouble() ?? 0,
    pricePerLitre: (m['pricePerLitre'] as num?)?.toDouble() ?? 0,
    cashCollected: (m['cashCollected'] as num?)?.toDouble() ?? 0,
    mobileCollected: (m['mobileCollected'] as num?)?.toDouble() ?? 0,
    creditGiven: (m['creditGiven'] as num?)?.toDouble() ?? 0,
    createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
  );
}

class FarmPlotModel {
  final String id;
  final String businessId;
  String name;
  String crop;
  double acres;
  String plantedDate;
  String status;
  FarmPlotModel({
    required this.id,
    this.businessId = '',
    required this.name,
    this.crop = '',
    this.acres = 0,
    this.plantedDate = '',
    this.status = 'growing',
  });
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'name': name,
    'crop': crop,
    'acres': acres,
    'plantedDate': plantedDate,
    'status': status,
  };
  factory FarmPlotModel.fromMap(Map<String, dynamic> m) => FarmPlotModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    name: m['name']?.toString() ?? '',
    crop: m['crop']?.toString() ?? '',
    acres: (m['acres'] as num?)?.toDouble() ?? 0,
    plantedDate: m['plantedDate']?.toString() ?? '',
    status: m['status']?.toString() ?? 'growing',
  );
}

class FarmRecordModel {
  final String id;
  final String businessId;
  final String plotId;
  final String plotName;
  final String type;
  final double amount;
  final double qtyKg;
  final String note;
  final DateTime createdAt;
  FarmRecordModel({
    required this.id,
    this.businessId = '',
    required this.plotId,
    this.plotName = '',
    required this.type,
    this.amount = 0,
    this.qtyKg = 0,
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  bool get isCost => type == 'input' || type == 'labour';
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'plotId': plotId,
    'plotName': plotName,
    'type': type,
    'amount': amount,
    'qtyKg': qtyKg,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };
  factory FarmRecordModel.fromMap(Map<String, dynamic> m) => FarmRecordModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    plotId: m['plotId']?.toString() ?? '',
    plotName: m['plotName']?.toString() ?? '',
    type: m['type']?.toString() ?? 'input',
    amount: (m['amount'] as num?)?.toDouble() ?? 0,
    qtyKg: (m['qtyKg'] as num?)?.toDouble() ?? 0,
    note: m['note']?.toString() ?? '',
    createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
  );
}

class FleetVehicleModel {
  final String id;
  final String businessId;
  String plate;
  String vehicleType;
  String driverName;
  String driverPhone;
  FleetVehicleModel({
    required this.id,
    this.businessId = '',
    required this.plate,
    this.vehicleType = 'Truck',
    this.driverName = '',
    this.driverPhone = '',
  });
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'plate': plate,
    'vehicleType': vehicleType,
    'driverName': driverName,
    'driverPhone': driverPhone,
  };
  factory FleetVehicleModel.fromMap(Map<String, dynamic> m) =>
      FleetVehicleModel(
        id: m['id']?.toString() ?? '',
        businessId: m['businessId']?.toString() ?? '',
        plate: m['plate']?.toString() ?? '',
        vehicleType: m['vehicleType']?.toString() ?? 'Truck',
        driverName: m['driverName']?.toString() ?? '',
        driverPhone: m['driverPhone']?.toString() ?? '',
      );
}

class TripModel {
  final String id;
  final String businessId;
  final String vehicleId;
  final String plate;
  final String fromPlace;
  final String toPlace;
  final String cargo;
  final String clientName;
  final String clientPhone;
  final double freightCharge;
  double fuelCost;
  double otherCost;
  double amountPaid;
  String status;
  final DateTime createdAt;
  TripModel({
    required this.id,
    this.businessId = '',
    this.vehicleId = '',
    this.plate = '',
    required this.fromPlace,
    required this.toPlace,
    this.cargo = '',
    this.clientName = '',
    this.clientPhone = '',
    this.freightCharge = 0,
    this.fuelCost = 0,
    this.otherCost = 0,
    this.amountPaid = 0,
    this.status = 'booked',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  double get profit => freightCharge - fuelCost - otherCost;
  double get balance => freightCharge - amountPaid;
  bool get isActive => status != 'delivered';
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'vehicleId': vehicleId,
    'plate': plate,
    'fromPlace': fromPlace,
    'toPlace': toPlace,
    'cargo': cargo,
    'clientName': clientName,
    'clientPhone': clientPhone,
    'freightCharge': freightCharge,
    'fuelCost': fuelCost,
    'otherCost': otherCost,
    'amountPaid': amountPaid,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
  };
  factory TripModel.fromMap(Map<String, dynamic> m) => TripModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    vehicleId: m['vehicleId']?.toString() ?? '',
    plate: m['plate']?.toString() ?? '',
    fromPlace: m['fromPlace']?.toString() ?? '',
    toPlace: m['toPlace']?.toString() ?? '',
    cargo: m['cargo']?.toString() ?? '',
    clientName: m['clientName']?.toString() ?? '',
    clientPhone: m['clientPhone']?.toString() ?? '',
    freightCharge: (m['freightCharge'] as num?)?.toDouble() ?? 0,
    fuelCost: (m['fuelCost'] as num?)?.toDouble() ?? 0,
    otherCost: (m['otherCost'] as num?)?.toDouble() ?? 0,
    amountPaid: (m['amountPaid'] as num?)?.toDouble() ?? 0,
    status: m['status']?.toString() ?? 'booked',
    createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
  );
}

class ServiceJobModel {
  final String id;
  final String businessId;
  final String jobNo;
  final String customerName;
  final String customerPhone;
  final String serviceName;
  final String itemDescription;
  final String technician;
  final double price;
  double amountPaid;
  String status;
  final String dueDate;
  final String note;
  final DateTime createdAt;
  ServiceJobModel({
    required this.id,
    this.businessId = '',
    this.jobNo = '',
    required this.customerName,
    this.customerPhone = '',
    required this.serviceName,
    this.itemDescription = '',
    this.technician = '',
    this.price = 0,
    this.amountPaid = 0,
    this.status = 'received',
    this.dueDate = '',
    this.note = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  double get balance => price - amountPaid;
  bool get isOpen => status != 'collected';
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'jobNo': jobNo,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'serviceName': serviceName,
    'itemDescription': itemDescription,
    'technician': technician,
    'price': price,
    'amountPaid': amountPaid,
    'status': status,
    'dueDate': dueDate,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };
  factory ServiceJobModel.fromMap(Map<String, dynamic> m) => ServiceJobModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    jobNo: m['jobNo']?.toString() ?? '',
    customerName: m['customerName']?.toString() ?? '',
    customerPhone: m['customerPhone']?.toString() ?? '',
    serviceName: m['serviceName']?.toString() ?? '',
    itemDescription: m['itemDescription']?.toString() ?? '',
    technician: m['technician']?.toString() ?? '',
    price: (m['price'] as num?)?.toDouble() ?? 0,
    amountPaid: (m['amountPaid'] as num?)?.toDouble() ?? 0,
    status: m['status']?.toString() ?? 'received',
    dueDate: m['dueDate']?.toString() ?? '',
    note: m['note']?.toString() ?? '',
    createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
  );
}

class QuotationModel {
  final String id;
  final String businessId;
  final String quoteNo;
  final String customerName;
  final String customerPhone;
  final String itemsText;
  final double total;
  double depositPaid;
  String status;
  final String validUntil;
  final DateTime createdAt;
  QuotationModel({
    required this.id,
    this.businessId = '',
    this.quoteNo = '',
    required this.customerName,
    this.customerPhone = '',
    this.itemsText = '',
    this.total = 0,
    this.depositPaid = 0,
    this.status = 'draft',
    this.validUntil = '',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();
  double get balance => total - depositPaid;
  bool get isOpen => status == 'draft' || status == 'sent';
  Map<String, dynamic> toMap() => {
    'id': id,
    'businessId': businessId,
    'quoteNo': quoteNo,
    'customerName': customerName,
    'customerPhone': customerPhone,
    'itemsText': itemsText,
    'total': total,
    'depositPaid': depositPaid,
    'status': status,
    'validUntil': validUntil,
    'createdAt': createdAt.toIso8601String(),
  };
  factory QuotationModel.fromMap(Map<String, dynamic> m) => QuotationModel(
    id: m['id']?.toString() ?? '',
    businessId: m['businessId']?.toString() ?? '',
    quoteNo: m['quoteNo']?.toString() ?? '',
    customerName: m['customerName']?.toString() ?? '',
    customerPhone: m['customerPhone']?.toString() ?? '',
    itemsText: m['itemsText']?.toString() ?? '',
    total: (m['total'] as num?)?.toDouble() ?? 0,
    depositPaid: (m['depositPaid'] as num?)?.toDouble() ?? 0,
    status: m['status']?.toString() ?? 'draft',
    validUntil: m['validUntil']?.toString() ?? '',
    createdAt: DateTime.tryParse(m['createdAt']?.toString() ?? ''),
  );
}
