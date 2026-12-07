import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../favorites.dart';
import '../recent.dart';
import '../ui.dart';
import 'compare_screen.dart';
import 'results_screen.dart';

class SavedScreen extends StatelessWidget {
  const SavedScreen({super.key});

  Future<void> _editNote(BuildContext context, SavedItem it) async {
    final ctl = TextEditingController(text: it.note);
    final res = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.viewInsetsOf(ctx).bottom + 12),
        child: Glass(
          blur: true,
          padding: const EdgeInsets.all(18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Qeyd', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(
              controller: ctl,
              autofocus: true,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'məs: 1150-yə razılaşır, sabah 18:00 görüş'),
            ),
            const SizedBox(height: 14),
            GradientButton(
              label: 'Yadda saxla',
              icon: Icons.check_rounded,
              height: 50,
              onTap: () => Navigator.of(ctx).pop(ctl.text),
            ),
          ]),
        ),
      ),
    );
    if (res != null) await Favorites.instance.setNote(it.listing.uid, res.trim());
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: ListenableBuilder(
        listenable: Favorites.instance,
        builder: (context, _) {
          final items = Favorites.instance.items;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, bottom + 110),
            itemCount: items.isEmpty ? 2 : items.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return FadeSlideIn(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16, top: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                     Row(children: [
                      const GradientText('Saxlanılan',
                          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                      const SizedBox(width: 10),
                      if (items.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: AppColors.accent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text('${items.length}',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                     ]),
                     const SizedBox(height: 12),
                     ListenableBuilder(
                       listenable: Listenable.merge([RecentPhones.instance, phoneCompare]),
                       builder: (context, _) => Row(children: [
                         Expanded(
                           child: _Shortcut(
                             icon: Icons.history_rounded,
                             label: 'Son baxdıqlarım',
                             n: RecentPhones.instance.items.length,
                             color: AppColors.cyan,
                             onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneRecentScreen())),
                           ),
                         ),
                         const SizedBox(width: 10),
                         Expanded(
                           child: _Shortcut(
                             icon: Icons.compare_arrows_rounded,
                             label: 'Müqayisə',
                             n: phoneCompare.count,
                             color: AppColors.orange,
                             onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneCompareScreen())),
                           ),
                         ),
                       ]),
                     ),
                    ]),
                  ),
                );
              }
              if (items.isEmpty) return const _Empty();

              final it = items[i - 1];
              final diff = it.listing.price - it.savedPrice;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: FadeSlideIn(
                  delay: Duration(milliseconds: 60 * (i < 10 ? i : 2)),
                  child: Dismissible(
                    key: ValueKey(it.listing.uid),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 28),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        gradient: LinearGradient(colors: [fade(AppColors.red, 0), fade(AppColors.red, .7)]),
                      ),
                      child: const Icon(Icons.delete_rounded, color: Colors.white, size: 28),
                    ),
                    onDismissed: (_) {
                      HapticFeedback.mediumImpact();
                      final index = i - 1;
                      Favorites.instance.remove(it.listing.uid);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(SnackBar(
                          content: const Text('Silindi'),
                          action: SnackBarAction(
                            label: 'Geri qaytar',
                            textColor: AppColors.cyan,
                            onPressed: () => Favorites.instance.insertAt(index, it),
                          ),
                        ));
                    },
                    child: ListingCard(
                      l: it.listing,
                      heroPrefix: 's',
                      extra: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(spacing: 6, runSpacing: 6, children: [
                          if (diff < 0)
                            Pill('Qiymət düşdü ${-diff} ₼', color: AppColors.green, icon: Icons.south_rounded)
                          else if (diff > 0)
                            Pill('Qiymət qalxdı $diff ₼', color: AppColors.red, icon: Icons.north_rounded),
                          GestureDetector(
                            onTap: () => _editNote(context, it),
                            child: Pill(
                              it.note.isEmpty ? 'Qeyd əlavə et' : it.note,
                              color: AppColors.cyan,
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const FadeSlideIn(
        delay: Duration(milliseconds: 120),
        child: Padding(
          padding: EdgeInsets.only(top: 60),
          child: Column(children: [
            Phone3D(size: 130),
            SizedBox(height: 34),
            Text('Hələ heç nə saxlamamısan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            SizedBox(height: 8),
            Text('Elandakı 💜 ürəyə toxun — burada qalsın,\nqiyməti düşəndə görəcəksən.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, height: 1.4)),
          ]),
        ),
      );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.icon, required this.label, required this.n, required this.color, required this.onTap});
  final IconData icon;
  final String label;
  final int n;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Text('$n', style: TextStyle(color: color, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}

/// Son baxılan telefon elanları
class PhoneRecentScreen extends StatelessWidget {
  const PhoneRecentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListenableBuilder(
        listenable: RecentPhones.instance,
        builder: (context, _) {
          final items = RecentPhones.instance.items;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(16, top + 8, 16, 40),
            itemCount: items.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const GlassBackButton(),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: GradientText('Son baxdıqlarım',
                            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900)),
                      ),
                      if (items.isNotEmpty)
                        GestureDetector(
                          onTap: RecentPhones.instance.clear,
                          child: const Pill('Təmizlə', color: AppColors.muted, icon: Icons.delete_outline_rounded),
                        ),
                    ]),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Text('Hələ heç bir elana baxmamısan.', style: TextStyle(color: AppColors.muted)),
                      ),
                  ]),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ListingCard(l: items[i - 1], heroPrefix: 'h'),
              );
            },
          );
        },
      ),
    );
  }
}
