import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../favorites.dart';
import '../recent.dart';
import '../ui.dart';
import 'results_screen.dart';

/// Saxlanılan telefon elanları — Telefon bölməsindən açılır.
class PhoneSavedScreen extends StatelessWidget {
  const PhoneSavedScreen({super.key});

  Future<void> _editNote(BuildContext context, SavedItem it) async {
    final ctl = TextEditingController(text: it.note);
    final res = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            AppSpace.lg, AppSpace.lg, AppSpace.lg, MediaQuery.viewInsetsOf(ctx).bottom + AppSpace.lg),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Qeyd', style: context.type.headline),
          const SizedBox(height: AppSpace.md),
          TextField(
            controller: ctl,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'məs: 1150-yə razılaşır, sabah 18:00 görüş'),
          ),
          const SizedBox(height: AppSpace.lg),
          GradientButton(
            label: 'Yadda saxla',
            icon: Icons.check_rounded,
            onTap: () => Navigator.of(ctx).pop(ctl.text),
          ),
        ]),
      ),
    );
    if (res != null) await Favorites.instance.setNote(it.listing.uid, res.trim());
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: ListenableBuilder(
        listenable: Favorites.instance,
        builder: (context, _) {
          final items = Favorites.instance.items;
          final drops = items.where((e) => e.listing.price < e.savedPrice).length;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.sm, AppSpace.lg, pad.bottom + AppSpace.footer),
            itemCount: items.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const GlassBackButton(),
                    const SizedBox(height: AppSpace.md),
                    Text('Saxlanılan', style: context.type.largeTitle),
                    const SizedBox(height: AppSpace.xxs),
                    Text(
                      items.isEmpty
                          ? 'Telefon elanları'
                          : [
                              '${items.length} elan',
                              if (drops > 0) '$drops-nin qiyməti düşüb',
                              'silmək üçün sola sürüşdür',
                            ].join(' · '),
                      style: context.type.footnote,
                    ),
                    if (items.isEmpty)
                      const EmptyState(
                        icon: Icons.bookmark_border_rounded,
                        title: 'Hələ heç nə saxlamamısan',
                        message: 'Elandakı saxla işarəsinə toxun — burada qalsın, qiyməti düşəndə görəcəksən.',
                      ),
                  ]),
                );
              }
              final it = items[i - 1];
              final diff = it.listing.price - it.savedPrice;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Dismissible(
                  key: ValueKey(it.listing.uid),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: AppSpace.xl),
                    decoration: BoxDecoration(
                      color: fade(context.palette.red, .16),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: Icon(Icons.delete_outline_rounded, color: context.palette.red, size: AppSize.largeIcon),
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
                          onPressed: () => Favorites.instance.insertAt(index, it),
                        ),
                      ));
                  },
                  child: ListingCard(
                    l: it.listing,
                    heroPrefix: 's',
                    extra: Padding(
                      padding: const EdgeInsets.only(top: AppSpace.compact),
                      child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                        if (diff < 0)
                          Pill('${it.savedPrice} → ${it.listing.price} ₼',
                              color: context.palette.green, icon: Icons.south_rounded)
                        else if (diff > 0)
                          Pill('${it.savedPrice} → ${it.listing.price} ₼',
                              color: context.palette.red, icon: Icons.north_rounded),
                        GestureDetector(
                          onTap: () => _editNote(context, it),
                          child: Pill(
                            it.note.isEmpty ? 'Qeyd əlavə et' : it.note,
                            color: context.palette.muted,
                            icon: Icons.edit_note_rounded,
                          ),
                        ),
                      ]),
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

/// Son baxılan telefon elanları
class PhoneRecentScreen extends StatelessWidget {
  const PhoneRecentScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: ListenableBuilder(
        listenable: RecentPhones.instance,
        builder: (context, _) {
          final items = RecentPhones.instance.items;
          return ListView.builder(
            padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.sm, AppSpace.lg, pad.bottom + AppSpace.footer),
            itemCount: items.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const GlassBackButton(),
                      const Spacer(),
                      if (items.isNotEmpty)
                        TextButton(
                          onPressed: RecentPhones.instance.clear,
                          style: TextButton.styleFrom(foregroundColor: context.palette.muted),
                          child: const Text('Təmizlə'),
                        ),
                    ]),
                    const SizedBox(height: AppSpace.md),
                    Text('Son baxdıqlarım', style: context.type.largeTitle),
                    if (items.isEmpty)
                      const EmptyState(
                        icon: Icons.history_rounded,
                        title: 'Hələ heç bir elana baxmamısan',
                        message: 'Açdığın elanlar burada görünəcək.',
                      ),
                  ]),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: ListingCard(l: items[i - 1], heroPrefix: 'h'),
              );
            },
          );
        },
      ),
    );
  }
}
