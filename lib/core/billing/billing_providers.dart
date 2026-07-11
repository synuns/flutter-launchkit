import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:launchkit/app/providers.dart';
import 'package:launchkit/core/billing/billing_service.dart';
import 'package:launchkit/core/billing/no_op_billing_service.dart';
import 'package:launchkit/core/billing/store_billing_service.dart';

final Provider<BillingService> billingServiceProvider =
    Provider<BillingService>((Ref ref) {
      final config = ref.watch(appConfigProvider);
      final startupSettings = ref.watch(startupSettingsProvider);
      final BillingService service = config.billingEnabled
          ? StoreBillingService(
              config: config,
              storage: ref.watch(keyValueStorageProvider),
              logger: ref.watch(appLoggerProvider),
            )
          : NoOpBillingService(cachedPremium: startupSettings.cachedPremium);

      ref.onDispose(() => unawaited(service.dispose()));
      return service;
    });
