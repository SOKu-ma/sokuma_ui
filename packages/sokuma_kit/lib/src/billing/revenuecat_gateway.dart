import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'billing_config.dart';
import 'billing_gateway.dart';
import 'billing_models.dart';

/// RevenueCat（purchases_flutter）につなぐ [BillingGateway]。
class RevenueCatGateway implements BillingGateway {
  CustomerInfoUpdateListener? _listener;

  @override
  Future<void> start(BillingConfig config, EntitlementsListener onChanged) =>
      _guard(() async {
        if (!await Purchases.isConfigured) {
          await Purchases.setLogLevel(
            config.debugLogs ? LogLevel.debug : LogLevel.warn,
          );
          await Purchases.configure(PurchasesConfiguration(config.apiKey!));
        }
        if (_listener != null) return;
        void listener(CustomerInfo info) => onChanged(_active(info));
        _listener = listener;
        Purchases.addCustomerInfoUpdateListener(listener);
      });

  @override
  Future<Set<String>> activeEntitlementIds() =>
      _guard(() async => _active(await Purchases.getCustomerInfo()));

  @override
  Future<List<BillingOffer>> offers(BillingConfig config) => _guard(() async {
    final offering = await _offering(config);
    final found = [
      for (final plan in config.plans)
        if (offering?.getPackage(plan.packageId) case final package?)
          (plan, package.storeProduct),
    ];
    final trialIds = await _introEligibleIds([
      for (final (_, product) in found) product,
    ]);
    return [
      for (final (plan, product) in found)
        toOffer(
          plan,
          product,
          introEligible: trialIds.contains(product.identifier),
        ),
    ];
  });

  @override
  Future<Set<String>> purchase(BillingConfig config, BillingPlan plan) =>
      _guard(() async {
        final package = (await _offering(config))?.getPackage(plan.packageId);
        if (package == null) {
          throw const BillingException(BillingErrorCode.planNotFound);
        }
        final result = await Purchases.purchase(
          PurchaseParams.package(package),
        );
        return _active(result.customerInfo);
      });

  @override
  Future<Set<String>> restore() =>
      _guard(() async => _active(await Purchases.restorePurchases()));

  @override
  void dispose() {
    if (_listener case final listener?) {
      Purchases.removeCustomerInfoUpdateListener(listener);
    }
    _listener = null;
  }

  static Set<String> _active(CustomerInfo info) =>
      info.entitlements.active.keys.toSet();

  static Future<Offering?> _offering(BillingConfig config) async {
    final offerings = await Purchases.getOfferings();
    final id = config.offeringId;
    return id == null ? offerings.current : offerings.all[id];
  }

  /// お試し価格を使える商品。App Store は利用者ごとに確かめる必要がある
  /// （Google Play は、使える特典だけが商品に入って届く）。
  static Future<Set<String>> _introEligibleIds(
    List<StoreProduct> products,
  ) async {
    if (defaultTargetPlatform == TargetPlatform.android) return const {};
    final ids = [
      for (final product in products)
        if (product.introductoryPrice != null) product.identifier,
    ];
    if (ids.isEmpty) return const {};
    try {
      final result = await Purchases.checkTrialOrIntroductoryPriceEligibility(
        ids,
      );
      return {
        for (final MapEntry(:key, :value) in result.entries)
          if (value.status ==
              IntroEligibilityStatus.introEligibilityStatusEligible)
            key,
      };
    } on PlatformException {
      // 分からないときは、無料体験があるとは見せない。
      return const {};
    }
  }

  /// ストアの商品を [BillingOffer] に直す。
  @visibleForTesting
  static BillingOffer toOffer(
    BillingPlan plan,
    StoreProduct product, {
    required bool introEligible,
  }) {
    final option = product.defaultOption;
    return BillingOffer(
      plan: plan,
      // Google Play では priceString が特典の価格になることがあるので、通常の価格を先に見る。
      priceText: option?.fullPricePhase?.price.formatted ?? product.priceString,
      pricePerMonthText: plan.kind == BillingPlanKind.subscription
          ? product.pricePerMonthString
          : null,
      freeTrial: switch ((option?.freePhase, product.introductoryPrice)) {
        (PricingPhase(billingPeriod: final period?), _) => _period(
          period.value,
          period.unit,
        ),
        (null, final intro?) when introEligible && intro.price == 0 => _period(
          intro.periodNumberOfUnits * intro.cycles,
          intro.periodUnit,
        ),
        _ => null,
      },
    );
  }

  static BillingPeriod? _period(int count, PeriodUnit unit) => switch (unit) {
    PeriodUnit.day => BillingPeriod(count, BillingPeriodUnit.day),
    PeriodUnit.week => BillingPeriod(count, BillingPeriodUnit.week),
    PeriodUnit.month => BillingPeriod(count, BillingPeriodUnit.month),
    PeriodUnit.year => BillingPeriod(count, BillingPeriodUnit.year),
    PeriodUnit.unknown => null,
  };

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PlatformException catch (error) {
      throw BillingException(errorCodeOf(error), error.message);
    } on MissingPluginException catch (error) {
      throw BillingException(BillingErrorCode.unavailable, error.message);
    }
  }

  @visibleForTesting
  static BillingErrorCode errorCodeOf(PlatformException error) {
    // SDK の外から来た失敗はコードが数字でなく、SDK の変換が例外になる。
    if (num.tryParse(error.code) == null) return BillingErrorCode.unknown;
    return switch (PurchasesErrorHelper.getErrorCode(error)) {
      PurchasesErrorCode.purchaseCancelledError => BillingErrorCode.cancelled,
      PurchasesErrorCode.paymentPendingError => BillingErrorCode.pending,
      PurchasesErrorCode.productAlreadyPurchasedError =>
        BillingErrorCode.alreadyOwned,
      PurchasesErrorCode.productNotAvailableForPurchaseError =>
        BillingErrorCode.planNotFound,
      PurchasesErrorCode.networkError ||
      PurchasesErrorCode.offlineConnectionError => BillingErrorCode.network,
      PurchasesErrorCode.purchaseNotAllowedError ||
      PurchasesErrorCode.configurationError ||
      PurchasesErrorCode.invalidCredentialsError =>
        BillingErrorCode.unavailable,
      _ => BillingErrorCode.unknown,
    };
  }
}
