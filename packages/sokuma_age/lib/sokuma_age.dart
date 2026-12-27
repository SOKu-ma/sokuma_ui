/// OS から年齢層を受け取り、13 歳未満の人に機能を止める仕組み。
///
/// カリフォルニア州の AB 1043 など、年齢層の受け取りを開発者に求める法律に合わせる。
/// 何を止めるか（分析・共有・問い合わせなど）は、アプリが決めて渡す。
library;

export 'src/age_restriction.dart';
export 'src/age_signal.dart';
export 'src/platform_age_signal_source.dart';
