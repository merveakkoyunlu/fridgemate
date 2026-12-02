import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class RoommateScreen extends StatelessWidget {
  const RoommateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Ev Arkadaşı',
      heading: 'Ev Arkadaşı Bul',
      description: 'Ev arkadaşı bulun ve uyum analizinizi görüntüleyin.',
      icon: Icons.people_outline,
    );
  }
}
