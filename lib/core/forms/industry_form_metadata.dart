import '../constants/business_types.dart';

enum SectorFieldType { text, number, dropdown }

enum SectorFieldGroup { core, compliance, financial, logistics }

class SectorFieldSpec {
  final String key;
  final String label;
  final String hint;
  final SectorFieldType fieldType;
  final SectorFieldGroup group;
  final bool isRequired;
  final List<String> options;
  const SectorFieldSpec({
    required this.key,
    required this.label,
    this.hint = '',
    this.fieldType = SectorFieldType.text,
    this.group = SectorFieldGroup.core,
    this.isRequired = false,
    this.options = const [],
  });
}

class IndustryFormSchema {
  final BusinessType sector;
  final String sectionTitle;
  final String sectionSubtitle;
  final bool expandComplianceByDefault;
  final List<SectorFieldSpec> fields;
  const IndustryFormSchema({
    required this.sector,
    required this.sectionTitle,
    required this.sectionSubtitle,
    this.expandComplianceByDefault = false,
    required this.fields,
  });
  List<SectorFieldSpec> get requiredFields =>
      fields.where((f) => f.isRequired).toList();
  List<SectorFieldSpec> get optionalFields =>
      fields.where((f) => !f.isRequired).toList();
  List<SectorFieldSpec> get complianceFields =>
      fields.where((f) => f.group == SectorFieldGroup.compliance).toList();
}

class IndustryFormMetadataRegistry {
  static IndustryFormSchema schemaFor(BusinessType sector) {
    return _schemas[sector] ?? _schemas[BusinessType.retail]!;
  }

