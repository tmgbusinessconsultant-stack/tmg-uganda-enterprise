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

enum RxStatus {
  received,
  verified,
  prepared,
  checked,
  dispensed,
  partial,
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
  double get balance => totalFeeUGX - amountPaid;
  bool get hasControlled => lines.any((l) => l.isControlled);

  PharmacyPrescriptionModel({
    required this.id,
    this.businessId = 'biz_001',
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
  }) : createdAt = createdAt ?? DateTime.now(),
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

  factory PharmacyPrescriptionModel.fromMap(Map<String, dynamic> m) =>
      PharmacyPrescriptionModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        patientName: (m['patientName'] as String?) ?? 'Patient',
        patientPhone: (m['patientPhone'] as String?) ?? '',
        allergiesOrNotes: (m['allergiesOrNotes'] as String?) ?? '',
        doctorName: (m['doctorName'] as String?) ?? 'Duty Clinician',
        medicinesSummary: (m['medicinesSummary'] as String?) ?? '',
        dosageInstructions: (m['dosageInstructions'] as String?) ?? '',
        totalFeeUGX: (m['totalFeeUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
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
            .map(
              (e) =>
                  PharmacyRxLine.fromMap(Map<String, dynamic>.from(e as Map)),
            )
            .toList(),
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

  SchoolStudentModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.admissionNumber,
    required this.studentName,
    required this.className,
    this.guardianPhone = '',
    required this.termFeesBilledUGX,
    this.termFeesPaidUGX = 0,
    this.currencyCode = 'USD',
    DateTime? enrolledAt,
  }) : enrolledAt = enrolledAt ?? DateTime.now();

  double get feeBalanceUGX =>
      (termFeesBilledUGX - termFeesPaidUGX).clamp(0, double.infinity);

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
  };

  factory SchoolStudentModel.fromMap(Map<String, dynamic> m) =>
      SchoolStudentModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        admissionNumber: (m['admissionNumber'] as String?) ?? 'STD-001',
        studentName: (m['studentName'] as String?) ?? 'Student',
        className: (m['className'] as String?) ?? 'P.1',
        guardianPhone: (m['guardianPhone'] as String?) ?? '',
        termFeesBilledUGX: (m['termFeesBilledUGX'] as num?)?.toDouble() ?? 0,
        termFeesPaidUGX: (m['termFeesPaidUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        enrolledAt: m['enrolledAt'] != null
            ? DateTime.tryParse(m['enrolledAt'] as String)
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

  RestaurantOrderModel({
    required this.id,
    this.businessId = 'biz_001',
    required this.orderNumber,
    this.orderType = 'Dine In',
    required this.tableOrCustomer,
    required this.itemsSummary,
    required this.totalUGX,
    this.currencyCode = 'USD',
    this.status = 'Pending',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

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
  };

  factory RestaurantOrderModel.fromMap(Map<String, dynamic> m) =>
      RestaurantOrderModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        orderNumber: (m['orderNumber'] as String?) ?? 'ORD-001',
        orderType: (m['orderType'] as String?) ?? 'Dine In',
        tableOrCustomer: (m['tableOrCustomer'] as String?) ?? 'Table 1',
        itemsSummary: (m['itemsSummary'] as String?) ?? '',
        totalUGX: (m['totalUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        status: (m['status'] as String?) ?? 'Pending',
        createdAt: m['createdAt'] != null
            ? DateTime.tryParse(m['createdAt'] as String)
            : null,
      );
}
