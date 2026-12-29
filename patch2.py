import pathlib
p=pathlib.Path('lib/services/exports/receipt_print_service.dart')
c=p.read_text(encoding='utf-8')
c=c.replace("'${l.customer}: ${receipt.customerName}${receipt.maskedCustomerPhone","'Customer: ${receipt.customerName}${receipt.maskedCustomerPhone",1)
assert "'Customer: ${receipt.customerName}${receipt.customerPhone" in c
c=c.replace("'Customer: ${receipt.customerName}${receipt.customerPhone","'${l.customer}: ${receipt.customerName}${receipt.customerPhone",1)
p.write_text(c,encoding='utf-8'); print('ok')
