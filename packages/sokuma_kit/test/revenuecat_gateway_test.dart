import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:sokuma_kit/billing.dart';

BillingPlan _plan(BillingPlanKind kind) => BillingPlan(
  id: 'plan',
  packageId: 'test_package',
  kind: kind,
  entitlementIds: ['pro'],
);

StoreProduct _product({IntroductoryPrice? intro, SubscriptionOption? option}) =>
    StoreProduct(
      'test_product',
      '',
      '',
      1,
      'price',
      'XXX',
      introductoryPrice: intro,
      defaultOption: option,
      pricePerMonthString: 'per month',
    );

const _freeWeek = IntroductoryPrice(0, 'free', 'P1W', 1, PeriodUnit.week, 1);

PricingPhase _phase(String price, Period? period) =>
    PricingPhase(period, null, null, Price(price, 0, 'XXX'), null);

void main() {
  BillingOffer offer(
    StoreProduct product, {
    BillingPlanKind kind = BillingPlanKind.subscription,
    bool eligible = false,
  }) =>
      RevenueCatGateway.toOffer(_plan(kind), product, introEligible: eligible);

  group('toOffer', () {
    test('買い切りには月あたりの価格を付けない', () {
      final lifetime = offer(_product(), kind: BillingPlanKind.lifetime);
      expect(lifetime.priceText, 'price');
      expect(lifetime.pricePerMonthText, isNull);
      expect(offer(_product()).pricePerMonthText, 'per month');
    });

    test('App Store の無料体験は、使える利用者にだけ付ける', () {
      final product = _product(intro: _freeWeek);
      expect(offer(product).freeTrial, isNull);
      expect(
        offer(product, eligible: true).freeTrial,
        const BillingPeriod(1, BillingPeriodUnit.week),
      );
    });

    test('有料のお試し価格は無料体験にしない', () {
      const paid = IntroductoryPrice(1, 'x', 'P1M', 1, PeriodUnit.month, 1);
      expect(offer(_product(intro: paid), eligible: true).freeTrial, isNull);
    });

    test('Google Play は特典の無料期間と、通常の価格を使う', () {
      final option = SubscriptionOption(
        'o',
        's',
        'p',
        const [],
        const [],
        false,
        null,
        false,
        _phase('full price', null),
        _phase('free', const Period(PeriodUnit.day, 7, 'P7D')),
        null,
        null,
        null,
      );
      final result = offer(_product(option: option));
      expect(result.priceText, 'full price');
      expect(result.freeTrial, const BillingPeriod(7, BillingPeriodUnit.day));
    });
  });

  test('SDK のエラーコードを種類に直す', () {
    BillingErrorCode codeOf(String code) =>
        RevenueCatGateway.errorCodeOf(PlatformException(code: code));
    BillingErrorCode of(PurchasesErrorCode code) => codeOf('${code.index}');

    expect(
      of(PurchasesErrorCode.purchaseCancelledError),
      BillingErrorCode.cancelled,
    );
    expect(
      of(PurchasesErrorCode.productAlreadyPurchasedError),
      BillingErrorCode.alreadyOwned,
    );
    expect(
      of(PurchasesErrorCode.paymentPendingError),
      BillingErrorCode.pending,
    );
    expect(
      of(PurchasesErrorCode.offlineConnectionError),
      BillingErrorCode.network,
    );
    expect(of(PurchasesErrorCode.storeProblemError), BillingErrorCode.unknown);
    expect(codeOf('channel-error'), BillingErrorCode.unknown);
    expect(codeOf('9999'), BillingErrorCode.unknown);
  });
}
