import 'package:in_app_review/in_app_review.dart';

import 'review_prompter.dart';

/// in_app_review で OS のレビュー画面を頼む。
class InAppReviewRequester implements ReviewRequester {
  const InAppReviewRequester();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> request() => InAppReview.instance.requestReview();
}