  static const Map<BusinessType, IndustryFormSchema> _schemas = {
    BusinessType.retail: IndustryFormSchema(
      sector: BusinessType.retail,
      sectionTitle: 'Retail Merchandising, Shelf & Tax Metadata',
      sectionSubtitle: 'SKU codes, shelf aisle, pack size & VAT classification',
      expandComplianceByDefault: false,
      fields: [
        SectorFieldSpec(
          key: 'sku',
          label: 'Internal SKU / PLU Code',
          hint: 'e.g. RTL-4092',
        ),
        SectorFieldSpec(
          key: 'aisle',
          label: 'Shelf / Aisle Location',
          hint: 'e.g. Aisle 3 - Dairy',
        ),
        SectorFieldSpec(
          key: 'packSize',
          label: 'Pack / Carton Size',
          hint: 'e.g. 12 x 500ml',
        ),
        SectorFieldSpec(
          key: 'taxGroup',
          label: 'Tax Classification',
          group: SectorFieldGroup.financial,
          fieldType: SectorFieldType.dropdown,
          options: ['Standard VAT', 'Zero-Rated', 'Tax Exempt'],
        ),
      ],
    ),
    BusinessType.pharmacy: IndustryFormSchema(
      sector: BusinessType.pharmacy,
      sectionTitle: 'Pharmacy & Clinical Regulatory Controls',
      sectionSubtitle:
          'Generic molecule, dosage strength, storage & dispensing rules',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'genericName',
          label: 'Generic / Active Ingredient',
          hint: 'e.g. Amoxicillin Trihydrate',
          group: SectorFieldGroup.compliance,
        ),
        SectorFieldSpec(
          key: 'strength',
          label: 'Strength / Dosage *',
          hint: 'e.g. 500mg / 5ml',
          group: SectorFieldGroup.compliance,
          isRequired: true,
        ),
        SectorFieldSpec(
          key: 'manufacturer',
          label: 'Manufacturer / Brand',
          hint: 'e.g. Cipla / GSK',
        ),
        SectorFieldSpec(
          key: 'rxStatus',
          label: 'Dispensing Control',
          group: SectorFieldGroup.compliance,
          fieldType: SectorFieldType.dropdown,
          options: [
            'OTC (Over The Counter)',
            'Prescription Only (Rx)',
            'Controlled Substance',
          ],
        ),
        SectorFieldSpec(
          key: 'storageCondition',
          label: 'Storage Temperature',
          group: SectorFieldGroup.compliance,
          fieldType: SectorFieldType.dropdown,
          options: [
            'Room Temp (15-25°C)',
            'Cold Chain (2-8°C)',
            'Cool & Dry (<20°C)',
          ],
        ),
        SectorFieldSpec(
          key: 'regNumber',
          label: 'National Drug Reg. No.',
          hint: 'e.g. NDA / MOPH Reg ID',
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
    BusinessType.restaurant: IndustryFormSchema(
      sector: BusinessType.restaurant,
      sectionTitle: 'Kitchen, KDS & Menu Preparation Specs',
      sectionSubtitle:
          'Prep station routing, portion size, prep time & allergen notes',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'prepStation',
          label: 'Kitchen Prep Station',
          fieldType: SectorFieldType.dropdown,
          options: [
            'Main Kitchen',
            'Grill / Fry',
            'Bar & Drinks',
            'Bakery / Pastry',
            'Cold Counter',
          ],
        ),
        SectorFieldSpec(
          key: 'prepMinutes',
          label: 'Avg Prep Time (Mins)',
          hint: 'e.g. 15',
          fieldType: SectorFieldType.number,
        ),
        SectorFieldSpec(
          key: 'portionSize',
          label: 'Portion / Serving Size',
          hint: 'e.g. Full Plate / 500ml',
        ),
        SectorFieldSpec(
          key: 'allergens',
          label: 'Allergen / Dietary Tag',
          hint: 'e.g. Halal, Nuts, Dairy-Free',
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
    BusinessType.hardware: IndustryFormSchema(
      sector: BusinessType.hardware,
      sectionTitle: 'Hardware, Serial/IMEI & Bulk Specifications',
      sectionSubtitle:
          'Model/serial tracking, bulk pack conversion & warranty terms',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'serialOrModel',
          label: 'Serial / IMEI / Model No.',
          hint: 'Optional device or part code',
          group: SectorFieldGroup.compliance,
        ),
        SectorFieldSpec(
          key: 'warrantyMonths',
          label: 'Warranty Period (Months)',
          hint: 'e.g. 12',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.compliance,
        ),
        SectorFieldSpec(
          key: 'bulkPackUnit',
          label: 'Bulk Pack Conversion',
          hint: 'e.g. 1 Bag = 50 Kg',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'brandGrade',
          label: 'Manufacturer / Grade',
          hint: 'e.g. Heavy Duty / Class A',
        ),
      ],
    ),
    BusinessType.service: IndustryFormSchema(
      sector: BusinessType.service,
      sectionTitle: 'Service Delivery, SLA & Commission Specs',
      sectionSubtitle:
          'Estimated duration, specialist tier & commission structure',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'durationMins',
          label: 'Service Duration (Mins)',
          hint: 'e.g. 45',
          fieldType: SectorFieldType.number,
        ),
        SectorFieldSpec(
          key: 'commissionPct',
          label: 'Staff Commission (%)',
          hint: 'e.g. 15',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.financial,
        ),
        SectorFieldSpec(
          key: 'serviceMode',
          label: 'Delivery Mode',
          fieldType: SectorFieldType.dropdown,
          options: [
            'In-Shop / Studio',
            'On-Site Field Visit',
            'Remote Consultation',
          ],
        ),
        SectorFieldSpec(
          key: 'checklist',
          label: 'Quality Sign-off Standard',
          hint: 'e.g. 10-Point Inspection',
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
    BusinessType.water: IndustryFormSchema(
      sector: BusinessType.water,
      sectionTitle: 'Water Tariff, Meter & Zone Connection Specs',
      sectionSubtitle:
          'Tariff band per m3, meter class, pipe diameter & supply zone',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'tariffBand',
          label: 'Tariff Band / Code *',
          hint: 'e.g. DOM-T1',
          group: SectorFieldGroup.financial,
          isRequired: true,
        ),
        SectorFieldSpec(
          key: 'pipeSize',
          label: 'Connection Pipe Size',
          hint: 'e.g. 1/2 inch / 1 inch',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'zoneCode',
          label: 'Supply Zone / Station',
          hint: 'e.g. Zone North-A',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'meterClass',
          label: 'Meter Type',
          group: SectorFieldGroup.compliance,
          fieldType: SectorFieldType.dropdown,
          options: [
            'Prepaid Smart Meter',
            'Postpaid Ultrasonic',
            'Mechanical Volumetric',
          ],
        ),
      ],
    ),
    BusinessType.rentals: IndustryFormSchema(
      sector: BusinessType.rentals,
      sectionTitle: 'Property Unit, Lease & Deposit Metadata',
      sectionSubtitle:
          'Unit number, billing cycle, floor area & security deposit terms',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'unitCode',
          label: 'Unit / Door Number *',
          hint: 'e.g. Apt 4B / Shop 12',
          isRequired: true,
        ),
        SectorFieldSpec(
          key: 'billingCycle',
          label: 'Rent Billing Cycle',
          group: SectorFieldGroup.financial,
          fieldType: SectorFieldType.dropdown,
          options: ['Monthly', 'Quarterly', 'Bi-Annual', 'Annual'],
        ),
        SectorFieldSpec(
          key: 'depositMonths',
          label: 'Security Deposit (Months)',
          hint: 'e.g. 2',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.financial,
        ),
        SectorFieldSpec(
          key: 'floorAreaSqm',
          label: 'Floor Area (sqm)',
          hint: 'e.g. 85',
          fieldType: SectorFieldType.number,
        ),
      ],
    ),
    BusinessType.sacco: IndustryFormSchema(
      sector: BusinessType.sacco,
      sectionTitle: 'SACCO & Microfinance Product Parameters',
      sectionSubtitle:
          'Interest rate, maximum tenure, repayment frequency & collateral',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'interestRatePct',
          label: 'Interest Rate (% p.a.)',
          hint: 'e.g. 12',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.financial,
        ),
        SectorFieldSpec(
          key: 'maxTenureMonths',
          label: 'Max Tenure (Months)',
          hint: 'e.g. 24',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.financial,
        ),
        SectorFieldSpec(
          key: 'repaymentFreq',
          label: 'Repayment Frequency',
          group: SectorFieldGroup.financial,
          fieldType: SectorFieldType.dropdown,
          options: ['Monthly', 'Weekly', 'Bi-Weekly', 'Bullet / Lump Sum'],
        ),
        SectorFieldSpec(
          key: 'collateralRule',
          label: 'Guarantor / Collateral Rule',
          group: SectorFieldGroup.compliance,
          fieldType: SectorFieldType.dropdown,
          options: [
            '2 Active Member Guarantors',
            'Savings Multiplier (3x)',
            'Asset / Title Collateral',
            'Unsecured Micro-Loan',
          ],
        ),
      ],
    ),
    BusinessType.school: IndustryFormSchema(
      sector: BusinessType.school,
      sectionTitle: 'Academic Term, Class & Fee Structure Specs',
      sectionSubtitle:
          'Academic term, grade level, fee category & due milestone',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'academicTerm',
          label: 'Academic Term',
          fieldType: SectorFieldType.dropdown,
          options: ['Term 1', 'Term 2', 'Term 3', 'Annual / All Terms'],
        ),
        SectorFieldSpec(
          key: 'gradeLevel',
          label: 'Class / Grade Level',
          hint: 'e.g. Primary / Secondary / All',
        ),
        SectorFieldSpec(
          key: 'feeType',
          label: 'Fee Requirement',
          group: SectorFieldGroup.financial,
          fieldType: SectorFieldType.dropdown,
          options: [
            'Mandatory Tuition',
            'Optional / Boarding',
            'One-Time Admission',
          ],
        ),
        SectorFieldSpec(
          key: 'bursaryEligible',
          label: 'Scholarship / Discount Rule',
          hint: 'e.g. Sibling 10% Eligible',
          group: SectorFieldGroup.financial,
        ),
      ],
    ),
    BusinessType.fuel: IndustryFormSchema(
      sector: BusinessType.fuel,
      sectionTitle: 'Fuel Grade, Tank & Pump Calibration',
      sectionSubtitle:
          'Octane/cetane grade rating, underground tank & pump nozzle',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'fuelGrade',
          label: 'Grade / Viscosity',
          hint: 'e.g. RON 95 / 5W-30',
          group: SectorFieldGroup.compliance,
        ),
        SectorFieldSpec(
          key: 'tankId',
          label: 'Storage Tank ID',
          hint: 'e.g. Tank-01 PMS',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'pumpNozzle',
          label: 'Assigned Pump / Nozzle',
          hint: 'e.g. Pump 2 - Nozzle A',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'densitySpec',
          label: 'Specific Gravity / Density',
          hint: 'e.g. 0.745 kg/L',
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
    BusinessType.agriculture: IndustryFormSchema(
      sector: BusinessType.agriculture,
      sectionTitle: 'Farm Produce, Variety & Quality Grading',
      sectionSubtitle:
          'Crop variety, moisture/grade standard, harvest lot & origin farm',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'cropVariety',
          label: 'Crop / Input Variety *',
          hint: 'e.g. Arabica AA / Hybrid Maize',
          isRequired: true,
        ),
        SectorFieldSpec(
          key: 'qualityGrade',
          label: 'Quality / Moisture Grade',
          hint: 'e.g. Grade A (<12% moisture)',
          group: SectorFieldGroup.compliance,
        ),
        SectorFieldSpec(
          key: 'farmOrigin',
          label: 'Origin Farm / Cooperative',
          hint: 'e.g. Masaka Outgrowers',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'bagWeightKg',
          label: 'Standard Bag Weight (Kg)',
          hint: 'e.g. 50',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.logistics,
        ),
      ],
    ),
    BusinessType.logistics: IndustryFormSchema(
      sector: BusinessType.logistics,
      sectionTitle: 'Fleet Route, Vehicle & Cargo SLA Specs',
      sectionSubtitle:
          'Route corridor, vehicle class, max payload & transit SLA',
      expandComplianceByDefault: true,
      fields: [
        SectorFieldSpec(
          key: 'routeCorridor',
          label: 'Route / Zone Corridor *',
          hint: 'e.g. Doha Metro / Regional',
          group: SectorFieldGroup.logistics,
          isRequired: true,
        ),
        SectorFieldSpec(
          key: 'vehicleClass',
          label: 'Vehicle Class / Plate',
          hint: 'e.g. 3-Ton Box Truck',
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'maxWeightKg',
          label: 'Max Payload (Kg)',
          hint: 'e.g. 1500',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.logistics,
        ),
        SectorFieldSpec(
          key: 'slaHours',
          label: 'Delivery SLA (Hours)',
          hint: 'e.g. 24',
          fieldType: SectorFieldType.number,
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
    BusinessType.custom: IndustryFormSchema(
      sector: BusinessType.custom,
      sectionTitle: 'Multi-Sector Enterprise Attributes',
      sectionSubtitle:
          'Operating division, asset/reference code & compliance tag',
      expandComplianceByDefault: false,
      fields: [
        SectorFieldSpec(
          key: 'department',
          label: 'Operating Division',
          hint: 'e.g. Retail / Services',
        ),
        SectorFieldSpec(
          key: 'refCode',
          label: 'Reference / Asset Code',
          hint: 'Optional internal ID',
        ),
        SectorFieldSpec(
          key: 'complianceTag',
          label: 'Compliance / Audit Tag',
          hint: 'Optional regulatory note',
          group: SectorFieldGroup.compliance,
        ),
      ],
    ),
  };
}
