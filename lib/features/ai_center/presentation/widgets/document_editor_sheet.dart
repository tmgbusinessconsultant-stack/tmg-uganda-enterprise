import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../../../core/config/market_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../services/exports/ai_document_docx_service.dart';
import '../../../../services/exports/ai_document_pdf_service.dart';
import '../../domain/document_permissions.dart';
import '../../domain/enterprise_document.dart';
import '../../services/document_approval_service.dart';
import '../../services/document_audit_service.dart';
import '../../services/document_repository.dart';
import '../../services/document_task_service.dart';
import 'share_dialog.dart';
void showEnterpriseDocumentSheet({
required BuildContext context,
required TmgUserContext user,
required EnterpriseDocument document,
required MarketConfig market,
}) {
final repo = DocumentRepository.instance;
final approvalSvc = DocumentApprovalService.instance;
final taskSvc = DocumentTaskService.instance;
DocumentAuditService.instance.record(
user: user,
document: document,
action: 'Opened',
details: '${user.userName} (${user.roleCode}) opened ${document.title} (${document.version})',
);
repo.saveAndSync();
final editCtrl = TextEditingController(text: document.content);
final summaryCtrl = TextEditingController();
final commentCtrl = TextEditingController();
final taskTitleCtrl = TextEditingController();
final taskAssigneeCtrl = TextEditingController(text: 'Branch Team');
showModalBottomSheet(
context: context,
isScrollControlled: true,
builder: (ctx) => StatefulBuilder(
builder: (ctx, setModal) {
final canEdit = user.hasPermission(DocumentPermission.editDocuments);
final canApprove = user.hasPermission(DocumentPermission.approveDocuments);
final canShare = user.hasPermission(DocumentPermission.shareDocuments);
final canExport = user.hasPermission(DocumentPermission.exportDocuments);
final canDelete = user.hasPermission(DocumentPermission.deleteDocuments);
return Padding(
padding: EdgeInsets.only(
left: 16,
right: 16,
top: 14,
bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
),
child: SizedBox(
height: MediaQuery.of(ctx).size.height * 0.88,
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(document.title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15, color: TmgColors.primaryNavy)),
Text(
'${document.category} \u2022 ${document.version} \u2022 ${document.documentStatus.label} \u2022 ${document.classification.label}',
style: const TextStyle(fontSize: 11.5, color: Colors.black54),
),
],
),
),
IconButton(
tooltip: 'Star Document',
icon: Icon(document.isStarred ? Icons.star : Icons.star_border, color: TmgColors.executiveGold),
onPressed: () {
repo.toggleStar(user, document.id);
setModal(() {});
},
),
IconButton(
tooltip: 'Pin Document',
icon: Icon(document.isPinned ? Icons.push_pin : Icons.push_pin_outlined, color: TmgColors.primaryNavy),
onPressed: () {
repo.togglePin(user, document.id);
setModal(() {});
},
),
IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
],
),
const SizedBox(height: 6),
Wrap(
spacing: 6,
runSpacing: 6,
children: [
if (canExport) ...[
OutlinedButton.icon(
onPressed: () async {
await AiDocumentPdfService.shareOrDownloadPdf(
slug: document.id,
toolTitle: document.title,
content: editCtrl.text,
marketConfig: market,
);
DocumentAuditService.instance.record(
user: user,
document: document,
action: 'Downloaded',
details: 'Exported ${document.title} (${document.version}) as PDF',
);
repo.saveAndSync();
},
icon: const Icon(Icons.picture_as_pdf, size: 15, color: Colors.red),
label: const Text('PDF', style: TextStyle(fontSize: 11.5)),
),
OutlinedButton.icon(
onPressed: () async {
await AiDocumentDocxService.exportDocx(
title: document.title,
content: editCtrl.text,
slug: document.id,
);
DocumentAuditService.instance.record(
user: user,
document: document,
action: 'Downloaded',
details: 'Exported ${document.title} (${document.version}) as DOCX',
);
repo.saveAndSync();
},
icon: const Icon(Icons.description, size: 15, color: Colors.blue),
label: const Text('DOCX', style: TextStyle(fontSize: 11.5)),
),
],
if (canShare)
OutlinedButton.icon(
onPressed: () => showDocumentShareDialog(
context: ctx,
user: user,
document: document,
onUpdated: () => setModal(() {}),
),
icon: const Icon(Icons.share, size: 15),
label: Text('Share (${document.shares.where((s) => s.isActive).length})', style: const TextStyle(fontSize: 11.5)),
),
if (!canApprove && document.documentStatus == DocumentWorkflowStatus.draft)
ElevatedButton.icon(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
onPressed: () {
approvalSvc.submitForApproval(user: user, documentId: document.id);
setModal(() {});
},
icon: const Icon(Icons.send, size: 14),
label: const Text('Submit for Approval', style: TextStyle(fontSize: 11.5)),
),
if (canApprove && document.documentStatus != DocumentWorkflowStatus.approved)
ElevatedButton.icon(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.statusGreen, foregroundColor: Colors.white),
onPressed: () {
approvalSvc.decideApproval(user: user, documentId: document.id, approve: true);
setModal(() {});
},
icon: const Icon(Icons.verified, size: 14),
label: const Text('Approve', style: TextStyle(fontSize: 11.5)),
),
if (canApprove && document.documentStatus == DocumentWorkflowStatus.inReview)
OutlinedButton.icon(
style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
onPressed: () {
approvalSvc.decideApproval(user: user, documentId: document.id, approve: false);
setModal(() {});
},
icon: const Icon(Icons.cancel, size: 14),
label: const Text('Reject', style: TextStyle(fontSize: 11.5)),
),
if (canDelete && !document.isDeleted)
OutlinedButton.icon(
style: OutlinedButton.styleFrom(foregroundColor: TmgColors.statusRed),
onPressed: () {
repo.moveToRecycleBin(user: user, documentId: document.id);
Navigator.pop(ctx);
},
icon: const Icon(Icons.delete_outline, size: 14),
label: const Text('Trash', style: TextStyle(fontSize: 11.5)),
),
],
),
const Divider(),
Expanded(
child: ListView(
children: [
TextField(
controller: editCtrl,
readOnly: !canEdit,
maxLines: 9,
decoration: InputDecoration(
labelText: canEdit ? 'Universal Editor (${document.version})' : 'Document Content (Read-Only)',
border: const OutlineInputBorder(),
),
),
if (canEdit) ...[
const SizedBox(height: 8),
Row(
children: [
Expanded(
child: TextField(
controller: summaryCtrl,
decoration: const InputDecoration(
labelText: 'Version Change Summary',
border: OutlineInputBorder(),
isDense: true,
),
),
),
const SizedBox(width: 8),
ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: TmgColors.primaryNavy, foregroundColor: Colors.white),
onPressed: () {
repo.saveNewVersion(
user: user,
documentId: document.id,
updatedContent: editCtrl.text,
changeSummary: summaryCtrl.text,
);
summaryCtrl.clear();
setModal(() {});
},
child: const Text('Save Version'),
),
],
),
],
const SizedBox(height: 12),
Text('VERSION HISTORY (${document.versions.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
...document.versions.map((v) => ListTile(
dense: true,
contentPadding: EdgeInsets.zero,
title: Text('${v.versionLabel} \u2022 ${v.editorName}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
subtitle: Text('${v.changeSummary} (${DateFormat('dd MMM HH:mm').format(v.timestamp)})', style: const TextStyle(fontSize: 11)),
trailing: canEdit && v.versionLabel != document.version
? TextButton(
onPressed: () {
repo.restoreVersion(user: user, documentId: document.id, versionToRestore: v);
editCtrl.text = document.content;
setModal(() {});
},
child: const Text('Restore', style: TextStyle(fontSize: 11)),
)
: null,
)),
const Divider(),
Text('COMMENTS (${document.comments.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
...document.comments.map((c) => Padding(
padding: const EdgeInsets.only(top: 4),
child: Text('\u2022 ${c.authorName} (${c.authorRole}): ${c.message}', style: const TextStyle(fontSize: 12)),
)),
const SizedBox(height: 6),
Row(
children: [
Expanded(
child: TextField(
controller: commentCtrl,
decoration: const InputDecoration(labelText: 'Add comment...', border: OutlineInputBorder(), isDense: true),
),
),
IconButton(
icon: const Icon(Icons.send, color: TmgColors.primaryNavy),
onPressed: () {
taskSvc.addComment(user: user, documentId: document.id, message: commentCtrl.text);
commentCtrl.clear();
setModal(() {});
},
),
],
),
const Divider(),
Text('DOCUMENT TASKS (${document.tasks.length})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
...document.tasks.map((t) => CheckboxListTile(
dense: true,
contentPadding: EdgeInsets.zero,
value: t.completed,
title: Text(t.title, style: TextStyle(fontSize: 12, decoration: t.completed ? TextDecoration.lineThrough : null)),
subtitle: Text('Assignee: ${t.assigneeLabel}', style: const TextStyle(fontSize: 11)),
onChanged: (_) {
taskSvc.toggleTaskCompletion(user: user, documentId: document.id, taskId: t.id);
setModal(() {});
},
)),
if (canEdit) ...[
Row(
children: [
Expanded(
flex: 2,
child: TextField(
controller: taskTitleCtrl,
decoration: const InputDecoration(labelText: 'New Action Task', border: OutlineInputBorder(), isDense: true),
),
),
const SizedBox(width: 6),
Expanded(
child: TextField(
controller: taskAssigneeCtrl,
decoration: const InputDecoration(labelText: 'Assignee', border: OutlineInputBorder(), isDense: true),
),
),
IconButton(
icon: const Icon(Icons.add_task, color: TmgColors.executiveGreen),
onPressed: () {
taskSvc.addTask(
user: user,
documentId: document.id,
title: taskTitleCtrl.text,
assigneeLabel: taskAssigneeCtrl.text,
);
taskTitleCtrl.clear();
setModal(() {});
},
),
],
),
],
],
),
),
],
),
),
);
},
),
);
}