import pathlib
p=pathlib.Path('lib/core/localization/tmg_doc_labels.dart')
c=p.read_text(encoding='utf-8')
c=c.replace("      photosAttached;\n","      photosAttached;\n  final String waterBill, billNumber, status, billingPeriod, dueDate, zone,\n      meterNumber, consumptionSnapshot, previousReading, currentReading,\n      consumption, tariff, currentCharge, arrears, totalAmount, amountPaid,\n      address;\n",1)
c=c.replace("    this.photosAttached,\n  );","    this.photosAttached,\n    this.waterBill, this.billNumber, this.status, this.billingPeriod,\n    this.dueDate, this.zone, this.meterNumber, this.consumptionSnapshot,\n    this.previousReading, this.currentReading, this.consumption, this.tariff,\n    this.currentCharge, this.arrears, this.totalAmount, this.amountPaid,\n    this.address,\n  );",1)
c=c.replace(r"'OKUKOZESA AMAZZI N\'EBBEeyi'.toUpperCase()","'OKUKOZESA AMAZZI N EBBEEYI'")
p.write_text(c,encoding='utf-8'); print('ok')
