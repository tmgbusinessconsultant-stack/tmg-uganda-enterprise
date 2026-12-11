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
  }) : createdAt = createdAt ?? DateTime.now();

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
      };

  factory PharmacyPrescriptionModel.fromMap(Map<String, dynamic> m) => PharmacyPrescriptionModel(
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
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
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

  double get feeBalanceUGX => (termFeesBilledUGX - termFeesPaidUGX).clamp(0, double.infinity);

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

  factory SchoolStudentModel.fromMap(Map<String, dynamic> m) => SchoolStudentModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        admissionNumber: (m['admissionNumber'] as String?) ?? 'STD-001',
        studentName: (m['studentName'] as String?) ?? 'Student',
        className: (m['className'] as String?) ?? 'P.1',
        guardianPhone: (m['guardianPhone'] as String?) ?? '',
        termFeesBilledUGX: (m['termFeesBilledUGX'] as num?)?.toDouble() ?? 0,
        termFeesPaidUGX: (m['termFeesPaidUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        enrolledAt: m['enrolledAt'] != null ? DateTime.tryParse(m['enrolledAt'] as String) : null,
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

  factory RestaurantOrderModel.fromMap(Map<String, dynamic> m) => RestaurantOrderModel(
        id: m['id'] as String,
        businessId: (m['businessId'] as String?) ?? 'biz_001',
        orderNumber: (m['orderNumber'] as String?) ?? 'ORD-001',
        orderType: (m['orderType'] as String?) ?? 'Dine In',
        tableOrCustomer: (m['tableOrCustomer'] as String?) ?? 'Table 1',
        itemsSummary: (m['itemsSummary'] as String?) ?? '',
        totalUGX: (m['totalUGX'] as num?)?.toDouble() ?? 0,
        currencyCode: (m['currencyCode'] as String?) ?? 'UGX',
        status: (m['status'] as String?) ?? 'Pending',
        createdAt: m['createdAt'] != null ? DateTime.tryParse(m['createdAt'] as String) : null,
      );
}
