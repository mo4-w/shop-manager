import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/shared.dart';

class StoreIdentity {
  final String name;
  final String phone;
  final String address;
  final String? logoPath;

  const StoreIdentity({
    this.name = '',
    this.phone = '',
    this.address = '',
    this.logoPath,
  });
}

class StoreIdentityService {
  StoreIdentityService._();

  static final ValueNotifier<StoreIdentity> profile =
      ValueNotifier(const StoreIdentity());

  static Future<void> refresh() async {
    final prefs = await SharedPreferences.getInstance();
    profile.value = StoreIdentity(
      name: prefs.getString('store_name')?.trim() ?? '',
      phone: prefs.getString('store_phone')?.trim() ?? '',
      address: prefs.getString('store_address')?.trim() ?? '',
      logoPath: prefs.getString('store_logo'),
    );
  }
}

class StoreIdentityHeader extends StatelessWidget {
  final bool dark;
  final bool compact;

  const StoreIdentityHeader(
      {super.key, this.dark = false, this.compact = false});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<StoreIdentity>(
        valueListenable: StoreIdentityService.profile,
        builder: (context, profile, _) {
          final title = profile.name.isEmpty ? 'إدارة المتجر' : profile.name;
          final textColor = dark ? Colors.white : ink;
          final subColor = dark ? Colors.white70 : Colors.black54;
          final logo = profile.logoPath;
          final hasLogo =
              logo != null && logo.isNotEmpty && File(logo).existsSync();
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: compact ? 24 : 30,
                backgroundColor:
                    dark ? Colors.white24 : ink.withValues(alpha: .08),
                backgroundImage: hasLogo ? FileImage(File(logo)) : null,
                child: hasLogo
                    ? null
                    : Icon(Icons.store_mall_directory,
                        color: dark ? Colors.white : ink,
                        size: compact ? 25 : 31),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: textColor,
                            fontSize: compact ? 17 : 20,
                            fontWeight: FontWeight.bold)),
                    if (profile.phone.isNotEmpty || profile.address.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          [profile.phone, profile.address]
                              .where((e) => e.isNotEmpty)
                              .join(' • '),
                          maxLines: compact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: subColor, fontSize: 12),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('جلسة عمل المتجر',
                            style: TextStyle(color: subColor, fontSize: 12)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      );
}

class DeveloperFooter extends StatelessWidget {
  const DeveloperFooter({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Center(
          child: Text(
            'المهندس محمد وليد ظافر | 776346664',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black45, fontSize: 11),
          ),
        ),
      );
}
