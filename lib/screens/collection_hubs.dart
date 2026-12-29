import 'package:flutter/material.dart';

import '../avto/car_store.dart';
import '../bina/bina.dart';
import '../favorites.dart';
import '../ui.dart';
import 'avto_screen.dart';
import 'bid_screen.dart';
import 'bina_screen.dart';
import 'compare_screen.dart';
import 'discovery_screen.dart';
import 'journal_screen.dart';
import 'saved_screen.dart';
import 'settings_screen.dart';

class FollowingScreen extends StatelessWidget {
  const FollowingScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Favorites.instance, CarStore.instance, HomeStore.instance]),
    builder: (context, _) => HubPage(title: 'İzlədiklərim',
      subtitle: 'Seçdiklərin və qiymət dəyişiklikləri bir yerdə.', children: [
        if (savedPriceDrops > 0) ...[
          Glass(color: context.palette.accentSurface, child: Row(children: [
            Icon(Icons.trending_down_rounded, color: context.palette.green),
            const SizedBox(width: AppSpace.md),
            Expanded(child: Text('$savedPriceDrops elanın qiyməti düşüb', style: context.type.headline)),
          ])),
          const SizedBox(height: AppSpace.xl),
        ],
        Text('Saxlanılan elanlar', style: context.type.headline),
        const SizedBox(height: AppSpace.md),
        HubLink(icon: Icons.phone_iphone_rounded, title: 'Telefon və digər məhsullar',
          subtitle: '${Favorites.instance.count} elan',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneSavedScreen()))),
        HubLink(icon: Icons.directions_car_outlined, title: 'Avto',
          subtitle: '${CarStore.instance.favorites.length} elan',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: true)))),
        HubLink(icon: Icons.apartment_rounded, title: 'Bina',
          subtitle: '${HomeStore.instance.favorites.length} elan',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: true)))),
        const SizedBox(height: AppSpace.xl),
        Text('Son baxdıqların', style: context.type.headline),
        const SizedBox(height: AppSpace.md),
        HubLink(icon: Icons.history_rounded, title: 'Telefon tarixçəsi',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneRecentScreen()))),
        HubLink(icon: Icons.history_rounded, title: 'Avto tarixçəsi',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarListScreen(favorites: false)))),
        HubLink(icon: Icons.history_rounded, title: 'Bina tarixçəsi',
          onTap: () => Navigator.of(context).push(fadeScaleRoute(const HomeListScreen(favorites: false)))),
      ]),
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) => HubPage(title: 'Mənim',
    subtitle: 'Alışların, alətlərin və tətbiqin görünüşü.', children: [
      Text('Görünüş', style: context.type.headline),
      const SizedBox(height: AppSpace.md),
      const ThemeChoice(),
      const SizedBox(height: AppSpace.section),
      Text('Alver alətləri', style: context.type.headline),
      const SizedBox(height: AppSpace.md),
      HubLink(icon: Icons.receipt_long_outlined, title: 'Jurnal',
        subtitle: 'Alış, xərclər və qazanc',
        onTap: () => openFeature(context, 'Jurnal', const JournalScreen())),
      HubLink(icon: Icons.gavel_rounded, title: 'Bid',
        subtitle: 'Maksimum təklif və bazar qiymətləri',
        onTap: () => openFeature(context, 'Bid', const BidScreen())),
      HubLink(icon: Icons.compare_arrows_rounded, title: 'Telefonları müqayisə et',
        subtitle: 'Seçdiyin elanları yanaşı gör',
        onTap: () => Navigator.of(context).push(fadeScaleRoute(const PhoneCompareScreen()))),
      HubLink(icon: Icons.compare_arrows_rounded, title: 'Avtomobilləri müqayisə et',
        onTap: () => Navigator.of(context).push(fadeScaleRoute(const CarCompareScreen()))),
      const SizedBox(height: AppSpace.section),
      HubLink(icon: Icons.settings_outlined, title: 'Ayarlar',
        subtitle: 'Mövzu, tətbiq kilidi, AI və bot vəziyyəti',
        onTap: () => openFeature(context, 'Ayarlar', const SettingsScreen())),
    ]);
}

class HubPage extends StatelessWidget {
  const HubPage({super.key, required this.title, required this.subtitle, required this.children});
  final String title, subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(bottom: false, child: Center(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppSize.feedWidth),
      child: ListView(padding: const EdgeInsets.all(AppSpace.gutter), children: [
        Text(title, style: context.type.largeTitle),
        const SizedBox(height: AppSpace.sm),
        Text(subtitle, style: context.type.body.copyWith(color: context.palette.muted)),
        const SizedBox(height: AppSpace.section),
        ...children,
      ])),
  ));
}

class HubLink extends StatelessWidget {
  const HubLink({super.key, required this.icon, required this.title, this.subtitle, required this.onTap});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Material(color: context.palette.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: context.palette.border, width: AppSize.line)),
      clipBehavior: Clip.antiAlias,
      child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
        leading: Icon(icon, color: context.palette.green),
        title: Text(title, style: context.type.body),
        subtitle: subtitle == null ? null : Text(subtitle!, style: context.type.footnote),
        trailing: const Icon(Icons.chevron_right_rounded), onTap: onTap),
    ),
  );
}
