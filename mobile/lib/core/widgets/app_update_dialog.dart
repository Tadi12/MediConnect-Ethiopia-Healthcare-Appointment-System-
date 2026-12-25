import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../services/app_update_service.dart';

/// Shows the new release info and opens the APK download link.
/// A forced update cannot be dismissed.
class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({super.key, required this.update});

  final AppUpdateInfo update;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  bool _launching = false;
  bool _failed = false;

  Future<void> _openDownload() async {
    if (_launching) return;
    setState(() {
      _launching = true;
      _failed = false;
    });
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(widget.update.apkUrl),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      opened = false;
    }
    if (!mounted) return;
    setState(() {
      _launching = false;
      _failed = !opened;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = appStringsOf(context);
    final update = widget.update;
    final notes = update.releaseNotes;

    return PopScope(
      canPop: !update.force,
      child: AlertDialog(
        icon: const Icon(Icons.system_update_rounded),
        title: Text(
          s.pick(
            en: 'New update is available',
            am: 'አዲስ ዝማኔ አለ',
            om: 'Haaromsi haaraan jira',
            ti: 'ሓድሽ ዝማኔ ኣሎ',
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.pick(
                  en: 'MediConnect ${update.latestVersion} is ready. Your version is ${update.currentVersion}.',
                  am: 'ሜዲኮኔክት ${update.latestVersion} ዝግጁ ነው። እርስዎ ያለዎት ስሪት ${update.currentVersion} ነው።',
                  om: 'MediConnect ${update.latestVersion} qophaa’eera. Fooyya’iinsa kee ${update.currentVersion} dha.',
                  ti: 'ሜዲኮኔክት ${update.latestVersion} ድሉዉ እዩ። ስሪትካ ${update.currentVersion} እዩ።',
                ),
              ),
              if (update.force) ...[
                const SizedBox(height: 12),
                Text(
                  s.pick(
                    en: 'This update is required. Please update to continue using the app.',
                    am: 'ይህ ዝማኔ አስፈላጊ ነው። መተግበሪያውን ለመቀጠል እባክዎ ያዘምኑ።',
                    om: 'Haaromsi kun barbaachisaadha. Appii fayyadamuuf amma haaromsi.',
                    ti: 'እዚ ዝማኔ ኣድላዪ እዩ። ነቲ ኣፕ ንምቕጻል በጃኻ ኣሓድስ።',
                  ),
                ),
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  s.pick(
                    en: 'What is new',
                    am: 'አዲስ የተጨመረ',
                    om: 'Waan haaraa',
                    ti: 'ሓድሽ ዝተወሰኸ',
                  ),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(notes),
              ],
              if (_failed) ...[
                const SizedBox(height: 12),
                Text(
                  s.pick(
                    en: 'Could not open the download link. Please try again.',
                    am: 'የማውረጃውን አድራሻ መክፈት አልተቻለም። እባክዎ እንደገና ይሞክሩ።',
                    om: 'Liinkii buufannaa banuu hin dandeenye. Maaloo irra deebi’ii yaali.',
                    ti: 'ሊንኪ ምውራድ ክፍት ክገብር ኣይተኻእለን። በጃኻ እንደገና ፈትን።',
                  ),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
        actions: [
          if (!update.force)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                s.pick(en: 'Later', am: 'በኋላ', om: 'Booda', ti: 'ጸኒሑ'),
              ),
            ),
          FilledButton(
            onPressed: _launching ? null : _openDownload,
            child: Text(
              s.pick(
                en: 'Update now',
                am: 'አሁን አዘምን',
                om: 'Amma haaromsi',
                ti: 'ሕጂ ኣሓድስ',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
