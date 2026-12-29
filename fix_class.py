import pathlib
p=pathlib.Path('lib/core/localization/tmg_doc_labels.dart');ls=p.read_text(encoding='utf-8').splitlines(True)
ins=r'''
  static String classification(String label, SupportedLanguage l) {
    const m = {
      SupportedLanguage.arabic: {'Public':'عام','Internal':'داخلي','Confidential':'سري','Restricted':'مقيد','Legal Privileged':'امتياز قانوني','Board Confidential':'سري لمجلس الإدارة'},
      SupportedLanguage.swahili: {'Public':'Umma','Internal':'Ndani','Confidential':'Siri','Restricted':'Imezuiliwa','Legal Privileged':'Haki ya Kisheria','Board Confidential':'Siri ya Bodi'},
      SupportedLanguage.luganda: {'Public':'Bya Bantu Bonna','Internal':'Ebya Munda','Confidential':'Ebyama','Restricted':'Ebigaaniddwa','Legal Privileged':'Ebyamateeka Ebyama','Board Confidential':'Ebyama bya Bodi'},
    };
    return m[l]?[label] ?? label;
  }
'''
ls.insert(751,ins);p.write_text(''.join(ls),encoding='utf-8')
